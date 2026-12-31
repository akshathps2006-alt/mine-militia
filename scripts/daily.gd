extends RefCounted
## Daily login rewards: a gift box on the lobby, five gifts in a row, one per calendar day.
const Data := preload("res://scripts/data.gd")
const Lucky := preload("res://scripts/lucky.gd")
const GOLD := Color("#ffd23f")

static func today() -> String:
	return Time.get_date_string_from_system()

## True when today's gift has not been taken yet.
static func can_claim(app: Node) -> bool:
	return str(app.profile.get("daily_last", "")) != today()

## Index (0..4) of the gift that is next in line.
static func next_index(app: Node) -> int:
	return int(app.profile.get("daily_day", 0)) % Data.DAILY.size()

## Takes today's gift. Returns {"error"} or {"text": ...}.
static func claim(app: Node) -> Dictionary:
	if not can_claim(app):
		return {"error": "Come back tomorrow for the next gift."}
	var g: Dictionary = Data.DAILY[next_index(app)]
	var parts: Array[String] = []
	var coins := int(g.get("coins", 0))
	if int(g.get("gold_v", 0)) > 0:
		Lucky.add_voucher(app, "gold", int(g.gold_v))
		parts.append("+%d GOLD ROYALE VOUCHERS" % int(g.gold_v))
	if int(g.get("diamond_v", 0)) > 0:
		Lucky.add_voucher(app, "diamond", int(g.diamond_v))
		parts.append("+%d DIAMOND ROYALE VOUCHERS" % int(g.diamond_v))
	if g.has("bundle"):
		if app.profile.owned_bundles.has(g.bundle):
			coins += 100 # already owned (second time round): paid back in coins
			parts.append("%s again: +100 coins instead" % Data.BUNDLES[g.bundle].name)
		else:
			app.profile.owned_bundles.append(g.bundle)
			parts.append("%s unlocked! Wear it from the VAULT." % Data.BUNDLES[g.bundle].name)
	if g.has("skin"):
		var sk := Lucky.skin_of(str(g.skin))
		if app.profile.owned_skins.has(g.skin):
			coins += 150
			parts.append("%s again: +150 coins instead" % sk.name)
		else:
			app.profile.owned_skins.append(g.skin)
			app.profile.equipped_skins[str(sk.weapon)] = g.skin
			parts.append("%s unlocked and equipped!" % sk.name)
	if coins > 0:
		app.profile.coins += coins
		parts.insert(0, "+%d COINS" % coins)
	app.profile.daily_day = int(app.profile.get("daily_day", 0)) + 1
	app.profile.daily_last = today()
	app._save_profile()
	return {"text": "  •  ".join(parts), "index": next_index_before(app)}

static func next_index_before(app: Node) -> int:
	return (int(app.profile.daily_day) - 1) % Data.DAILY.size()

static func screen(app: Node, back: Callable, message := "") -> void:
	var root: VBoxContainer = app._new_screen("daily")
	app.back_action = back
	var top := app._row(root) as HBoxContainer
	app._label(top, "DAILY LOGIN REWARDS", 32, GOLD, false)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	app._button(top, "BACK", back, 46).size_flags_horizontal = Control.SIZE_SHRINK_END
	var note: Label = app._label(root, message if message != "" else "Log in every day for a bigger gift. After day 5 the cycle starts again.", 17, Color("#9fd0ff") if message == "" else Color("#74e3a3"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row := app._row(root) as HBoxContainer
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ready := can_claim(app)
	var due := next_index(app)
	for i in range(Data.DAILY.size()):
		var g: Dictionary = Data.DAILY[i]
		var taken: bool
		if ready:
			taken = i < due
		else:
			taken = i <= (int(app.profile.daily_day) - 1) % Data.DAILY.size()
		var is_today := ready and i == due
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", app._style(Color("#13213a") if not taken else Color("#0e1c14"), GOLD if is_today else (Color("#4cae6a") if taken else Color("#2c456b"))))
		row.add_child(panel)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		panel.add_child(col)
		app._label(col, "DAY %d" % (i + 1), 24, GOLD if is_today else Color("#e8edf5"), true)
		var pic := Gift.new()
		pic.kind = "skin" if g.has("skin") else ("bundle" if g.has("bundle") else "coins")
		pic.ref = str(g.get("skin", g.get("bundle", "")))
		pic.glow = is_today
		pic.custom_minimum_size = Vector2(0, 120)
		pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(pic)
		var lab: Label = app._label(col, str(g.label), 15, Color("#dbe4f2"))
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if taken:
			app._label(col, "CLAIMED", 18, Color("#74e3a3"))
		elif is_today:
			app._button(col, "CLAIM", func():
				var r := claim(app)
				if r.has("error"):
					screen(app, back, str(r.error))
					return
				Input.vibrate_handheld(250)
				app.sfx.play("kill", 1.0)
				screen(app, back, "DAY %d GIFT: %s" % [int(r.index) + 1, r.text])
			, 54, GOLD)
		else:
			app._label(col, "TOMORROW" if (not ready and i == due) else "LOCKED", 16, Color("#8a9bb5"))
	app._button(root, "BACK", back, 56)

## A small picture for each gift.
class Gift extends Control:
	var kind := "coins"
	var ref := ""
	var glow := false
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var Art := preload("res://scripts/art.gd")
		var Wardrobe := preload("res://scripts/wardrobe.gd")
		var Data := preload("res://scripts/data.gd")
		var t := Time.get_ticks_msec() * 0.001
		var c := size * 0.5
		if glow:
			draw_circle(c, minf(size.x, size.y) * (0.45 + 0.03 * sin(t * 4.0)), Color(1.0, 0.85, 0.3, 0.1))
		match kind:
			"skin":
				var sk := Art.skin_big(Data.ASSAULT, 4)
				var w := minf(size.x, 220.0)
				draw_texture_rect(sk, Rect2(c.x - w * 0.5, c.y - w * 0.22, w, w * 0.44), false)
			"bundle":
				var l: Dictionary = Wardrobe.default_look()
				l.bundle = 2
				Art.soldier(self, Vector2(c.x, c.y + 8), Vector2.RIGHT, Color("#3a8a4a"), Color("#8cf0a0"), -1, l, 0.0, false, t, minf(size.y / 100.0, 1.6))
			_:
				draw_circle(c, 40.0, Color("#c18a1f"))
				draw_circle(c, 34.0, Color("#ffd23f"))
				draw_string(ThemeDB.fallback_font, c + Vector2(-14, 14), "$", HORIZONTAL_ALIGNMENT_CENTER, 28, 40, Color("#8a5a10"))
