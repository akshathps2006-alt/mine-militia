extends SceneTree
## Checks every hero ability and grenade type against its design numbers:
##   godot --headless --path . --script tests/abilities.gd

const STEP := 1.0 / 60.0
var failures := 0
var main: Node
var game: Node2D
var Data = load("res://scripts/data.gd")

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize() -> void:
	_run()

## Fresh offline match with one player and one idle opponent on open floor.
func setup(hero: int) -> Array:
	main.start_solo(0)
	game.set_process(false)
	game.bushes.clear() # no accidental hiding places
	var me = game.me()
	var other = null
	for id in game.soldiers.keys():
		if id != me.id:
			if other == null:
				other = game.soldiers[id]
			else:
				game.soldiers.erase(id)
	other.bot = false # an idle target without bot AI
	me.hero = hero
	me.power_cd = 0.0
	for s in [me, other]:
		s.protect = 0.0
		s.hp = 60.0
	me.pos = Vector2(300, 1272)
	other.pos = Vector2(420, 1272)
	other.net_pos = other.pos
	me.aim = Vector2.RIGHT
	return [me, other]

## Advance the simulation without natural health regeneration.
func run(seconds: float) -> void:
	for i in range(int(round(seconds / STEP))):
		for s in game.soldiers.values():
			s.since_hit = 0.0
		game._process(STEP)

func near(a: float, b: float, slack := 0.6) -> bool:
	return absf(a - b) <= slack

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	game = main.game
	main.profile.map = 0

	var cooldowns := {Data.WU: 40.0, Data.ORI: 50.0, Data.LUKE: 45.0, Data.INVI: 50.0, Data.GON: 40.0}
	for hero in cooldowns:
		var p := setup(hero)
		game.use_power(p[0])
		check(near(p[0].power_cd, cooldowns[hero], 0.01), "%s cooldown is %ds" % [Data.HEROES[hero].name, cooldowns[hero]])

	var p := setup(Data.WU)
	game.use_power(p[0])
	run(5.9)
	check(p[0].hidden() and game._pick_target(p[1]) == 0, "WU is grass and untargetable at 5.9s")
	run(0.2)
	check(not p[0].hidden(), "WU turns back after 6s")
	p = setup(Data.WU)
	game.use_power(p[0])
	game.try_fire(p[0])
	check(p[0].grass == 0.0, "shooting ends the grass disguise")

	p = setup(Data.ORI)
	game.use_power(p[0])
	game.try_fire(p[0])
	check(game.bullets.is_empty(), "ORI cannot shoot while a flame circle")
	run(5.5)
	check(near(p[1].hp, 45.0), "ORI takes 3 HP/s for 5s (enemy %.1f)" % p[1].hp)
	check(near(p[0].hp, 75.0), "ORI absorbs that health (ORI %.1f)" % p[0].hp)

	p = setup(Data.LUKE)
	game.use_power(p[0])
	run(6.5)
	check(near(p[0].hp, 90.0), "LUKE heals 5 HP/s for 6s (%.1f)" % p[0].hp)
	check(near(p[1].hp, 60.0), "LUKE ring does not heal enemies")

	p = setup(Data.INVI)
	game.use_power(p[0])
	run(2.4)
	check(p[0].hidden(), "INVI invisible at 2.4s")
	run(0.2)
	check(not p[0].hidden(), "INVI visible after 2.5s")

	p = setup(Data.GON)
	game.use_power(p[0])
	run(0.5)
	check(p[1].shock > 0.0, "G-ON shock ball hits")
	game._move(p[1], 0.0, true, STEP)
	check(not p[1].jetting, "shocked enemy cannot use the jetpack")
	run(5.5)
	check(near(p[1].hp, 55.0), "shock takes 1 HP/s for 5s (%.1f)" % p[1].hp)
	game._move(p[1], 0.0, true, STEP)
	check(p[1].jetting, "jetpack works again after 5s")
	p = setup(Data.GON)
	p[0].aim = Vector2.LEFT
	game.use_power(p[0])
	run(2.0)
	check(p[1].shock == 0.0 and near(p[1].hp, 60.0), "a missed shock does nothing")

	p = setup(Data.VIPER)
	check(p[0].grenades == 3 and p[0].smokes == 0 and p[0].holes == 0, "spawn with 3 frags only")
	p[0].smokes = 1
	p[0].nade = Data.SMOKE
	game.throw_grenade(p[0])
	check(p[0].smokes == 0 and p[0].nade == Data.FRAG, "smoke is used up and selection returns to frag")
	run(1.35)
	check(game.zones.size() == 1, "smoke cloud appears")
	var cloud: Vector2 = game.zones[0].pos
	p[1].pos = cloud
	p[1].net_pos = cloud
	p[1].hp = 100.0
	run(2.0)
	check(near(p[1].hp, 70.0, 1.0), "smoke takes 15 HP/s (%.1f)" % p[1].hp)
	p[0].pos = Vector2(2400, 400)
	p[1].pos = Vector2(2000, 1272)
	p[1].net_pos = p[1].pos
	run(10.7)
	check(game.zones.size() == 1, "smoke still there near 12.9s")
	run(0.4)
	check(game.zones.is_empty(), "smoke gone after 13s")

	p = setup(Data.VIPER)
	game.net_zone(Data.HOLE, Vector2(700, 1260), p[0].id)
	var start: float = p[0].pos.x
	p[0].pos = Vector2(520, 1272)
	for i in range(60):
		game._move(p[0], -1.0, false, STEP) # trying to run away
		game._update_zones(STEP)
	check(p[0].pos.x > 560.0, "black hole drags in a player running away (x %.0f)" % p[0].pos.x)
	run(2.1)
	check(game.zones.is_empty(), "black hole closes after 3s")

	var smoke := 0
	var hole := 0
	var rolls := {}
	for i in range(4000):
		var kind: String = game._roll_special()
		rolls[kind] = rolls.get(kind, 0) + 1
		if kind == "hole":
			hole += 1
		elif kind == "smoke":
			smoke += 1
	check(rolls.sensor > rolls.hole * 0.9 and rolls.web < rolls.spider and rolls.spider < rolls.hole and absf(rolls.ice - rolls.hole) < 200, "rarity: smoke > sensor > hole = ice > spider > web %s" % rolls)
	check(smoke > hole * 2 and hole > 300, "smoke is found more often than black hole (%d / %d)" % [smoke, hole])

	main.lobby = {1: {"name": "Akku"}, 2: {"name": "x"}}
	check(main.unique_name("akku", 2) == "akku 2", "duplicate names get a number")
	check(main.unique_name("Akku", 1) == "Akku", "your own name is not a duplicate")
	check(main.clean_name("   ") == "Soldier", "blank names fall back")

	print("ABILITY TEST %s (%d failures)" % ["PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)
