extends SceneTree
## Story chapter 1 (needs cloud/story_mode.pck): godot --headless --path . --script tests/story.gd
const Story := preload("res://scripts/story.gd")
const Packs := preload("res://scripts/packs.gd")
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	var Data = load("res://scripts/data.gd")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	DirAccess.make_dir_recursive_absolute(Packs.DIR)
	DirAccess.copy_absolute("res://cloud/story_mode.pck", Packs.file_for("story_mode") + ".part")
	var man = JSON.parse_string(FileAccess.get_file_as_string("res://cloud/manifest.json")).packs
	var entry = man.filter(func(p): return p.id == "story_mode")[0]
	check(Packs.finish_download({"id": "story_mode", "version": "4", "sha256": entry.sha256}), "download verified and mounted")
	check(Story.installed(), "story installed")
	check(main._map_names().size() == 7, "bank map hidden from the map picker")
	main.story_data = Story.load_level(1)
	main.story_pos = 1
	check(main.story_data.sequence.size() == 5, "five story steps")
	# fight 1: Viper vs the thieves
	main._story_fight("thieves")
	var g = main.game
	g.set_process(false)
	var me = g.me()
	check(me.hero == Data.VIPER, "you play VIPER in the shootout")
	for step in 600:
		g._process(1.0 / 60.0)
		me.hp = 100000.0
	var thieves = g.soldiers.values().filter(func(o): return o.bot)
	check(thieves.size() == 3 and thieves[0].anchor != Vector2.ZERO, "three thieves hiding at their cover")
	for o in thieves: g.net_died(o.id, 1, "t")
	for step in 5: g._process(1.0 / 60.0)
	check(g.over, "shootout won when thieves are dead")
	# fight 2: Ava vs the robot
	main._story_fight("robot")
	g = main.game
	g.set_process(false)
	me = g.me()
	check(me.hero == Data.AVA, "you play AVA in the boss fight")
	var robot = null
	for step in 900:
		g._process(1.0 / 60.0)
		me.hp = 100000.0
		if robot == null:
			for o in g.soldiers.values():
				if o.robot: robot = o
	check(robot != null and robot.max_hp == 500.0, "robot with 500 HP appeared")
	var punched := false
	
	me.pos = robot.pos + Vector2(-200, 0)
	me.net_pos = me.pos
	me.hp = 100.0
	var states := {}
	for step in 4000:
		g._process(1.0 / 60.0)
		states[robot.ai_state] = true
		if me.hp < 100.0 - 49.0 and not punched: punched = true
		if me.hp < 30.0: me.hp = 100.0
		if states.has("punch") and states.has("laser") and states.has("missiles"): break
	check(states.has("laser") and states.has("missiles") and states.has("punch"), "robot uses laser, missiles and punch")
	check(punched, "punch hurts for about 50")
	robot.hp = 240.0
	for step in 30: g._process(1.0 / 60.0)
	check(g.story_half, "thieves join at half health")
	me.hp = 100000.0
	check(g.soldiers.values().filter(func(o): return o.bot and not o.robot).size() == 3, "three thieves joined")
	for o in g.soldiers.values():
		if o.bot: g.net_died(o.id, 1, "t")
	for step in 10: g._process(1.0 / 60.0)
	check(g.over, "level won after robot and thieves are down")
	Packs.remove("story_mode")
	print("STORY TEST failures: ", failures)
	quit()
