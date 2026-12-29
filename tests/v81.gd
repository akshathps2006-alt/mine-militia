extends SceneTree
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	var G = load("res://scripts/game.gd")
	var g = G.new()
	root.add_child(g)
	check(g.ping_ms == -1, "offline game has no ping")
	g._update_ping(0.5)
	check(g.ping_ms == -1, "offline ping stays unset")
	g.online = true
	g.net_pong(Time.get_ticks_msec() - 40)
	check(g.ping_ms >= 35 and g.ping_ms < 200, "pong sets ping ~40 ms (%d)" % g.ping_ms)
	var main_src := FileAccess.get_file_as_string("res://scripts/main.gd")
	check(main_src.contains("NADE_INFO") and main_src.contains("_weapons_extra"), "weapons screen lists melee and grenades")
	check(main_src.contains("signal tapped") and main_src.contains("play_emote"), "lobby portrait can play emotes")
	print("failures: ", failures)
	quit(failures)
