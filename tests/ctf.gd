extends SceneTree
## Capture the flag: godot --headless --path . --script tests/ctf.gd
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	var Data = load("res://scripts/data.gd")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.profile.map = 0
	main.profile.mode = 2
	check(main._quick_mode() == Data.CTF, "quick play maps the third option to CTF")
	for m in [0, 1, 2, 3, 4, 5, 6]:
		main.profile.map = m
		main.start_solo(Data.CTF)
		var g = main.game
		g.set_process(false)
		check(g.flags.size() == 2 and g.flags[0].home.x != g.flags[1].home.x, "map %d has two flag bases" % m)
		for t in range(2):
			var ok := true
			for sp: Vector2 in g._team_spawns(t):
				if sp.distance_to(g.flags[t].home) >= sp.distance_to(g.flags[1 - t].home):
					ok = false
			check(ok and not g._team_spawns(t).is_empty(), "map %d team %d spawns only on its own flag side" % [m, t])
		for i in 300: g._process(1.0 / 60.0)
		check(not g.over, "map %d runs 5 s with bots" % m)
	main.profile.map = 0
	main.start_solo(Data.CTF)
	var g = main.game
	g.set_process(false)
	var me = g.me()
	var foe_flag = g.flags[1 - me.team]
	var own = g.flags[me.team]
	me.pos = foe_flag.pos
	g._update_ctf(0.016)
	check(foe_flag.carrier == me.id, "touching the enemy flag picks it up")
	me.pos = own.home
	g._update_ctf(0.016)
	check(g.team_score[me.team] == 1 and foe_flag.at_home, "bringing it home scores and resets the flag")
	# carrier dies -> flag drops; then own team returns it by touch
	me.pos = foe_flag.pos
	g._update_ctf(0.016)
	for o in g.soldiers.values():
		if o != me:
			o.pos = Vector2(1300, 100)
	me.alive = false
	g._update_ctf(0.016)
	check(foe_flag.carrier == 0 and not foe_flag.at_home, "killed carrier drops the flag")
	me.alive = true
	me.pos = Vector2(1300, 100)
	var mate_team = 1 - me.team
	for s in g.soldiers.values():
		if s.team == mate_team and s.alive:
			s.pos = foe_flag.pos
			break
	g._update_ctf(0.016)
	check(foe_flag.at_home, "the flag's own team returns it by touching it")
	# capture limit ends the match
	g.team_score[me.team] = Data.CTF_CAPTURES - 1
	me.pos = foe_flag.pos
	g._update_ctf(0.016)
	me.pos = own.home
	g._update_ctf(0.016)
	check(g.over, "reaching the capture limit finishes the match")
	print("CTF TEST failures: ", failures)
	quit()
