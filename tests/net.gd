extends SceneTree
## Two-process LAN test:
##   godot --headless --path . --script tests/net.gd -- host &
##   godot --headless --path . --script tests/net.gd -- join

const PORT := 8951
var failures := 0
var role := "host"
var main: Node

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + role + ": " + what)
	if not ok:
		failures += 1

func _initialize() -> void:
	_run()

func wait_for(cond: Callable, what: String, seconds := 20.0) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while not cond.call() and Time.get_ticks_msec() < end:
		await process_frame
	check(cond.call(), what)

func pause(seconds: float) -> void:
	await create_timer(seconds).timeout

func _run() -> void:
	role = OS.get_cmdline_user_args()[0]
	main = load("res://scenes/Main.tscn").instantiate()
	main.name = "Main"
	root.add_child(main)
	await process_frame
	var game = main.game
	main.fill_bots = false
	main.profile.mode = 0
	main.profile.map = 0
	main.profile.name = "Same" # both pick one name
	main.profile.hero = 8 if role == "host" else 5 # G-ON and ORI
	main.profile.look = {"hat": 10 if role == "host" else 6, "glasses": 1, "outfit": 3}
	main.profile.look = load("res://scripts/wardrobe.gd").clean(main.profile.look)
	if role == "host":
		main.host_game(PORT)
		await wait_for(func(): return main.lobby.size() == 2, "client appears in the lobby")
		check(main.lobby.values()[1].name == "Same 2", "duplicate player name is made unique")
		main._change_me("ready")
		await wait_for(func(): return main.lobby.values().all(func(e): return e.ready), "both ready")
		main.start_online_match()
		var other: int = main.lobby.keys()[1]
		var them = game.soldiers[other]
		var me = game.me()
		# stand both on open floor so the client has a clear shot
		check(them.look.hat == 6 and them.look.outfit == 3, "client's avatar arrives on the host")
		await pause(2.0)
		await wait_for(func(): return me.deaths >= 1, "client's bullets kill the host", 40.0)
		check(them.kills >= 1, "client is credited with the kill")
		await wait_for(func(): return me.alive, "host respawns")
		await wait_for(func(): return them.flame > 0.0, "client's ability reaches the host")
		await pause(1.5)
		# shock the client, then drop a black hole
		me.power_cd = 0.0
		var end := Time.get_ticks_msec() + 15000
		while them.shock <= 0.0 and Time.get_ticks_msec() < end:
			me.protect = 0.0
			me.aim = (them.pos - me.pos).normalized()
			me.pos = them.pos + Vector2(-120, 0)
			me.power_cd = 0.0
			game.use_power(me)
			await pause(0.5)
		check(them.shock > 0.0, "host's shock hits the client")
		await wait_for(func(): return me.punch > 0.0 or me.hp < me.max_hp - 1.0 or them.punch > 0.0, "client's punch reaches the host")
		game.net_zone.rpc(2, them.pos, 1)
		await pause(1.0)
		game.kill_limit = 1
		game._check_limits()
		check(game.over, "match ends at the kill limit")
		await pause(2.0)
		main._host_return_to_lobby()
		await pause(1.0)
		check(not game.running and main.screen_name == "lobby", "back in the lobby")
		await pause(2.0)
	else:
		await pause(1.5)
		main.join_game("127.0.0.1", PORT)
		await wait_for(func(): return main.lobby.size() == 2, "joined and received the lobby")
		main._change_me("ready")
		await wait_for(func(): return game.running, "match starts on the client")
		var me = game.me()
		var host = game.soldiers[1]
		check(host.look.hat == 10, "host's avatar arrives on the client")
		await pause(1.5)
		var fired := 0
		var end := Time.get_ticks_msec() + 40000
		while host.deaths == 0 and Time.get_ticks_msec() < end:
			# teleport next to the host (movement is client-owned) and shoot
			me.pos = host.pos + Vector2(120, 0)
			me.vel = Vector2.ZERO
			me.aim = (host.pos - me.pos).normalized()
			var before: int = me.mags[me.weapon()]
			game.try_fire(me)
			fired += int(me.mags[me.weapon()] < before)
			await process_frame
		check(host.deaths >= 1, "client sees the host die (fired %d)" % fired)
		check(me.kills >= 1, "client's own score updates")
		await wait_for(func(): return host.alive, "client sees the host respawn")
		await pause(0.5)
		me.power_cd = 0.0
		game.use_power(me)
		await wait_for(func(): return me.shock > 0.0, "client receives the shock")
		var punched := Time.get_ticks_msec() + 3000
		while Time.get_ticks_msec() < punched and game.zones.is_empty():
			me.pos = host.pos + Vector2(45, 0)
			me.vel = Vector2.ZERO
			game.try_punch(me)
			await process_frame
		await wait_for(func(): return not game.zones.is_empty(), "client receives the black hole")
		await wait_for(func(): return game.over, "client gets the results")
		await wait_for(func(): return not game.running and main.screen_name == "lobby", "client returns to the lobby")
	print("%s done, %d failures" % [role, failures])
	quit(1 if failures > 0 else 0)
