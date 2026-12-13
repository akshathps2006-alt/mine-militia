extends SceneTree
## Battle royale duo/squad: godot --headless --path . --script tests/squad.gd
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	var Data = load("res://scripts/data.gd")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	for sq in [1, 2, 4]:
		main.start_solo_royale(Data.ROYALE_MAP, sq)
		var g = main.game
		g.set_process(false)
		var me = g.me()
		var mates = g.soldiers.values().filter(func(o): return o.id != me.id and o.team == me.team)
		check(sq == 1 or mates.size() == sq - 1, "squad %d has %d mates" % [sq, mates.size()])
		if sq > 1:
			check(not g.enemies(me, mates[0]), "mate is not an enemy")
		var foe = g.soldiers.values().filter(func(o): return o.id != me.id and o.team != me.team)[0]
		check(g.enemies(me, foe), "stranger is an enemy")
		for i in 120: g._process(1.0 / 60.0)
		if sq > 1:
			# kill everyone except my squad -> win
			for o in g.soldiers.values():
				if o.team != me.team and o.alive:
					g.net_died(o.id, -1, "x")
			g._check_royale_end()
			check(g.over, "squad %d wins when other teams are gone" % sq)
	print("SQUAD TEST failures: ", failures)
	quit()
