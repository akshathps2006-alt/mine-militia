extends SceneTree
## v9.2: Story chapter 2 (needs cloud/story_mode.pck and cloud/cherry_plaza.pck)
const Story := preload("res://scripts/story.gd")
const Packs := preload("res://scripts/packs.gd")
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _install(id: String) -> void:
	DirAccess.copy_absolute("res://cloud/%s.pck" % id, Packs.file_for(id) + ".part")
	var man = JSON.parse_string(FileAccess.get_file_as_string("res://cloud/manifest.json")).packs
	var entry = man.filter(func(p): return p.id == id)[0]
	check(Packs.finish_download({"id": id, "version": entry.version, "sha256": entry.sha256}), id + " installed")
func _run(g, n: int, me_hp := true) -> void:
	for step in n:
		g._process(1.0 / 60.0)
		if me_hp: g.me().hp = 100000.0
func _initialize() -> void:
	var Data = load("res://scripts/data.gd")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	DirAccess.make_dir_recursive_absolute(Packs.DIR)
	_install("story_mode")
	var lvl := Story.load_level(2)
	check(not lvl.is_empty(), "story2 parses")
	check(main._story_maps_ok({"map": lvl.map, "fights": {"x": {"map": "NO SUCH MAP"}}}) == false, "a missing map is caught")
	_install("cherry_plaza")
	check(main._story_maps_ok(lvl), "all maps present")
	for id in lvl.scenes:
		for b in lvl.scenes[id]:
			for c in b.get("chars", []):
				if not lvl.cast.has(c.id) and not Data.HEROES.any(func(h): return h.name == c.id) and c.id != "ME":
					check(false, "unknown cast " + str(c.id))
	main.story_data = lvl
	main.story_pos = 1
	# fight 1: 15 evil soldiers with 3 teammates on Cherry Plaza
	main._story_fight("plaza")
	var g = main.game
	g.set_process(false)
	check(Data.MAPS[g.map_index].name == "CHERRY PLAZA", "plaza map")
	check(g.me().hero == Data.VIPER, "play VIPER")
	check(not g.brute_on, "map hulk is off during the story")
	_run(g, 300)
	var allies = g.soldiers.values().filter(func(o): return o.bot and o.team == 0)
	check(allies.size() == 3, "three teammates")
	var most := 0
	var killed := 0
	for round in 60:
		_run(g, 120)
		var evil = g.soldiers.values().filter(func(o): return o.team != 0 and o.alive)
		most = maxi(most, evil.size())
		if g.over: break
		for o in evil:
			g.net_died(o.id, 1, "t")
			killed += 1
	check(most <= 5, "at most 5 alive at once (%d)" % most)
	check(killed >= 1 and killed <= 15, "evil soldiers fall (%d by test, rest by teammates)" % killed)
	_run(g, 10)
	check(g.over, "plaza won after 15 kills")
	# ally respawns
	main._story_fight("plaza")
	g = main.game
	g.set_process(false)
	_run(g, 200)
	var a = g.soldiers.values().filter(func(o): return o.bot and o.team == 0)[0]
	g.net_died(a.id, 1, "t")
	_run(g, 60)
	check(g.soldiers.has(a.id) and not a.alive, "fallen teammate stays")
	_run(g, 600)
	check(a.alive, "teammate gets back up")
	# dying and respawning always lands inside the map and never inside a wall
	for i in 6:
		g.net_died(g.my_id, 1, "t")
		g.me().respawn = 0.01
		_run(g, 40, false)
		var mp = g.me().pos
		var sz = Data.MAPS[g.map_index].size
		check(mp.x > 0 and mp.y > 0 and mp.x < sz.x and mp.y < sz.y and g._spawn_ok(mp), "respawn inside the map (%s)" % str(mp))
	# fight 2: the lab
	main._story_fight("lab")
	g = main.game
	g.set_process(false)
	check(Data.MAPS[g.map_index].name == "SECRET LAB", "lab map")
	_run(g, 480)
	check(g.soldiers.values().filter(func(o): return o.bot and o.team == 0).is_empty(), "alone in the lab")
	check(g.soldiers.values().filter(func(o): return o.team != 0).size() == 3, "three evil soldiers")
	for o in g.soldiers.values().filter(func(o): return o.team != 0):
		g.net_died(o.id, 1, "t")
	_run(g, 10)
	check(g.over, "lab won")
	# fight 3: the hulk
	main._story_fight("hulk")
	g = main.game
	g.set_process(false)
	_run(g, 200)
	var h = g.soldiers.get(g.story_boss_id)
	check(h != null and h.brute and h.max_hp == 1000.0, "hulk with 1000 HP")
	g.damage_soldier(h, 400.0, 1, "t")
	_run(g, 30)
	check(g.story_phase == 1 and g.soldiers.values().filter(func(o): return o.bot and o.team == 0).size() == 3, "below 650: teammates join")
	g.damage_soldier(h, 5000.0, 1, "t")
	check(h.alive and h.hp < 50.0 and h.hp > 0.0, "hulk cannot die before its second form (hp %.0f)" % h.hp)
	_run(g, 5)
	check(g.story_phase == 2 and h.max_hp == 500.0 and h.hp == 500.0 and h.brute_scale > 1.0, "enraged: bigger, 500 HP")
	check(not g.over, "not over yet")
	_run(g, 90)
	g.damage_soldier(h, 5000.0, 1, "t")
	_run(g, 5)
	check(g.over, "hulk below 50 again: level complete")
	# the cut scenes build
	for id in lvl.scenes:
		var sc := Story.Cutscene.new()
		sc.beats = lvl.scenes[id]
		sc.cast = Story.build_cast(lvl, main.profile)
		root.add_child(sc)
		for i in lvl.scenes[id].size():
			await process_frame
			sc._next()
	check(true, "cut scenes play through")
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
