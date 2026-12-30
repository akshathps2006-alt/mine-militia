extends SceneTree
## New guns, dual guns and the SG hero:
##   godot --headless --path . --script tests/guns.gd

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

func run_for(seconds: float) -> void:
	for i in range(int(seconds / STEP)):
		game._process(STEP)

func begin(hero: int) -> void:
	main._begin({"mode": Data.DEATHMATCH, "map": 0, "difficulty": 1, "online": false, "my_id": 1, "roster": [main._entry(1, main.profile, 0), main._entry(-1, main.profile, 1)]})
	game = main.game
	game.set_process(false)
	game.me().hero = hero

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(Data.WEAPONS.size() == 18 and Data.SCOPE_MAX.size() == 18, "18 guns, scope table matches")
	for w in range(Data.WEAPONS.size()):
		check(Art_ok(w), "gun %s has art" % Data.WEAPONS[w].name)
	begin(Data.VIPER)
	var me = game.me()
	var foe = game.soldiers[-1]
	foe.pos = Vector2(5000, 100) # out of the way
	for w in [Data.ARC, Data.MINIGUN, Data.SPAS, Data.UZI, Data.MP5, Data.DEAGLE, Data.AK47, Data.P90, Data.MP40, Data.M1887]:
		me.slots.assign([w, Data.PISTOL])
		me.slot = 0
		me.dual = false
		me.mags[w] = Data.WEAPONS[w].mag
		me.fire_cd = 0.0
		me.reload = 0.0
		game.bullets.clear()
		me.aim = Vector2.RIGHT
		game.try_fire(me)
		check(game.bullets.size() == Data.WEAPONS[w].pellets and me.mags[w] == Data.WEAPONS[w].mag - 1, "%s fires %d bullet(s)" % [Data.WEAPONS[w].name, Data.WEAPONS[w].pellets])
	check(Data.WEAPONS[Data.ARC].damage == 15.0 and Data.WEAPONS[Data.ARC].pellets == 3, "arc gun: 3 balls of 15 damage")
	# dual guns
	for w in Data.DUALABLE:
		me.slots.assign([w, Data.PISTOL])
		me.slot = 0
		me.dual = true
		me.dual_w = w
		me.mags[w] = game.mag_max(me, w)
		me.fire_cd = 0.0
		game.bullets.clear()
		game.try_fire(me)
		check(game.bullets.size() == 2 and game.mag_max(me, w) == Data.WEAPONS[w].mag * 2, "dual %s fires two and holds a double magazine" % Data.WEAPONS[w].name)
	# taking a second copy of an uzi from the ground makes it dual
	me.slots.assign([Data.UZI, Data.PISTOL])
	me.slot = 0
	me.dual = false
	game.pickups.clear()
	game.pickups.append({"pos": me.pos, "kind": Data.UZI, "timer": 0.0, "once": true})
	game.net_taken(0, 1)
	check(me.dual and me.dual_w == Data.UZI and game.is_dual(me, Data.UZI) and not game.is_dual(me, Data.PISTOL), "a second UZI is held in the other hand")
	# SG
	begin(Data.SG)
	me = game.me()
	foe = game.soldiers[-1]
	me.pos = Vector2(1000, 600)
	me.aim = Vector2.RIGHT
	me.power_cd = 0.0
	foe.pos = me.pos + Vector2(400, 0)
	foe.net_pos = foe.pos
	foe.hp = 100.0
	foe.protect = 0.0
	me.max_hp = 1e6
	me.hp = 1e6
	run_for(1.0)
	check(me.sg_stage == 0, "SG starts with the red ball")
	me.aim = Vector2.RIGHT
	foe.pos = me.pos + Vector2(400, 0)
	foe.net_pos = foe.pos
	foe.vel = Vector2.ZERO
	game.use_power(me)
	check(me.sg_stage == 1 and me.power_cd > 26.0 and game.sg_balls.size() == 1, "red ball fired, yellow is next, 27 s cooldown")
	var x0: float = foe.pos.x
	print("DBG start ", me.pos, foe.pos, game.sg_balls)
	run_for(0.2)
	print("DBG 0.2 ", foe.pos, game.sg_balls, foe.hp)
	run_for(0.4)
	check(foe.knock.length() > 100.0 or foe.pos.x > x0 + 30.0, "the red ball repels whoever it hits")
	print("DBG foe ", foe.hp, " alive ", foe.alive, " protect ", foe.protect, " balls ", game.sg_balls.size(), " pos ", foe.pos, me.pos)
	check(foe.hp < 100.0, "and hurts a little")
	game.soldiers[-1].hp = 100.0
	run_for(28.0)
	check(me.power_cd <= 0.0 and me.sg_stage == 1, "after the cooldown the yellow ball is ready")
	foe.pos = me.pos + Vector2(900, 0)
	foe.net_pos = foe.pos
	me.aim = Vector2.RIGHT
	game.use_power(me)
	run_for(1.3)
	check(game.zones.any(func(z): return z.kind == Data.HOLE) , "yellow ball becomes a pulling black hole")
	check(me.sg_stage == 0, "then red comes again")
	game.zones.clear()
	me.hp = 1e6
	run_for(61.0)
	me.hp = 1e6
	check(me.sg_stage == 2, "unused for 60 s the supreme orange is ready")
	# orange goes through a wall and blasts
	game.solids.append(Rect2(me.pos.x + 150.0, me.pos.y - 300.0, 40.0, 600.0))
	game._build_buckets()
	foe.pos = me.pos + Vector2(1100, 0)
	foe.net_pos = foe.pos
	foe.hp = 100.0
	foe.protect = 0.0
	me.aim = Vector2.RIGHT
	game.use_power(me)
	run_for(0.5)
	print("DBG orange ", game.sg_balls, " me ", me.pos, me.alive, me.sg_stage, me.power_cd)
	check(game.sg_balls.size() == 1 and game.sg_balls[0].pos.x > me.pos.x + 200.0, "the orange ball passes through a solid wall")
	run_for(4.0)
	check(foe.hp < 100.0, "the orange blast hurts everyone within 20 m (hp %.0f)" % foe.hp)
	check(game.sg_balls.is_empty() and me.sg_stage == 0, "orange is spent, back to red")
	# Ava's alcohol fire must burn (and then end) in a normal mode too
	begin(Data.AVA)
	me = game.me()
	me.power_cd = 0.0
	me.aim = Vector2.RIGHT
	game.use_power(me)
	check(game.pools.size() == 1, "Ava throws alcohol in deathmatch")
	run_for(2.0)
	check(game.pools.size() == 1 and game.pools[0].age > 1.9, "the fire pool keeps burning in deathmatch")
	run_for(Data.AVA_FLAME_TIME + 3.0)
	check(game.pools.is_empty(), "and burns out")
	print("guns done, %d failures" % failures)
	quit(1 if failures > 0 else 0)

func Art_ok(w: int) -> bool:
	return load("res://scripts/art.gd").gun_texture(w) != null
