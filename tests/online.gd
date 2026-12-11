extends SceneTree
## End-to-end: needs the matchmaker running locally (MM_WINDOW short) - see tests/run_online.sh
const Data := preload("res://scripts/data.gd")
var failures := 0
func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", what)
func _initialize() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var mode := OS.get_environment("ONLINE_MODE")
	if mode == "":
		mode = "br"
	main.profile.server = "127.0.0.1:" + OS.get_environment("MM_PORT")
	main._mm_begin(mode)
	var t := 0.0
	while t < 60.0 and not main.game.running:
		await create_timer(0.25).timeout
		t += 0.25
	check(main.game.running, "match started after matchmaking (%.1fs)" % t)
	if main.game.running:
		var n: int = main.game.soldiers.size()
		var expect: int = 30 if mode == "br" else 8
		check(n == expect, "roster filled to %d (got %d)" % [expect, n])
		check(main.public, "flagged as a public match")
		check(main.game.me() != null and not main.game.me().bot, "I am a human soldier")
		check(main.game.mode == (Data.ROYALE if mode == "br" else (Data.TEAM if mode == "team" else Data.DEATHMATCH)), "mode matches")
		var humans := 0
		for s in main.game.soldiers.values():
			if not s.bot:
				humans += 1
		check(humans == int(OS.get_environment("EXPECT_HUMANS")), "human count %d" % humans)
		# let it run, positions must keep syncing and the match must not crash
		await create_timer(6.0).timeout
		check(main.game.running and main.game.soldiers.size() >= expect - 1, "still running after 6 s")
	print("ONLINE TEST ", "PASSED" if failures == 0 else "FAILED", " (", failures, " failures)")
	quit(1 if failures > 0 else 0)
