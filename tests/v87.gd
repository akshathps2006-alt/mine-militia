extends SceneTree
## Frost Camp, Wu ice ball, 10x Lucky spin, ice button:
## godot --headless --path . --script tests/v87.gd
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run()
func _run() -> void:
	var Data = load("res://scripts/data.gd")
	var Store = load("res://scripts/store.gd")
	var Lucky = load("res://scripts/lucky.gd")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var p: Dictionary = main.profile
	p.coins = 0; p.gold_v = 0; p.diamond_v = 0; p.owned_skins = []; p.equipped_skins = {}; p.gold_pity = 0; p.diamond_pity = 0
	check(p.ice_button == false, "ice wall button off by default")
	var wi: Dictionary = Store.skin_by_id("wu_iceball")
	check(not wi.is_empty() and wi.weapon == -2 and int(wi.price) == 500, "Wu ice ball skin: 500 coins, Wu slot")
	check(Store.buy_skin(main, "wu_iceball") != "", "cannot buy without coins")
	p.coins = 500
	check(Store.buy_skin(main, "wu_iceball") == "" and p.coins == 0 and p.equipped_skins["-2"] == "wu_iceball", "bought and equipped")
	var has := false
	for it in Store.items(main, 4):
		if it.type == "wuice": has = true
	check(has, "ice ball listed in the store")
	for kind in ["gold", "diamond"]:
		p[kind + "_v"] = 9
		check(Lucky.spin10(main, kind).has("error"), kind + ": 10x needs 10 vouchers")
		check(Lucky.vouchers(main, kind) == 9, kind + ": nothing spent on failure")
		p[kind + "_v"] = 10
		var r: Dictionary = Lucky.spin10(main, kind)
		check(not r.has("error") and r.results.size() == 10, kind + ": 10 results")
		var back := 0
		for x in r.results:
			if kind == "gold" and str(x.prize.kind) == "gold": back += int(x.prize.amount)
		check(Lucky.vouchers(main, kind) == back, kind + ": 10 vouchers spent")
	main._begin({"mode": Data.DEATHMATCH, "map": 0, "difficulty": 1, "online": false, "my_id": 1, "roster": [main._entry(1, p, 0), main._entry(-1, p, 1)]})
	var g = main.game
	g.set_process(false)
	var foe = g.soldiers[-1]
	foe.slots = [Data.AK47, Data.SHOTGUN] as Array[int]
	foe.pos = Vector2(1200, 300)
	var before: int = g.pickups.size()
	g.net_died(-1, 1, "test")
	print(before, " ", g.pickups.size())
	check(g.pickups.size() >= before + 2, "dropped both guns after a kill (DM)")
	var onground := true
	for i in range(before, g.pickups.size()):
		var dp: Vector2 = g.pickups[i].pos
		if not g.solid_at(dp + Vector2(0, 34)) and dp.y < g.world.y - 40: onground = false
	check(onground, "dropped guns rest on the ground, not in mid-air")
	var pk = load("res://scripts/packs.gd")
	var f := FileAccess.open("res://packs_src/frost_camp/pack.json", FileAccess.READ)
	var j = JSON.parse_string(f.get_as_text())
	var m: Dictionary = pk.map_from_json(j.maps[0], "frost_camp")
	check(m.frost == true and m.spawns.size() >= 10 and m.solids.size() > 5, "frost camp map parses")
	p.owned_skins = []; p.equipped_skins = {}; p.gold_v = 0; p.diamond_v = 0
	main._save_profile()
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
