extends SceneTree
## Headless smoke test: godot --headless --path . --script tests/smoke.gd
## Plays every mode on every map with a scripted player and checks invariants.

var failures := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + what)

func _initialize() -> void:
	_run()

func _run() -> void:
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var game = main.game
	var data = load("res://scripts/data.gd")
	for map in range(data.MAPS.size()):
		if data.MAPS[map].get("royale", false):
			continue # covered by tests/royale.gd
		var solids: Array = data.MAPS[map].solids
		for p in data.MAPS[map].spawns:
			for r: Rect2 in solids:
				check(not Rect2(p - Vector2(13, 28), Vector2(26, 56)).intersects(r), "map %d spawn %s is inside a block" % [map, p])
		for p in data.MAPS[map].pickups:
			check(not solids.any(func(r): return r.has_point(p.pos)), "map %d pickup %s is inside a block" % [map, p.pos])
		for mode in range(3):
			main.profile.map = map
			main.start_solo(mode)
			game.set_process(false)
			var kills := 0
			var deaths := 0
			for frame in range(60 * 90):
				if game.over:
					break
				var s = game.me()
				# aim at the nearest enemy, shoot, throw grenades and use powers
				var target: int = game._pick_target(s)
				if s.alive and target != 0:
					s.aim = (game.soldiers[target].pos - s.pos).normalized()
					game.try_fire(s)
					if frame % 240 == 0:
						game.throw_grenade(s)
					if frame % 600 == 0:
						game.use_power(s)
				game._process(1.0 / 60.0)
				for o in game.soldiers.values():
					check(o.pos.is_finite() and o.pos.x >= 0 and o.pos.x <= game.world.x and o.pos.y >= 0 and o.pos.y <= game.world.y, "soldier left the world")
			for o in game.soldiers.values():
				kills += o.kills
				deaths += o.deaths
			print("map %d mode %d: kills=%d deaths=%d wave=%d lives=%d over=%s" % [map, mode, kills, deaths, game.wave, game.lives, game.over])
			if mode == 2:
				check(game.wave >= 2 or game.over or (kills > 0 and game.wave >= 1), "survival did not progress on map %d" % map)
			else:
				check(deaths > 0, "nobody died in 90 seconds on map %d" % map)
			main._back_to_home()
			game.set_process(true)
	# two fingers at once: fly with the left stick while firing with the right
	main.start_solo(0)
	var hud = main.hud
	var homes: Dictionary = hud._all_controls()
	var left: Vector2 = homes.move[0]
	var right: Vector2 = homes.aim[0]
	for step in [[0, left, left + Vector2(0, -80)], [1, right, right + Vector2(80, 0)]]:
		var down := InputEventScreenTouch.new()
		down.index = step[0]
		down.position = step[1]
		down.pressed = true
		hud._input(down)
		var drag := InputEventScreenDrag.new()
		drag.index = step[0]
		drag.position = step[2]
		hud._input(drag)
	var inp: Dictionary = hud.read_input(Vector2.ZERO)
	check(inp.jet and inp.fire and inp.aim.x > 0.5, "dual-stick touch input: %s" % inp)
	main._back_to_home()
	print("SMOKE TEST %s (%d failures)" % ["PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)
