extends RefCounted
## The coin store: gun skins, parachutes, crates and the flaming ice wall.

const Data := preload("res://scripts/data.gd")
const Art := preload("res://scripts/art.gd")
const GOLD := Color("#ffd23f")
const TABS := ["HIGHLIGHT", "WEAPON SKINS", "PARACHUTES", "CRATES", "SPECIAL", "ATTACHMENTS", "HEROES", "EMOTES"]

# ---------------------------------------------------------------- rules (no UI, easy to test)

static func month_key() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d" % [d.year, d.month]

## Crates left this month. The counter starts over when the month changes.
static func crates_left(app: Node) -> int:
	if app.profile.crate_month != month_key():
		app.profile.crate_month = month_key()
		app.profile.crates_bought = 0
	return maxi(0, Data.CRATE_LIMIT - int(app.profile.crates_bought))

static func skin_by_id(id: String) -> Dictionary:
	for k: Dictionary in Data.SKINS:
		if k.id == id:
			return k
	return {}

static func _spend(app: Node, price: int) -> bool:
	if int(app.profile.coins) < price:
		return false
	app.profile.coins -= price
	return true

## Returns "" on success or the reason it failed.
static func buy_skin(app: Node, id: String) -> String:
	var k := skin_by_id(id)
	if k.is_empty() or int(k.price) <= 0:
		return "Not for sale."
	if app.profile.owned_skins.has(id):
		return "You already own this."
	if not _spend(app, int(k.price)):
		return "Not enough coins. Play matches to earn more."
	app.profile.owned_skins.append(id)
	app.profile.equipped_skins[str(k.weapon)] = id
	app._save_profile()
	return ""

static func buy_chute(app: Node, index: int) -> String:
	if index < 0 or index >= Data.CHUTES.size() or int(Data.CHUTES[index].price) <= 0:
		return "Not for sale."
	if app.profile.owned_chutes.has(index):
		return "You already own this."
	if not _spend(app, int(Data.CHUTES[index].price)):
		return "Not enough coins. Play matches to earn more."
	app.profile.owned_chutes.append(index)
	app.profile.chute = index
	app._save_profile()
	return ""

const LASER_PRICE := 55

const JET_PRICE := 200

static func buy_jetfx(app: Node) -> String:
	if app.profile.owned_jetfx:
		return "You already own this."
	if not _spend(app, JET_PRICE):
		return "Not enough coins. Play matches to earn more."
	app.profile.owned_jetfx = true
	app.profile.jetfx_on = true
	app._save_profile()
	return ""

static func buy_laser(app: Node) -> String:
	if app.profile.owned_laser:
		return "You already own this."
	if not _spend(app, LASER_PRICE):
		return "Not enough coins. Play matches to earn more."
	app.profile.owned_laser = true
	app.profile.laser_on = true
	app._save_profile()
	return ""

## A 25 coin GUN CRATE. Each crate has one rare gun skin (MP5 5%, AK-47 and P90 20%),
## otherwise 5, 10 or 15 coins. A duplicate rare is paid back as coins.
## Returns {"error"} or {"text","coins","legend"}.
static func gun_crate_info(kind: String) -> Dictionary:
	for g: Dictionary in Data.GUN_CRATES:
		if g.id == kind:
			return g
	return Data.GUN_CRATES[0]

