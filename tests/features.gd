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
	var keep: int = Data.MAPS.size() - 1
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
	check(game.camera.zoom.x < 0.45, "7x sees much further")
	p[0].slots[p[0].slot] = Data.PISTOL
	run(1.5)
	check(game.scope == 3, "changing to the pistol lowers the scope to 3x")
	game.scope = 1
	run(1.5)
	check(absf(game.camera.zoom.x - 0.9) < 0.01, "1x is the normal view")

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
