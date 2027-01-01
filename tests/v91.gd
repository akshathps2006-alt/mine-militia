extends SceneTree
## Cherry Plaza and the RED BRUTE: godot --headless --path . --script tests/v91.gd
const Data := preload("res://scripts/data.gd")
const Packs := preload("res://scripts/packs.gd")
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run()
func _start(main, idx: int, mode: int) -> Object:
	var p = main.profile
	main._begin({"mode": mode, "map": idx, "difficulty": 1, "online": false, "my_id": 1, "roster": [main._entry(1, p, 0), main._entry(-1, p, 1), main._entry(-2, p, 1)]})
	return main.game
func _run() -> void:
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://packs_src/cherry_plaza/pack.json"))
	var m := Packs.map_from_json(j.maps[0], "cherry_plaza")
	check(not m.is_empty() and m.cherry and m.brute and m.spawns.size() >= 16 and m.solids.size() >= 10, "Cherry Plaza pack parses (cherry + brute flags)")
	var man := Packs.parse_manifest(FileAccess.get_file_as_string("res://cloud/manifest.json").to_utf8_buffer())
	var found := false
	for e in man:
		if e.id == "cherry_plaza": found = true
	check(found, "manifest lists Cherry Plaza")
	Packs.add_map(m)
	var idx := Data.MAPS.size() - 1
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	# timed mode: nothing before the last minute, the brute at 60 s
	var g = _start(main, idx, Data.TEAM)
	await process_frame
	g._update_brute(0.1)
	check(g.brute_id == 0, "no brute before the last minute")
	g.time_left = 59.5
	g._update_brute(0.1)
	check(g.brute_id != 0 and g.soldiers.has(g.brute_id), "brute arrives in the last minute")
	var b = g.soldiers[g.brute_id]
	check(b.brute and b.max_hp == 1000.0 and b.hp == 1000.0 and b.team == 2, "1000 HP, own team (enemy of everyone)")
	check(g.enemies(b, g.me()) and g.enemies(b, g.soldiers[-1]) and g.enemies(g.soldiers[-1], b), "player and both bot teams are its enemies")
	b.protect = 0.0
	g.damage_soldier(b, 400.0, 1, "test")
	check(b.hp == 600.0, "bullets hurt it")
	# it kills things and kills never touch a third team score
	var foe = g.soldiers[-1]
	foe.protect = 0.0
	g.damage_soldier(foe, 500.0, b.id, "SMASH")
	check(not foe.alive and g.team_score.size() == 2, "brute can kill a bot without breaking the team score")
	g.damage_soldier(b, 700.0, 1, "test")
	check(not b.alive and b.respawn == 0.0, "brute dies for good (no respawn)")
	for i in range(400):
		g._update_rules(0.05)
	check(not g.soldiers[g.brute_id].alive, "stays dead")
	# survival: after 3 minutes
	g = _start(main, idx, Data.SURVIVAL)
	await process_frame
	g._update_brute(100.0)
	check(g.brute_id == 0, "survival: not yet at 100 s")
	g._update_brute(90.0)
	check(g.brute_id != 0, "survival: brute after 3 minutes")
	# other maps never get one
	g = _start(main, 0, Data.TEAM)
	await process_frame
	g.time_left = 30.0
	for i in range(5):
		g._update_rules(0.1)
	check(g.brute_id == 0 and not g.brute_on, "other maps have no brute")
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