## One roll of a gun crate (no payment). Adds coins or the skin to the profile, does not save.
static func _roll_gun_crate(app: Node, g: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var result := {"coins": 0, "legend": false, "text": ""}
	var sk := skin_by_id(g.skin)
	if rng.randf() < float(g.chance):
		if app.profile.owned_skins.has(g.skin):
			result.coins = Data.GUN_CRATE_PRICE
			result.text = "%s %s again! Paid back as +%d COINS" % [g.rare, sk.name, result.coins]
		else:
			app.profile.owned_skins.append(g.skin)
			app.profile.equipped_skins[str(sk.weapon)] = g.skin
			result.legend = true
			result.skin = g.skin
			result.text = "%s!  %s unlocked and equipped!" % [g.rare, sk.name]
	else:
		var prizes: Array = g.get("prizes", Data.CRATE_PRIZES)
		var roll := rng.randf()
		result.coins = int(prizes[0] if roll < 0.5 else (prizes[1] if roll < 0.8 else prizes[2]))
		result.text = "+%d COINS" % result.coins
	app.profile.coins += int(result.coins)
	return result

static func buy_gun_crate(app: Node, rng := RandomNumberGenerator.new(), kind := "mp5") -> Dictionary:
	var g := gun_crate_info(kind)
	if not _spend(app, Data.GUN_CRATE_PRICE):
		return {"error": "Not enough coins. Play matches to earn more."}
	var result := _roll_gun_crate(app, g, rng)
	app._save_profile()
	return result

## Opens n gun crates at once (the 10x option). Returns {"error"} or
## {"text","coins","legend","skin","opened","rares","prizes"} where coins is the total won.
static func buy_gun_crates(app: Node, n := 10, rng := RandomNumberGenerator.new(), kind := "mp5") -> Dictionary:
	var g := gun_crate_info(kind)
	if int(app.profile.coins) < Data.GUN_CRATE_PRICE * n:
		return {"error": "Not enough coins for %d crates." % n}
	app.profile.coins -= Data.GUN_CRATE_PRICE * n
	var total := 0
	var won_skin := ""
	var rares := 0
	var prizes: Array[int] = []
	for i in range(n):
		var r := _roll_gun_crate(app, g, rng)
		total += int(r.coins)
		prizes.append(int(r.coins))
		if r.legend:
			won_skin = str(r.skin)
			rares += 1
	app._save_profile()
	var text := "%d crates opened:  +%d COINS" % [n, total]
	if won_skin != "":
		text = "%d crates opened:  %s unlocked!  +%d COINS" % [n, skin_by_id(won_skin).name, total]
	return {"text": text, "coins": total, "legend": won_skin != "", "skin": won_skin, "opened": n, "rares": rares, "prizes": prizes}

## GABA, the freezing cat. gaba_level is 0 until bought, then 1 to 4.
static func gaba_level(app: Node) -> int:
	return clampi(int(app.profile.get("gaba_level", 0)), 0, Data.GABA_LEVELS.size())

static func buy_gaba(app: Node) -> String:
	if gaba_level(app) > 0:
		return "You already own GABA."
	if not _spend(app, Data.GABA_PRICE):
		return "Not enough coins. Play matches to earn more."
	app.profile.gaba_level = 1
	app._save_profile()
	return ""

static func upgrade_gaba(app: Node) -> String:
	var lv := gaba_level(app)
	if lv <= 0:
		return "Buy GABA first."
	if lv >= Data.GABA_LEVELS.size():
		return "GABA is already at the max level."
	if not _spend(app, int(Data.GABA_UPGRADES[lv])):
		return "Not enough coins. Play matches to earn more."
	app.profile.gaba_level = lv + 1
	app._save_profile()
	return ""

static func gaba_stats(level: int) -> String:
	var l: Dictionary = Data.GABA_LEVELS[clampi(level, 1, Data.GABA_LEVELS.size()) - 1]
	return "LV %d:  freezes enemies within %d m for %s s   •   cooldown %d s" % [level, int(l.meters), ("%.2f" % float(l.time)).rstrip("0").rstrip("."), int(l.cooldown)]

static func buy_emote(app: Node, id: String) -> String:
	for e: Dictionary in Data.EMOTES:
		if e.id == id and e.has("price"):
			if app.profile.owned_emotes.has(id):
				return "You already own this."
			if not _spend(app, int(e.price)):
				return "Not enough coins. Play matches to earn more."
			app.profile.owned_emotes.append(id)
			app._save_profile()
			return ""
	return "Not for sale."

## Opens one crate. Returns {"error": "..."} or {"text": "...", "coins": n, "chute": index or -1}.
static func buy_crate(app: Node, rng := RandomNumberGenerator.new()) -> Dictionary:
	if crates_left(app) <= 0:
		return {"error": "Crate limit reached: %d per month." % Data.CRATE_LIMIT}
	if not _spend(app, Data.CRATE_PRICE):
		return {"error": "Not enough coins. Play matches to earn more."}
	app.profile.crates_bought += 1
	var missing: Array = []
	for i in range(Data.CHUTES.size()):
		if int(Data.CHUTES[i].price) > 0 and int(Data.CHUTES[i].price) <= 500 and not app.profile.owned_chutes.has(i):
			missing.append(i)
	var roll := rng.randf()
	var result := {"coins": 0, "chute": -1, "text": ""}
	if roll < 0.2 and not missing.is_empty():
		var pick: int = missing[rng.randi() % missing.size()]
		app.profile.owned_chutes.append(pick)
		result.chute = pick
		result.text = "NEW PARACHUTE: %s!" % Data.CHUTES[pick].name
	elif roll < 0.27:
		result.coins = 300
		result.text = "JACKPOT!  +300 COINS"
	else:
		result.coins = rng.randi_range(20, 90)
		result.text = "+%d COINS" % result.coins
	app.profile.coins += int(result.coins)
	app._save_profile()
	return result

# ---------------------------------------------------------------- screen

class Coin extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 1.0
		draw_circle(c, r, Color("#a8741a"))
		draw_circle(c, r - 2.0, Color("#ffd23f"))
		draw_arc(c, r - 5.0, 0.0, TAU, 24, Color("#c18a1f"), 2.0)
		draw_string(ThemeDB.fallback_font, c + Vector2(-5, 6), "M", HORIZONTAL_ALIGNMENT_CENTER, -1, 16, Color("#8a5a10"))

## Animated preview of any store item.
class Preview extends Control:
	var kind := ""
	var index := 0
	var skin_texture: Texture2D
	var tint := Color.WHITE
	func _process(_delta: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var t := Time.get_ticks_msec() * 0.001
		var w := size.x
		var h := size.y
		for i in range(8):
			draw_rect(Rect2(0, h * i / 8.0, w, h / 8.0 + 1.0), Color("#10264a").lerp(Color("#3a74b8"), float(i) / 7.0))
		var mid := size * 0.5
		var k := minf(1.0, h / 230.0) if kind in ["chute", "wall"] else 1.0
		draw_set_transform_matrix(Transform2D(Vector2(k, 0), Vector2(0, k), mid * (1.0 - k)))
		match kind:
			"skin":
				draw_circle(mid, minf(w, h) * 0.4, Color(0.7, 0.92, 1.0, 0.12 + 0.1 * sin(t * 2.6)))
				var gw := minf(w * 0.85, 420.0)
				var gh := gw * 26.0 / 60.0
				var gtop := mid.y - gh * 0.5 + sin(t * 1.6) * 5.0
				draw_texture_rect(skin_texture, Rect2(mid.x - gw * 0.5, gtop, gw, gh), false)
				if index == 1: # the legendary MP5 burns
					var fk := gw / 60.0
					draw_set_transform_matrix(Transform2D(Vector2(fk, 0), Vector2(0, fk), Vector2(mid.x - gw * 0.5 + 14.0 * fk, gtop + 13.0 * fk)))
					Art.mp5_flames(self, t)
					draw_set_transform_matrix(Transform2D(Vector2(k, 0), Vector2(0, k), mid * (1.0 - k)))
				for i in range(30):
					draw_circle(Vector2(fposmod(float(i) * 61.0 + sin(t + i) * 12.0, maxf(w, 1.0)), fposmod(t * (22.0 + (i % 5) * 7.0) + i * 41.0, maxf(h, 1.0))), 1.4 + float(i % 3) * 0.6, Color(1, 1, 1, 0.85))
			"chute":
				Art.chute(self, mid + Vector2(0, -30), mid + Vector2(0, 34), tint, index)
				Art.soldier(self, mid + Vector2(0, 46), Vector2(1, 0), tint, Color("#f2c94c"), -1, preload("res://scripts/wardrobe.gd").default_look(), 0.0, false, 0.0, 1.0)
			"crate":
				var s := minf(w, h) * 0.42
				var bob := sin(t * 2.0) * 5.0
				draw_circle(mid, s * 1.1, Color(1.0, 0.85, 0.3, 0.12 + 0.08 * sin(t * 3.0)))
				var box := Rect2(mid.x - s * 0.5, mid.y - s * 0.4 + bob, s, s * 0.8)
				draw_rect(box, Color("#3c5d8a"))
				draw_rect(box, Color("#101827"), false, 4.0)
				draw_rect(Rect2(box.position.x, box.position.y + box.size.y * 0.35, box.size.x, box.size.y * 0.3), Color("#ffd23f"))
				draw_rect(Rect2(mid.x - 7, box.position.y, 14, box.size.y), Color("#ffd23f"))
				draw_string(ThemeDB.fallback_font, Vector2(mid.x - 8, mid.y + 8 + bob), "?", HORIZONTAL_ALIGNMENT_CENTER, -1, 30, Color("#101827"))
			"guncrate":
				var gs := minf(w, h) * 0.34
				var gb := sin(t * 2.0) * 4.0
				draw_circle(mid, gs * 1.5, Color(1.0, 0.7, 0.1, 0.14 + 0.08 * sin(t * 5.0)))
				var gbox := Rect2(mid.x - gs * 0.5, mid.y + gs * 0.35 + gb, gs, gs * 0.7)
				draw_rect(gbox, Color("#3a2a1a"))
				draw_rect(gbox, Color("#140c06"), false, 4.0)
				draw_rect(Rect2(gbox.position.x, gbox.position.y + gbox.size.y * 0.35, gbox.size.x, gbox.size.y * 0.25), Color("#ff9d1f"))
				var gk := gs / 60.0 * 2.1
				draw_set_transform_matrix(Transform2D(Vector2(gk, 0), Vector2(0, gk), Vector2(mid.x - 16 * gk, mid.y - gs * 0.45 + gb)))
				draw_texture_rect(skin_texture, Rect2(-14, -13, 60, 26), false)
				if index == 1:
					Art.mp5_flames(self, t)
				draw_set_transform_matrix(Transform2D.IDENTITY)
			"jetfx":
				var jb := mid + Vector2(0, -6 + sin(t * 2.0) * 3.0)
				var jl: Dictionary = preload("res://scripts/wardrobe.gd").default_look()
				jl.jetfx = 1
				Art.soldier(self, jb, Vector2(1, 0), Color("#3478e0"), Color("#f2c94c"), -1, jl, 0.0, true, t, 2.0)
			"wubox":
				var bb := sin(t * 2.0) * 3.0
				var bc := mid + Vector2(0, 20 + bb)
				draw_rect(Rect2(bc.x - 50, bc.y - 60, 100, 80), Color("#b98a52"))
				draw_rect(Rect2(bc.x - 50, bc.y - 60, 100, 80), Color("#5a3d1c"), false, 4.0)
				draw_rect(Rect2(bc.x - 12, bc.y - 60, 24, 80), Color("#d7b27a"))
				draw_colored_polygon(PackedVector2Array([bc + Vector2(-50, -60), bc + Vector2(-34, -78), bc + Vector2(-8, -60)]), Color("#cfa56a"))
				draw_colored_polygon(PackedVector2Array([bc + Vector2(50, -60), bc + Vector2(34, -78), bc + Vector2(8, -60)]), Color("#cfa56a"))
				draw_string(ThemeDB.fallback_font, bc + Vector2(-28, -2), "THIS SIDE UP", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#5a3d1c"))
			"wuice":
				var ic := mid + Vector2(0, 10 + sin(t * 2.0) * 4.0)
				draw_circle(ic, 62, Color(0.6, 0.85, 1.0, 0.18))
				draw_circle(ic, 46, Color("#3b7fb8"))
				draw_circle(ic, 42, Color("#9fd8f6"))
				draw_circle(ic + Vector2(-10, -12), 22, Color("#d8f2ff"))
				draw_circle(ic + Vector2(-16, -20), 8, Color(1, 1, 1, 0.95))
			"gaba":
				var cyc := fposmod(t, 3.0) / 3.0
				for ri in range(3):
					var rp := fposmod(cyc + ri / 3.0, 1.0)
					draw_arc(mid, 20.0 + rp * minf(w, h) * 0.5, 0.0, TAU, 48, Color(0.6, 0.9, 1.0, (1.0 - rp) * 0.8), 3.0)
				draw_circle(mid, 34.0, Color(0.75, 0.95, 1.0, 0.2 + 0.1 * sin(t * 5.0)))
				var gl: Dictionary = Art.cat_look(preload("res://scripts/wardrobe.gd").default_look(), Data.GABA)
				Art.soldier(self, mid + Vector2(0, 30), Vector2(1, -0.1).normalized(), Data.HEROES[Data.GABA].color, Color("#f2c94c"), -1, gl, 0.0, false, t, 1.5)
				for si in range(14):
					var sa := float(si) * 0.9 + t * 0.6
					var sr := 30.0 + fposmod(t * 40.0 + si * 17.0, minf(w, h) * 0.45)
					draw_circle(mid + Vector2(cos(sa), sin(sa)) * sr, 2.0, Color(0.9, 0.98, 1.0, 0.8))
			"dance":
				Art.dancer(self, mid + Vector2(0, 40), t)
			"laser":
				draw_texture_rect(Art.laser_icon(), Rect2(mid.x - 50, mid.y - 46 + sin(t * 1.8) * 3.0, 100, 100), false)
				var gy := h * 0.78
				var x0 := w * 0.08
				var x1 := w * 0.86
				draw_line(Vector2(x0, gy), Vector2(x1, gy), Color(1, 0.1, 0.1, 0.3), 7.0)
				draw_line(Vector2(x0, gy), Vector2(x1, gy), Color(1, 0.15, 0.12), 2.5)
				var dd := fposmod(-t * 90.0, 26.0)
				while x0 + dd < x1:
					draw_line(Vector2(x0 + dd, gy), Vector2(minf(x1, x0 + dd + 9.0), gy), Color.WHITE, 2.5)
					dd += 26.0
				draw_circle(Vector2(x1, gy), 14.0 + sin(t * 10.0) * 2.0, Color(1, 0.1, 0.05, 0.4))
				draw_circle(Vector2(x1, gy), 5.0, Color(1, 0.12, 0.1))
			"wall":
				var rect := Rect2(mid.x - 24, mid.y - 90, 48, 180)
				draw_texture_rect(Art.ice_wall(48, 180, 0.0), rect, false, Color(0.9, 0.95, 1.0))
				draw_circle(mid, 100.0, Color(0.35, 0.65, 1.0, 0.16 + 0.08 * sin(t * 4.0)))
				for i in range(26):
					var side := i % 3
					var flick := 0.5 + 0.5 * sin(t * (2.2 + (i % 4) * 0.5) + i * 1.7)
					var base: Vector2
					if side == 0:
						base = rect.position + Vector2(2, rect.size.y - fposmod(float(i) * 23.0 + t * 30.0, rect.size.y))
					elif side == 1:
						base = rect.position + Vector2(rect.size.x - 2, rect.size.y - fposmod(float(i) * 31.0 + t * 26.0, rect.size.y))
					else:
						base = rect.position + Vector2(rect.size.x * float(i % 7) / 6.0, 2)
					var fh := 14.0 + flick * 20.0
					draw_colored_polygon(PackedVector2Array([base + Vector2(-6, 0), base + Vector2(sin(t * 3.0 + i) * 4.0, -fh), base + Vector2(6, 0)]), Color(0.35, 0.7, 1.0, 0.75))
					draw_colored_polygon(PackedVector2Array([base + Vector2(-3, 0), base + Vector2(0, -fh * 0.6), base + Vector2(3, 0)]), Color(0.92, 0.98, 1.0, 0.9))

## Everything for sale, as plain dictionaries.
static func _prize_text(g: Dictionary) -> String:
	var p: Array = g.get("prizes", Data.CRATE_PRIZES)
	return "%d, %d or %d" % [int(p[0]), int(p[1]), int(p[2])]

static func items(app: Node, tab: int) -> Array:
	var out: Array = []
	if tab == 0 or tab == 1:
		var k := skin_by_id("winter_ak")
		out.append({"type": "skin", "id": k.id, "name": k.name, "desc": k.desc, "price": k.price, "owned": app.profile.owned_skins.has(k.id), "power": "+20% fire rate   •   +10% damage   •   glow, snowfall"})
	if tab == 0 or tab == 3:
		for g: Dictionary in Data.GUN_CRATES:
			var gs := skin_by_id(g.skin)
			out.append({"type": "guncrate", "id": g.id, "name": g.name, "desc": "%d%% chance of the %s %s. Otherwise %s coins." % [int(round(float(g.chance) * 100.0)), g.rare, gs.name, _prize_text(g)], "price": Data.GUN_CRATE_PRICE, "owned": false, "power": "%s drop rate %d%%   •   no monthly limit" % [g.rare.capitalize(), int(round(float(g.chance) * 100.0))], "skin": g.skin})
		out.append({"type": "crate", "id": "crate", "name": "SUPPLY CRATE", "desc": "Random coins, a rare parachute or a 300 coin jackpot.", "price": Data.CRATE_PRICE, "owned": false, "power": "%d left this month (limit %d)" % [crates_left(app), Data.CRATE_LIMIT]})
	if tab == 0 or tab == 2:
		for i in range(Data.CHUTES.size()):
			if int(Data.CHUTES[i].price) > 0:
				out.append({"type": "chute", "id": str(i), "index": i, "name": Data.CHUTES[i].name, "desc": Data.CHUTES[i].desc, "price": Data.CHUTES[i].price, "owned": app.profile.owned_chutes.has(i), "power": "Battle Royale parachute"})
	if tab == 0 or tab == 4:
		var w := skin_by_id("flame_wall")
		var wb := skin_by_id("wu_box")
		var wi := skin_by_id("wu_iceball")
		out.append({"type": "wuice", "id": wi.id, "name": wi.name, "desc": wi.desc, "price": wi.price, "owned": app.profile.owned_skins.has(wi.id), "power": "Wu's grass disguise becomes a glowing ice ball (cosmetic)"})
		out.append({"type": "wubox", "id": wb.id, "name": wb.name, "desc": wb.desc, "price": wb.price, "owned": app.profile.owned_skins.has(wb.id), "power": "Wu's grass disguise becomes a cardboard box (cosmetic)"})
		out.append({"type": "wall", "id": w.id, "name": w.name, "desc": w.desc, "price": w.price, "owned": app.profile.owned_skins.has(w.id), "power": "Hero ice wall skin (cosmetic)"})
	if tab == 0 or tab == 5:
		out.append({"type": "laser", "id": "laser", "name": "LASER SIGHT", "desc": "A red aim laser with a dot where your shots will land, just like Mini Militia. Switch it on or off any time.", "price": LASER_PRICE, "owned": app.profile.owned_laser, "power": "Attachment for every gun   •   %s" % ("ON" if app.profile.laser_on else "OFF")})
	if tab == 0 or tab == 5:
		out.append({"type": "jetfx", "id": "jetfx", "name": "BLUE FLAME JETPACK", "desc": "Your jetpack burns with a roaring blue flame, layered tongues and sparks. Other players see it too. Switch it on or off any time.", "price": JET_PRICE, "owned": app.profile.owned_jetfx, "power": "Cosmetic jetpack flame"})
	if tab == 0 or tab == 6:
		var lv := gaba_level(app)
		var power := "Hero power: FREEZE   •   " + gaba_stats(maxi(lv, 1))
		if lv > 0 and lv < Data.GABA_LEVELS.size():
			power += "\nNext: LV %d for %d coins" % [lv + 1, int(Data.GABA_UPGRADES[lv])]
		elif lv >= Data.GABA_LEVELS.size():
			power += "\nMAX LEVEL"
		out.append({"type": "hero", "id": "gaba", "name": ("GABA  (LV %d)" % lv) if lv > 0 else "GABA", "desc": "A grey cat who flash-freezes everyone around her. Frozen players cannot move, shoot or use powers. Upgrade her to freeze farther, longer and more often.", "price": Data.GABA_PRICE, "owned": lv > 0, "power": power})
	if tab == 0 or tab == 7:
		for e: Dictionary in Data.EMOTES:
			if e.has("price"):
				out.append({"type": "emote", "id": e.id, "name": e.name + " EMOTE", "desc": e.desc, "price": e.price, "owned": app.profile.owned_emotes.has(e.id), "power": "Emote: use it from the lobby or during a match"})
	return out

static func screen(app: Node, back: Callable, tab := 0, selected := 0, message := "") -> void:
	var root: VBoxContainer = app._new_screen("store")
	app.back_action = back
	var top := app._row(root) as HBoxContainer
	app._label(top, "STORE", 32, GOLD, false)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var coin := Coin.new()
	coin.custom_minimum_size = Vector2(34, 34)
	top.add_child(coin)
	app._label(top, "%d" % app.profile.coins, 26, GOLD, false)
	app._button(top, "BACK", back, 46).size_flags_horizontal = Control.SIZE_SHRINK_END
	var body := app._row(root) as HBoxContainer
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# left tabs, like Free Fire
	var tabs: VBoxContainer = app._column(body)
	tabs.custom_minimum_size = Vector2(190, 0)
	tabs.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	for i in range(TABS.size()):
		var tb: Button = app._button(tabs, TABS[i], screen.bind(app, back, i, 0, ""), 56, GOLD if i == tab else Color("#3a5172"))
		tb.add_theme_font_size_override("font_size", 17)
	# item grid
	var list := items(app, tab)
	selected = clampi(selected, 0, maxi(0, list.size() - 1))
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	for n in range(list.size()):
		var it: Dictionary = list[n]
		var card: Button = app._button(grid, "", screen.bind(app, back, tab, n, ""), 110, GOLD if n == selected else Color("#3a5172"))
		var pv := Preview.new()
		pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pv.clip_contents = true
		_setup_preview(pv, it, app)
		pv.custom_minimum_size = Vector2(110, 90)
		pv.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
		pv.offset_left = 8
		pv.offset_top = 8
		pv.offset_bottom = -8
		pv.offset_right = 118
		card.add_child(pv)
		var name_label := Label.new()
		name_label.text = it.name
		name_label.add_theme_font_size_override("font_size", 15)
		name_label.position = Vector2(128, 14)
		name_label.size = Vector2(210, 40)
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(name_label)
		var price := Label.new()
		price.text = "OWNED" if it.owned else "%d coins" % it.price
		price.add_theme_font_size_override("font_size", 16)
		price.add_theme_color_override("font_color", Color("#74e3a3") if it.owned else GOLD)
		price.position = Vector2(128, 74)
		price.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(price)
	app._scroll_friendly(grid)
	# preview + obtain
	var side := PanelContainer.new()
	side.custom_minimum_size = Vector2(330, 0)
	side.add_theme_stylebox_override("panel", app._style(Color("#0f1a2c"), Color("#2c456b")))
	body.add_child(side)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	side.add_child(col)
	if list.is_empty():
		app._label(col, "Nothing here yet.", 18)
		return
	var sel: Dictionary = list[selected]
	var big := Preview.new()
	big.custom_minimum_size = Vector2(0, 210)
	big.clip_contents = true
	big.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_setup_preview(big, sel, app)
	col.add_child(big)
	app._label(col, sel.name, 22, Color("#bfe6fb"), false).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	app._label(col, sel.desc, 14, Color("#dbe4f2"), false).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	app._label(col, sel.power, 14, GOLD, false).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var note: Label = app._label(col, message, 15, Color("#ff9f7a") if message != "" and not message.begins_with("Got") and not message.begins_with("NEW") and not message.begins_with("JACKPOT") and not message.begins_with("LEGENDARY") and not message.begins_with("RARE") and not message.begins_with("GABA") and not message.begins_with("+") else Color("#74e3a3"), false)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var buy: Button
	if sel.owned and sel.type == "laser":
		buy = app._button(col, "LASER: %s  (tap to switch)" % ("ON" if app.profile.laser_on else "OFF"), func():
			app.profile.laser_on = not app.profile.laser_on
			app._save_profile()
			app.apply_settings()
			screen(app, back, tab, selected, "Laser is now %s." % ("ON" if app.profile.laser_on else "OFF"))
		, 62, Color("#4cae6a") if app.profile.laser_on else Color("#7a3a3a"))
	elif sel.owned and sel.type == "jetfx":
		buy = app._button(col, "BLUE FLAME: %s  (tap to switch)" % ("ON" if app.profile.jetfx_on else "OFF"), func():
			app.profile.jetfx_on = not app.profile.jetfx_on
			app._save_profile()
			screen(app, back, tab, selected, "Blue flame jetpack is now %s." % ("ON" if app.profile.jetfx_on else "OFF"))
		, 62, Color("#4cae6a") if app.profile.jetfx_on else Color("#7a3a3a"))
	elif sel.owned and sel.type == "hero" and gaba_level(app) < Data.GABA_LEVELS.size():
		var lv2 := gaba_level(app)
		buy = app._button(col, "UPGRADE TO LV %d   %d coins" % [lv2 + 1, int(Data.GABA_UPGRADES[lv2])], func():
			var m := upgrade_gaba(app)
			if m == "":
				m = "GABA is now LEVEL %d!" % gaba_level(app)
			screen(app, back, tab, selected, m)
		, 62, GOLD)
	elif sel.owned and sel.type == "hero":
		buy = app._button(col, "MAX LEVEL", func(): pass, 58, Color("#4cae6a"))
		buy.disabled = true
	elif sel.owned:
		buy = app._button(col, "OWNED", func(): pass, 58, Color("#4cae6a"))
		buy.disabled = true
	else:
		buy = app._button(col, "OBTAIN   %d coins" % sel.price, func():
			var msg := ""
			match sel.type:
				"skin", "wall", "wubox", "wuice":
					msg = buy_skin(app, sel.id)
					if msg == "":
						msg = "Got %s! Equipped." % sel.name
				"chute":
					msg = buy_chute(app, sel.index)
					if msg == "":
						msg = "Got %s! Equipped." % sel.name
				"jetfx":
					msg = buy_jetfx(app)
					if msg == "":
						msg = "Got the Blue Flame Jetpack! It is ON."
				"laser":
					msg = buy_laser(app)
					if msg == "":
						msg = "Got the Laser Sight! It is ON."
				"guncrate":
					var gr := buy_gun_crate(app, RandomNumberGenerator.new(), sel.id)
					msg = gr.get("error", gr.get("text", ""))
					if not gr.has("error"):
						_open_animation(app, gr, back, tab, selected, msg)
						return
				"hero":
					msg = buy_gaba(app)
					if msg == "":
						msg = "NEW HERO: GABA! Pick her in HEROES."
				"emote":
					msg = buy_emote(app, sel.id)
					if msg == "":
						msg = "Got the %s emote!" % sel.name
				"crate":
					var r := buy_crate(app)
					msg = r.get("error", r.get("text", ""))
					if not r.has("error"):
						_open_animation(app, r, back, tab, selected, msg)
						return
			app.apply_settings()
			screen(app, back, tab, selected, msg)
		, 62, GOLD)
		if sel.type == "guncrate" and int(app.profile.coins) >= Data.GUN_CRATE_PRICE * Data.MULTI_OPEN:
			app._button(col, "OPEN %dx   %d coins" % [Data.MULTI_OPEN, Data.GUN_CRATE_PRICE * Data.MULTI_OPEN], func():
				var mr := buy_gun_crates(app, Data.MULTI_OPEN, RandomNumberGenerator.new(), sel.id)
				if mr.has("error"):
					screen(app, back, tab, selected, str(mr.error))
					return
				_open_animation(app, mr, back, tab, selected, str(mr.text))
			, 56, Color("#e8832a"))

## Plays the crate opening cinematic. The prize is already in the profile; CLAIM closes it.
static func _open_animation(app: Node, r: Dictionary, back: Callable, tab: int, selected: int, msg: String) -> void:
	var reward := {"title": msg, "sub": "", "kind": "coins", "coins": int(r.get("coins", 0)), "rare": false}
	if r.get("legend", false):
		var sk := skin_by_id(str(r.skin))
		reward.kind = "gun"
		reward.rare = true
		reward.title = sk.name
		reward.sub = sk.desc + "  (equipped)"
		if int(r.get("opened", 0)) > 1:
			reward.sub = "%s\n%d crates opened, +%d coins from the rest" % [sk.name.capitalize() + " equipped", int(r.opened), int(r.coins)]
		reward.texture = Art.skin_big(int(sk.weapon), int(sk.get("v", 0)))
	elif int(r.get("opened", 0)) > 1:
		reward.title = "+%d COINS" % int(r.coins)
		reward.sub = "%d crates opened" % int(r.opened)
		reward.rare = true
	elif int(r.get("chute", -1)) >= 0:
		reward.kind = "chute"
		reward.title = Data.CHUTES[int(r.chute)].name
		reward.sub = "New parachute unlocked"
		reward.rare = true
	elif int(r.get("coins", 0)) > 0:
		reward.title = "+%d COINS" % int(r.coins)
		reward.sub = "Added to your wallet"
		reward.rare = int(r.coins) >= 25
		if r.coins >= 300:
			reward.sub = "JACKPOT!"
	var Crate = load("res://scripts/crate_open.gd")
	Crate.play(app, reward, func(): screen(app, back, tab, selected, msg))

static func _setup_preview(pv: Preview, it: Dictionary, app: Node) -> void:
	match it.type:
		"skin":
			pv.kind = "skin"
			var sk := skin_by_id(it.id)
			pv.skin_texture = Art.skin_big(int(sk.weapon), int(sk.get("v", 0)))
			pv.index = 1 if int(sk.weapon) == Data.MP5 else 0
		"chute":
			pv.kind = "chute"
			pv.index = it.index
			pv.tint = Data.HEROES[app.profile.hero].color
		"guncrate":
			pv.kind = "guncrate"
			var cs := skin_by_id(it.skin)
			pv.skin_texture = Art.skin_big(int(cs.weapon), int(cs.get("v", 0)))
			pv.index = 1 if it.id == "mp5" else 0
		"crate":
			pv.kind = "crate"
		"jetfx":
			pv.kind = "jetfx"
		"laser":
			pv.kind = "laser"
		"wall":
			pv.kind = "wall"
		"wubox":
			pv.kind = "wubox"
		"wuice":
			pv.kind = "wuice"
		"hero":
			pv.kind = "gaba"
			pv.index = maxi(1, gaba_level(app))
		"emote":
			pv.kind = "dance"
