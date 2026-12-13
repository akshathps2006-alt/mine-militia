extends SceneTree
## Story level 1 (needs cloud/story_mode.pck): godot --headless --path . --script tests/story.gd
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
	var man = JSON.parse_string(FileAccess.get_file_as_string("res://cloud/manifest.json")).packs[0]
	check(Packs.finish_download({"id": "story_mode", "version": "1", "sha256": man.sha256}), "download verified and mounted")
	check(Story.installed(), "story installed")
	check(main._map_names().size() == 7, "story map hidden from the map picker")
	main.start_story(1, false)
	var g = main.game
	g.set_process(false)
	var me = g.me()
	me.hp = 1000000.0
	me.max_hp = 1000000.0
	var seen_boss := false
	for step in 6000:
		g._process(1.0 / 60.0)
		me.hp = 1000000.0
		if g.story_boss_id != 0:
			seen_boss = true
		if g.over:
			break
		# the player wipes out every enemy the moment it appears, bosses included after a pause
		for o in g.soldiers.values():
			if o.bot and o.alive and (not o.boss or step % 600 == 599):
				g.net_died(o.id, 1, "t")
	check(seen_boss, "boss appeared after the waves")
	check(g.over, "level ended when the boss died")
	check(g.wave == g.story.waves.size() + 1, "wave count matches the story")
	Packs.remove("story_mode")
	print("STORY TEST failures: ", failures)
	quit()
