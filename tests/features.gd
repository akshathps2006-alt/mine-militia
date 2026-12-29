extends SceneTree
## Hiding grass, the falling map, scope, punch, settings and avatar:
##   godot --headless --path . --script tests/features.gd

const STEP := 1.0 / 60.0
var failures := 0
var main: Node
var game: Node2D
var Data = load("res://scripts/data.gd")
var Wardrobe = load("res://scripts/wardrobe.gd")

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize() -> void:
	_run()

func setup(map := 0) -> Array:
	main.profile.map = map
	main.start_solo(0)
	game.set_process(false)
	var me = game.me()
	var other = null
	for id in game.soldiers.keys():
		if id != me.id:
			if other == null:
				other = game.soldiers[id]
			else:
				game.soldiers.erase(id)
	other.bot = false
	for s in [me, other]:
		s.protect = 0.0
		s.hp = 100.0
	me.pos = Vector2(300, 1272)
	other.pos = Vector2(700, 1272)
	other.net_pos = other.pos
	me.aim = Vector2.RIGHT
	return [me, other]

func run(seconds: float) -> void:
	for i in range(int(round(seconds / STEP))):
		for s in game.soldiers.values():
			s.since_hit = 0.0
		game._process(STEP)

func _run() -> void:
	var saved := FileAccess.get_file_as_bytes("user://profile.cfg") if FileAccess.file_exists("user://profile.cfg") else PackedByteArray()
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	game = main.game

	# hiding grass
	var p := setup()
	var bush: Vector2 = game.bushes[0]
	p[1].pos = bush - Vector2(0, 28)
	p[1].net_pos = p[1].pos
	run(0.1)
	check(p[1].hidden() and game._pick_target(p[0]) == 0, "standing in grass hides you from enemies")
	game.try_fire(p[1])
	check(not p[1].hidden(), "shooting from the grass gives you away")
	run(1.1)
	check(p[1].hidden(), "you are hidden again a second later")
	p[1].pos += Vector2(90, 0)
	p[1].net_pos = p[1].pos
	run(0.1)
	check(not p[1].hidden(), "leaving the grass shows you")

	# bottomless map
	var keep: int = 4
	p = setup(keep)
	check(game.falls and game.world.x >= 4000 and game.world.y >= 2800, "SKYFALL KEEP is big and has no floor")
	p[0].pos = Vector2(800, game.world.y - 40)
	p[0].vel = Vector2(0, 600)
	for i in range(10):
		game._move(p[0], 0.0, false, STEP)
	check(p[0].pos.y < 200.0, "falling out of the bottom comes back at the top (y %.0f)" % p[0].pos.y)
	var landed := false
	for i in range(600):
		game._move(p[0], 0.0, false, STEP)
		landed = landed or p[0].grounded
		check_speed(p[0])
		if landed:
			break
	check(landed or p[0].vel.y <= 700.0, "fall speed is capped")
	p[0].pos = Vector2(280, 250)
	p[0].vel = Vector2.ZERO
	for i in range(120):
		game._move(p[0], 0.0, false, STEP)
	check(p[0].grounded and absf(p[0].pos.y - 392.0) < 1.0, "a ledge stops the fall")

	# scope
	p = setup()
	var seen := {Data.PISTOL: 3, Data.ASSAULT: 4, Data.SHOTGUN: 4, Data.SNIPER: 7, Data.ROCKET: 6}
	for w in seen:
		p[0].slots[p[0].slot] = w
		game.scope = 1
		var top := 1
		for i in range(10):
			game.cycle_scope()
			top = maxi(top, game.scope)
		check(top == seen[w], "%s scope goes up to %dx" % [Data.WEAPONS[w].name, seen[w]])
	p[0].slots[p[0].slot] = Data.SNIPER
	game.scope = 7
	run(1.5)
	check(game.camera.zoom.x < 0.6 and game.camera.zoom.x > 0.5, "7x sees much further (0.56)")
	p[0].slots[p[0].slot] = Data.PISTOL
	run(1.5)
	check(game.scope == 3, "changing to the pistol lowers the scope to 3x")
	game.scope = 1
	run(1.5)
	check(absf(game.camera.zoom.x - 1.4) < 0.02, "1x is the Mini Militia view")

	# punch
	p = setup()
	check(game.punch_target(p[0]) == null, "no punch button when nobody is close")
	p[1].pos = p[0].pos + Vector2(45, 0)
	p[1].net_pos = p[1].pos
	check(game.punch_target(p[0]) == p[1], "punch button appears next to an enemy")
	game.try_punch(p[0])
	game.try_punch(p[0])
	check(is_equal_approx(p[1].hp, 75.0), "a punch takes 25 HP, once per swing (%.0f)" % p[1].hp)
	run(0.6)
	game.try_punch(p[0])
	check(p[1].hp < 51.0, "the next swing lands after the cooldown (%.0f)" % p[1].hp)

	# AWM
	p = setup()
	p[0].slots[p[0].slot] = Data.AWM
	p[0].mags[Data.AWM] = Data.WEAPONS[Data.AWM].mag
	game.try_fire(p[0])
	run(0.5)
	check(is_equal_approx(p[1].hp, 25.0), "AWM hit takes 75 HP (%.0f)" % p[1].hp)
	check(Data.WEAPONS[Data.AWM].reload == 1.5, "AWM reloads in 1.5s")

	# flamethrower: stronger up close, burns grass for 15s
	var hp_near := 0.0
	var hp_far := 0.0
	for gap in [70.0, 250.0]:
		p = setup()
		game.bushes.clear()
		p[0].slots[p[0].slot] = Data.FLAMER
		p[0].mags[Data.FLAMER] = 140
		p[1].pos = p[0].pos + Vector2(gap, 0)
		p[1].net_pos = p[1].pos
		for i in range(20):
			p[0].fire_cd = 0.0
			p[0].aim = Vector2.RIGHT
			game.try_fire(p[0])
			run(0.05)
		if gap < 100.0:
			hp_near = p[1].hp
		else:
			hp_far = p[1].hp
	check(hp_near < hp_far and hp_far < 100.0, "flame hurts more near (%.0f) than far (%.0f)" % [hp_near, hp_far])
	p = setup()
	p[0].slots[p[0].slot] = Data.FLAMER
	p[0].mags[Data.FLAMER] = 140
	var spot: Vector2 = p[0].pos + Vector2(120, 0)
	game.bushes = [spot + Vector2(0, 28)]
	game.bush_burn.clear()
	game.bush_burn.append(0.0)
	p[1].pos = Vector2(2000, 1272)
	p[1].net_pos = p[1].pos
	game.try_fire(p[0])
	check(game.bush_burn[0] > 14.5, "flame burns the grass")
	p[1].pos = spot
	p[1].net_pos = spot
	run(14.0)
	check(game.bush_burn[0] > 0.0 and not game._bush_at(spot), "burnt grass hides nobody")
	run(1.2)
	check(game.bush_burn[0] == 0.0 and game._bush_at(spot), "grass is back after 15 seconds")

	# laser
	p = setup()
	game.bushes.clear()
	p[0].slots[p[0].slot] = Data.LASER
	p[0].mags[Data.LASER] = 160
	for i in range(20):
		p[0].fire_cd = 0.0
		p[0].aim = Vector2.RIGHT
		game.try_fire(p[0])
		run(0.05)
	check(absf(p[1].hp - 56.0) < 3.0 and not game.beams.is_empty(), "laser burns steadily, 44 HP per second (%.0f)" % p[1].hp)

	# web bomb
	p = setup()
	p[1].pos = p[0].pos + Vector2(60, 0)
	p[1].net_pos = p[1].pos
	game._web_burst(p[0].pos + Vector2(40, 0), p[0].id)
	check(p[1].web > 4.9 and p[0].web == 0.0, "web holds the enemy, not the thrower")
	var before: float = p[1].pos.x
	for i in range(30):
		game._move(p[1], 1.0, true, STEP)
	check(absf(p[1].pos.x - before) < 1.0, "a webbed enemy cannot move")
	run(5.2)
	check(p[1].web == 0.0, "the web lets go after 5 seconds")

	# spider bomb
	p = setup()
	p[0].extras[2] = 1
	p[0].nade = Data.SPIDER
	p[1].pos = Vector2(2200, 1272)
	p[1].net_pos = p[1].pos
	game.throw_grenade(p[0])
	run(2.0)
	var trap_found := false
	for z in game.zones:
		trap_found = trap_found or z.kind == Data.SPIDER
	check(trap_found, "spider bomb stops on an object and waits")
	var trap_pos: Vector2 = game.zones[0].pos
	p[1].hp = 100.0
	var hp_spider := 100.0
	p[1].pos = trap_pos + Vector2(0, -20)
	p[1].net_pos = p[1].pos
	run(0.8)
	check(p[1].spider > 0.0, "spider catches an enemy that walks into it")
	run(5.7)
	check(absf((hp_spider - p[1].hp) - 25.0) < 3.0, "spider bites 5 HP/s for 5s (%.1f)" % (hp_spider - p[1].hp))

	# sensor blast
	p = setup()
	p[0].extras[0] = 1
	p[0].nade = Data.SENSOR
	p[0].aim = Vector2.DOWN
	game.throw_grenade(p[0])
	run(2.0)
	check(game.zones.size() == 1 and game.zones[0].kind == Data.SENSOR, "sensor sticks where it lands")
	p[1].hp = 100.0
	p[1].pos = game.zones[0].pos + Vector2(40, -20)
	p[1].net_pos = p[1].pos
	run(0.8)
	check(p[1].hp < 60.0 and game.zones.is_empty(), "sensor blows up when an enemy comes near (%.0f)" % p[1].hp)

	# ice wall
	p = setup()
	p[0].extras[3] = 1
	p[0].nade = Data.ICE
	p[0].aim = Vector2.RIGHT
	game.throw_grenade(p[0])
	check(game.walls.size() == 1 and absf(game.walls[0].hp - 30.0) < 0.01, "ice wall has 30 HP")
	var wall_x: float = game.walls[0].rect.get_center().x
	p[1].pos = Vector2(wall_x + 120.0, 1272)
	p[1].net_pos = p[1].pos
	p[1].hp = 100.0
	p[0].mags[p[0].weapon()] = 30
	p[0].slots[p[0].slot] = Data.PISTOL
	p[0].mags[Data.PISTOL] = 12
	p[0].aim = Vector2.RIGHT
	game.try_fire(p[0])
	run(0.6)
	check(p[1].hp == 100.0 and game.walls[0].hp < 30.0, "the wall stops bullets and takes the damage")
	p[0].fire_cd = 0.0
	p[0].aim = Vector2.RIGHT
	game.try_fire(p[0])
	run(0.6)
	check(game.walls.is_empty(), "two pistol shots break the wall")

	# title screen
	main.show_title()
	await process_frame
	check(main.screen_name == "title", "title screen shows first")
	main.show_home()

	# avatar
	var bad: Dictionary = Wardrobe.clean({"hat": 999, "hair": -4, "glasses": "x"})
	check(bad.hat == Wardrobe.NAMES.hat.size() - 1 and bad.hair == 0 and bad.glasses == 0, "bad avatar data is clamped")
	for key in Wardrobe.NAMES:
		for i in range(Wardrobe.NAMES[key].size()):
			var look: Dictionary = Wardrobe.default_look()
			look[key] = i
			var art = load("res://scripts/art.gd")
			if art.head(Color.RED, Color.WHITE, look) == null or art.torso(Color.RED, Color.WHITE, look.outfit, look.skin) == null or art.boot(look.shoes, look.skin) == null:
				check(false, "art for %s %d" % [key, i])
	check(Wardrobe.COLORS.size() == Wardrobe.NAMES.color.size(), "every wardrobe item draws")
	main.profile.look = Wardrobe.clean({"hat": 6, "beard": 3})
	main._back_to_home()
	game.set_process(true)
	main.start_solo(0)
	check(game.me().look.hat == 6 and game.me().look.beard == 3, "your avatar is worn in the match")
	main._back_to_home()

	# settings, music and screens
	var Screens = load("res://scripts/screens.gd")
	check(main.sfx.track == "menu", "lobby music plays on the menu")
	Screens.settings(main, main.show_home)
	await process_frame
	check(main.screen_name == "settings", "settings opens")
	Screens.hud_editor(main, main.show_home)
	await process_frame
	check(main.screen_name == "hud", "HUD editor opens")
	Screens.wardrobe(main, main.show_home, 6)
	await process_frame
	check(main.screen_name == "avatar", "wardrobe opens")
	main.back_action.call()
	check(main.screen_name == "home", "back returns home")
	main.profile.hud = {"grenade": Vector2(0.25, 0.5)}
	main.profile.fx = false
	main.profile.music = false
	main.profile.graphics = 0
	main.apply_settings()
	main._save_profile()
	main._load_profile()
	check(main.profile.hud.grenade == Vector2(0.25, 0.5) and not main.profile.fx and not main.profile.music and main.profile.graphics == 0, "settings are saved")
	main.start_solo(0)
	check(main.sfx.track == "battle" and not main.sfx._music.playing, "music off keeps the match quiet")
	main.hud.use_touch = true
	main.hud.size = Vector2(1280, 720)
	check(main.hud._buttons().grenade[0].is_equal_approx(Vector2(320, 360)), "a moved button is where you put it")
	check(game.quality == 0, "low graphics reaches the game")
	main.profile.music = true
	main.apply_settings()
	check(main.sfx._music.playing, "music on starts it again")
	main._back_to_home()

	if saved.is_empty():
		DirAccess.remove_absolute("user://profile.cfg")
	else:
		FileAccess.open("user://profile.cfg", FileAccess.WRITE).store_buffer(saved)
	print("FEATURE TEST %s (%d failures)" % ["PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)

func check_speed(s) -> void:
	if s.vel.y > 700.5:
		check(false, "fall speed above cap: %.0f" % s.vel.y)
