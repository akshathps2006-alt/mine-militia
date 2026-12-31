extends RefCounted
## Lucky Royale: vouchers, the two spins (GOLD and DIAMOND), the 50-spin guarantee and the missions.
## Pure logic, so it can be tested without a screen.

const Data := preload("res://scripts/data.gd")

static func vouchers(app: Node, kind: String) -> int:
	return int(app.profile.get(kind + "_v", 0))

static func add_voucher(app: Node, kind: String, n := 1) -> void:
	app.profile[kind + "_v"] = vouchers(app, kind) + n

## Spins left until the top prize is guaranteed.
static func spins_to_guarantee(app: Node, kind: String) -> int:
	return Data.LUCKY_PITY - int(app.profile.get(kind + "_pity", 0))

## Called when a Battle Royale ends: 1 gold voucher per match, a diamond voucher too for the win.
static func on_royale_end(app: Node, won: bool) -> String:
	app.profile.br_played += 1
	add_voucher(app, "gold")
	var note := "+1 GOLD ROYALE VOUCHER"
	if won:
		app.profile.br_wins += 1
		add_voucher(app, "diamond")
		note += "   +1 DIAMOND ROYALE VOUCHER"
	return note

## One spin. Returns {"error"} or {"prize": Dictionary, "text": String, "top": bool, "coins": int}.
static func spin(app: Node, kind: String, rng := RandomNumberGenerator.new()) -> Dictionary:
	if not Data.LUCKY.has(kind):
		return {"error": "Unknown royale."}
	if vouchers(app, kind) < 1:
		return {"error": "You need a %s." % Data.LUCKY[kind].voucher}
	var cfg: Dictionary = Data.LUCKY[kind]
	app.profile[kind + "_v"] = vouchers(app, kind) - 1
	var count: int = int(app.profile.get(kind + "_pity", 0)) + 1
	var top := count >= Data.LUCKY_PITY or rng.randf() < Data.LUCKY_RARE_CHANCE
	var prize: Dictionary = cfg.top
	if not top:
		prize = pick(cfg.prizes, rng.randf())
	app.profile[kind + "_pity"] = 0 if top else count
	var result := {"prize": prize, "top": top, "coins": 0, "text": ""}
	match str(prize.kind):
		"coins":
			app.profile.coins += int(prize.amount)
			result.coins = int(prize.amount)
			result.text = "+%d COINS" % int(prize.amount)
		"gold":
			add_voucher(app, "gold", int(prize.amount))
			result.text = "+%d GOLD ROYALE VOUCHERS" % int(prize.amount)
		"skin":
			var sk := skin_of(str(prize.id))
			if app.profile.owned_skins.has(prize.id):
				app.profile.coins += int(cfg.dup_coins)
				result.coins = int(cfg.dup_coins)
				result.text = "%s again! Paid back as +%d COINS" % [sk.name, cfg.dup_coins]
			else:
				app.profile.owned_skins.append(prize.id)
				app.profile.equipped_skins[str(sk.weapon)] = prize.id
				result.text = "%s unlocked and equipped!" % sk.name
		"bundle":
			if app.profile.owned_bundles.has(prize.id):
				app.profile.coins += int(cfg.dup_coins)
				result.coins = int(cfg.dup_coins)
				result.text = "%s again! Paid back as +%d COINS" % [Data.BUNDLES[prize.id].name, cfg.dup_coins]
			else:
				app.profile.owned_bundles.append(prize.id)
				result.text = "%s unlocked! Wear it from the VAULT." % Data.BUNDLES[prize.id].name
	app._save_profile()
	return result

## Ten spins in one go (needs 10 vouchers). Returns {"error"} or {"results": Array, "tops": int, "text": String}.
static func spin10(app: Node, kind: String, rng := RandomNumberGenerator.new()) -> Dictionary:
	if not Data.LUCKY.has(kind):
		return {"error": "Unknown royale."}
	if vouchers(app, kind) < 10:
		return {"error": "You need 10 %s." % Data.LUCKY[kind].voucher}
	var results: Array = []
	var tops := 0
	var text := ""
	for i in range(10):
		var r := spin(app, kind, rng)
		results.append(r)
		if r.top:
			tops += 1
		text += "%d.  %s\n" % [i + 1, r.text]
	return {"results": results, "tops": tops, "text": text}

## Picks from a weighted list; roll is 0..1.
static func pick(prizes: Array, roll: float) -> Dictionary:
	var total := 0.0
	for p in prizes:
		total += float(p.weight)
	var at := roll * total
	for p in prizes:
		at -= float(p.weight)
		if at < 0.0:
			return p
	return prizes[prizes.size() - 1]

static func skin_of(id: String) -> Dictionary:
	for s in Data.SKINS:
		if s.id == id:
			return s
	return {}

# ---------------------------------------------------------------- missions

static func progress(app: Node, m: Dictionary) -> int:
	return maxi(0, int(app.profile.get(m.stat, 0)) - int(app.profile.mission_base.get(m.id, 0)))

static func claimable(app: Node, m: Dictionary) -> bool:
	return progress(app, m) >= int(m.need)

static func claim(app: Node, id: String) -> bool:
	for m in Data.MISSIONS:
		if m.id == id and claimable(app, m):
			var base: Dictionary = app.profile.mission_base.duplicate()
			base[id] = int(base.get(id, 0)) + int(m.need) # extra progress carries over
			app.profile.mission_base = base
			add_voucher(app, "gold")
			app._save_profile()
			return true
	return false

static func missions_ready(app: Node) -> int:
	var n := 0
	for m in Data.MISSIONS:
		if claimable(app, m):
			n += 1
	return n
