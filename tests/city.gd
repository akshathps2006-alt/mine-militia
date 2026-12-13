extends SceneTree
## New York map, Play Again, Rish:
##   godot --headless --path . --script tests/city.gd

const STEP := 1.0 / 60.0
var failures := 0
var main: Node
var game: Node2D
var Data = load("res://scripts/data.gd")
var Royale = load("res://scripts/royale.gd")

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failures += 1

func _initialize() -> void:
	_run()

func run_for(seconds: float) -> void:
	for i in range(int(seconds / STEP)):
		game._process(STEP)

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var city: Dictionary = Royale.city()
	var heights: PackedFloat32Array = city.heights
	check(Data.MAPS[Data.NYC_MAP].size.x >= 2.0 * Data.MAPS[Data.ROYALE_MAP].size.x, "New York is twice as wide as the Bermuda Triangle")
	check(Data.MAPS[Data.ROYALE_MAP].name == "BERMUDA TRIANGLE", "map 7 is renamed")
	check(Royale.ground(heights, 400.0) > Data.ROYALE_WATER, "New York starts in the ocean")
	check(Royale.ground(heights, 2800.0) < Data.ROYALE_WATER - 100.0, "Liberty Island is land")
	check(Royale.ground(heights, 3700.0) > Data.ROYALE_WATER, "a channel of water follows")
	check(Royale.ground(heights, 6000.0) < Data.ROYALE_WATER - 100.0, "then the city")
	var kinds := {}
	var hides := 0
	var rooms := 0
	for st in city.structures:
		kinds[st.kind] = int(kinds.get(st.kind, 0)) + 1
		if st.kind in ["house", "office", "avengers"]:
			rooms += 1
			if st.get("hides", false):
				hides += 1
	print(kinds)
	check(rooms >= 60, "many buildings (%d)" % rooms)
	check(absf(hides / float(rooms) - 0.5) < 0.05, "half of them hide (%d of %d)" % [hides, rooms])
	check(city.houses.size() == hides, "hiding rooms match leaf signs")
	check(kinds.get("avengers", 0) == 1 and kinds.get("liberty", 0) == 1 and kinds.get("balloon", 0) >= 1, "Avengers Tower, Statue of Liberty and a balloon exist")
	check(city.bushes.size() > 100 and city.loot.size() > 150, "bushes %d, loot %d" % [city.bushes.size(), city.loot.size()])
	var tower_top := 1e9
	for st in city.structures:
		tower_top = minf(tower_top, st.rect.position.y)
	check(tower_top > Data.ROYALE_PLANE_Y + 40.0, "every building stays below the plane (top y %d)" % tower_top)
	var bad := 0
	for spot in city.loot:
		if Royale.ground(heights, spot[0]) < spot[1] - 5.0 or city.solids.any(func(r): return r.has_point(Vector2(spot[0], spot[1]))):
			bad += 1
	check(bad == 0, "no loot is buried (%d)" % bad)
	main.start_solo_royale(Data.NYC_MAP)
	await process_frame
	game = main.game
	check(game.royale and game.world.x == 24000.0 and game.soldiers.size() == Data.ROYALE_PLAYERS, "NEW YORK starts a 30 fighter match")
	check(absf(game.plane_speed() - 860.0) < 1.0, "the plane is twice as fast")
	game.set_process(false)
	run_for(40.0)
	var jumped: int = game.soldiers.values().filter(func(s): return not s.aboard).size()
	check(jumped > 20, "most fighters have jumped after 40 s (%d)" % jumped)
	# drones
	game.drones.clear()
	game._drone_timer = 0.01
	run_for(1.0)
	check(game.drones.size() == 1, "a mystery drone appears")
	var d: Dictionary = game.drones[0]
	d.pos = Vector2(8900, 1000)
	d.base_y = 1000.0
	d.life = 60.0
	var me = game.me()
	me.aboard = false
	me.alive = true
	me.max_hp = 1e6
	me.hp = 1e6
	me.pos = Vector2(d.pos.x, d.pos.y - 200.0)
	me.vel = Vector2.ZERO
	me.chute = false
	run_for(1.5)
	print("DBG ", me.pos, d.pos, me.vel, me.grounded, me.on_drone, me.chute, me.alive, me.aboard, game.drones.size())
	check(me.on_drone == d.id and me.grounded, "a player can land on a drone")
	var x0: float = me.pos.x
	run_for(2.0)
	check(absf(me.pos.x - x0) > 100.0 and me.on_drone == d.id, "the drone carries the player (%d px)" % int(absf(me.pos.x - x0)))
	game.drones.clear()
	# balloon
	var at: Vector2 = city.balloons[0]
	me.pos = Vector2(at.x, at.y - 200.0)
	me.vel = Vector2.ZERO
	run_for(2.0)
	check(me.grounded and absf(me.pos.y + 20.0 - at.y) < 30.0, "a player can stand in the balloon basket")
	# play again restarts battle royale on the same map
	main.last_br_map = Data.NYC_MAP
	main._end_game()
	main.start_solo_royale(main.last_br_map)
	await process_frame
	check(main.game.royale and main.game.world.x == 24000.0, "PLAY AGAIN restarts the same battle royale map")
	# Rish
	main._begin({"mode": Data.DEATHMATCH, "map": 0, "difficulty": 1, "online": false, "my_id": 1, "roster": [main._entry(1, main.profile, 0), main._entry(-1, main.profile, 1)]})
	game = main.game
	game.set_process(false)
	var rish = game.me()
	rish.hero = Data.RISH
	rish.hp = 50.0
	rish.max_hp = 100.0
	rish.protect = 0.0
	game._apply_power(rish, rish.pos, Vector2.RIGHT)
	check(rish.absorb > 2.9, "Rish's power is active")
	game.damage_soldier(rish, 75.0, -1, "")
	check(absf(rish.hp - 87.5) < 0.6, "75 damage heals him by 37.5 (hp %.1f)" % rish.hp)
	run_for(3.2)
	check(rish.absorb <= 0.0, "it lasts 3 seconds")
	var hp_before: float = rish.hp
	game.damage_soldier(rish, 20.0, -1, "")
	check(rish.hp < hp_before, "after it ends he takes damage normally")
	print("city done, %d failures" % failures)
	quit(1 if failures > 0 else 0)
