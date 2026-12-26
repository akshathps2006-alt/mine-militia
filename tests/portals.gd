extends SceneTree
## Neon Arena portals: godot --headless --path . --script tests/portals.gd
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	var Data = load("res://scripts/data.gd")
	var Packs = load("res://scripts/packs.gd")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var j = JSON.parse_string(FileAccess.get_file_as_string("res://packs_src/neon_arena/pack.json"))
	var map: Dictionary = Packs.map_from_json(j.maps[0], "neon_arena")
	check(map.get("solo", false) and map.portals.size() == 2, "neon map is solo-styled with two portals")
	check(map.portals[0].pos.x < 400 and map.portals[1].pos.x > 2400, "portals sit at opposite ends")
	Packs.add_map(map)
	var idx := -1
	for i in Data.MAPS.size():
		if Data.MAPS[i].name == "NEON ARENA": idx = i
	check(idx >= 0, "map registered")
	main.profile.map = idx
	main.start_solo(Data.DEATHMATCH)
	var g = main.game
	g.set_process(false)
	var me = g.me()
	for o in g.soldiers.values():
		if o != me: o.pos = Vector2(1400, 100)
	me.pos = map.portals[0].pos + Vector2(0, -40)
	g._update_portals(0.016)
	check(me.pos.x > 2400, "blue portal sends you to the far end")
	g._update_portals(0.016)
	check(me.pos.x > 2400, "cooldown stops instant ping-pong")
	for i in 100: g._update_portals(0.016)
	me.pos = map.portals[1].pos + Vector2(0, -40)
	g._update_portals(0.016)
	check(me.pos.x < 400, "neon portal sends you back")
	check(g._portal_goal(Vector2(200, 860), Vector2(2600, 860)).x < 400, "bots far away use the portal")
	check(g._portal_goal(Vector2(200, 860), Vector2(300, 860)) == Vector2(300, 860), "bots nearby just walk")
	main.profile.map = idx
	main.start_solo(Data.TEAM)
	g = main.game
	g.set_process(false)
	for i in 900: g._process(1.0 / 60.0)
	check(not g.over, "15 s match with portals and bots runs")
	print("failures: ", failures)
	quit(failures)
