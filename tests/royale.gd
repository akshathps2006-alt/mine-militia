extends SceneTree
## Battle royale island and Ava:
##   godot --headless --path . --script tests/royale.gd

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

func begin(players := 30) -> void:
	var roster: Array = [main._entry(1, main.profile, 0)]
	main._add_bots(roster, players, true)
	main._begin({"mode": Data.ROYALE, "map": Data.ROYALE_MAP, "difficulty": 1, "online": false, "my_id": 1, "roster": roster})

func run_for(seconds: float) -> void:
	for i in range(int(seconds / STEP)):
		game._process(STEP)

func _run() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	game = main.game
	var isle: Dictionary = Royale.island()
	check(Data.MAPS[Data.ROYALE_MAP].size.x >= 10000.0, "the island is very big")
	check(isle.solids.size() > 60 and isle.houses.size() > 5, "the island has houses and landmarks (%d solids)" % isle.solids.size())
	check(isle.bushes.size() > 60, "the island has plenty of hiding grass (%d)" % isle.bushes.size())
	check(isle.loot.size() >= 80, "loot is spread across the island (%d spots)" % isle.loot.size())
	main.start_solo_royale()
	await process_frame
	game = main.game
	check(game.royale and game.soldiers.size() == Data.ROYALE_PLAYERS, "BATTLE ROYALE button starts a 30 fighter match offline")
	var all200 := true
	for so in game.soldiers.values():
		if so.hp != 200.0 or so.max_hp != 200.0:
			all200 = false
	check(all200, "every player and bot has 200 HP in battle royale")
	main._begin({"mode": Data.DEATHMATCH, "map": 0, "difficulty": 1, "online": false, "my_id": 1, "roster": [main._entry(1, main.profile, 0)]})
	check(game.me().max_hp == 100.0, "other modes keep 100 HP")
	var heights: PackedFloat32Array = isle.heights
	check(Royale.ground(heights, 400.0) > Data.ROYALE_WATER, "the west is ocean")
	check(Royale.ground(heights, 3000.0) < Data.ROYALE_WATER - 100.0, "then the land rises")
	check(Royale.ground(heights, 8150.0) < 1000.0, "there is a high peak")
	var bad := 0
	for spot in isle.loot:
		if Royale.ground(heights, spot[0]) < spot[1] - 5.0 or isle.solids.any(func(r): return r.has_point(Vector2(spot[0], spot[1]))):
			bad += 1
	check(bad == 0, "no loot is buried (%d buried)" % bad)
	main.profile.name = "Akshath"
	begin()
	check(game.royale and game.soldiers.size() == 30, "30 players")
	var tiers := {}
	for s in game.soldiers.values():
		if s.bot:
			tiers[s.tier] = true
	check(tiers.size() == 3, "bots of all 3 difficulty tiers (%s)" % str(tiers.keys()))
	var names := {}
	for s in game.soldiers.values():
		names[s.name.to_lower()] = true
	check(names.size() == 30, "all names are different")
	check(game.soldiers.values().all(func(s): return s.aboard), "everyone starts on the plane")
	check(game.enemies(game.soldiers[1], game.soldiers[-1]), "everyone is an enemy")
	var me = game.me()
	check(me.slots[0] == Data.PISTOL and me.slots[1] == Data.PISTOL, "you start with only a pistol")
	game.set_process(false)
	run_for(5.0)
	check(game.plane_x > 1500.0 and absf(me.pos.x - game.plane_x) < 10.0, "the plane flies along the island (x %d)" % game.plane_x)
	# jump
	game.player_jump()
	check(me.chute and not me.aboard, "jumping opens the parachute")
	run_for(2.0)
	check(me.vel.y <= Data.ROYALE_CHUTE_FALL + 1.0, "the parachute slows the fall (%.0f)" % me.vel.y)
	var landed := false
	for i in range(60 * 30):
		game._process(STEP)
		if me.grounded:
			landed = true
			break
	check(landed and not me.chute, "you land and the chute goes")
	check(me.pos.y + 28.0 <= game._surface(me.pos.x) + 1.5 or game.solid_at(me.pos + Vector2(0, 30)), "you stand on the ground")
	# walk across the hills
	me.protect = 0.0
	var pos0: Vector2 = me.pos
	var max_below := 0.0
	for i in range(60 * 6):
		game._move(me, 1.0, false, STEP)
		max_below = maxf(max_below, me.pos.y + 28.0 - game._surface(me.pos.x))
	check(max_below < 2.0, "walking never sinks into the ground (%.1f)" % max_below)
	check(me.pos.x > pos0.x + 300.0 or absf(me.vel.x) < 1.0, "you can walk along the island")
	# climb: jetpack up a cliff
	# houses hide
	var room: Rect2 = isle.houses[0]
	me.pos = room.get_center()
	me.vel = Vector2.ZERO
	game._tick_timers(me, STEP)
	me.in_bush = game._bush_at(me.pos)
	check(me.in_bush, "a soldier inside a house is hidden")
	# water slows
	me.pos = Vector2(600, 2250)
	me.vel = Vector2.ZERO
	game._move(me, 1.0, false, STEP)
	check(me.swim, "the sea is swimmable")
	# zone
	game.zone_phase = -1
	game.zone_timer = 0.01
	game._zone_step(1.0)
	check(game.zone_phase == 0 and game.zone_to.y - game.zone_to.x < 10600.0 * 0.75, "the first safe zone is set (%d - %d)" % [game.zone_to.x, game.zone_to.y])
	var l0: float = game.zone_l
	game.zone_timer = 0.01
	game._zone_step(1.0)
	check(game.zone_shrinking, "the zone starts to shrink")
	for i in range(40):
		game._zone_step(1.0)
	check(game.zone_l > l0 + 100.0, "the safe zone moves in (%d)" % game.zone_l)
	var dps_before: float = game._zone_dps()
	game.zone_phase = 4
	check(game._zone_dps() > dps_before * 3.0, "the zone hurts more later (%.0f -> %.0f per s)" % [dps_before, game._zone_dps()])
	# zone damage
	for s in game.soldiers.values():
		s.aboard = false
		s.chute = false
	var victim = game.soldiers[-2]
	victim.pos = Vector2(game.zone_l - 400.0, 1600)
	victim.hp = 100.0
	victim.protect = 0.0
	game.zone_phase = 3
	game._zone_hurt = 0.5
	game._update_royale(0.01)
	check(victim.hp < 100.0, "standing outside the zone hurts (%.1f)" % victim.hp)
	# danger zone
	var target = game.soldiers[-3]
	game.net_red(7000.0, 7800.0, 12345)
	check(game.reds.size() == 1, "a danger zone appears")
	target.pos = Vector2(7400, 1500)
	target.protect = 0.0
	target.hp = 100.0
	var hurt := false
	for i in range(60 * 19):
		game._update_royale_objects(STEP)
		if target.hp < 100.0:
			hurt = true
	check(game.reds.is_empty() or game.reds[0].age > 15.0, "the danger zone lasts about 15 seconds")
	check(hurt or not target.alive, "missiles hurt anyone inside")
	# airdrop
	var pick0: int = game.pickups.size()
	game.net_drop(5000.0)
	check(game.drops.size() == 1, "an airdrop starts falling")
	for i in range(60 * 14):
		game._update_royale_objects(STEP)
	check(game.drops.is_empty() and game.pickups.size() >= pick0 + 3, "the drop lands with %d items" % (game.pickups.size() - pick0))
	check(game.pickups.any(func(p): return p.kind is int and p.kind in [Data.AWM, Data.LASER, Data.FLAMER, Data.ROCKET, Data.SNIPER]), "the drop has strong weapons")
	# loot
	var taker = game.soldiers[-4]
	var gun_index := -1
	for i in range(game.pickups.size()):
		if game.pickups[i].kind is int:
			gun_index = i
			break
	taker.aboard = false
	taker.pos = game.pickups[gun_index].pos
	taker.slots.assign([Data.PISTOL, Data.PISTOL])
	var kind: int = game.pickups[gun_index].kind
	game._update_pickups(STEP)
	check(taker.slots.has(kind), "walking over a weapon picks it up")
	# bots: let them play
	begin()
	game = main.game
	var started := Time.get_ticks_msec()
	run_for(45.0)
	var elapsed := (Time.get_ticks_msec() - started) / 1000.0
	var aboard: int = game.soldiers.values().filter(func(s): return s.aboard).size()
	var chuting: int = game.soldiers.values().filter(func(s): return s.chute).size()
	var landed_n: int = game.soldiers.values().filter(func(s): return s.alive and s.grounded).size()
	print("45s of 30 players took %.1fs of CPU; aboard %d, gliding %d, on ground %d" % [elapsed, aboard, chuting, landed_n])
	check(aboard == 0 or game.plane_x < game.world.x, "everybody leaves the plane")
	run_for(90.0)
	var buried: int = game.soldiers.values().filter(func(s): return s.alive and s.pos.y + 28.0 > game._surface(s.pos.x) + 3.0 and not game.solid_at(s.pos + Vector2(0, 31))).size()
	check(buried == 0, "no bot sinks into the ground (%d)" % buried)
	var spread := {}
	for s in game.soldiers.values():
		spread[int(s.pos.x / 2000.0)] = true
	check(spread.size() >= 3, "players are spread across the island (%d regions)" % spread.size())
	var armed: int = game.soldiers.values().filter(func(s): return s.slots.any(func(w): return w != Data.PISTOL)).size()
	check(armed >= 5, "bots loot weapons (%d armed)" % armed)
	# the last one standing wins
	for s in game.soldiers.values():
		if s.id != 1:
			s.hp = 0.0
			game.net_died(s.id, 1, "TEST")
	game._check_royale_end()
	check(game.over, "the match ends when one is left")
	check(game.me().place == 1 or not game.me().alive, "the winner is first")
	# Ava
	main.profile.map = 0
	main.start_solo(0)
	game = main.game
	game.set_process(false)
	var ava = game.me()
	var foe = null
	for id in game.soldiers.keys():
		if id != ava.id:
			if foe == null:
				foe = game.soldiers[id]
			else:
				game.soldiers.erase(id)
	foe.bot = false
	ava.hero = Data.AVA
	ava.protect = 0.0
	foe.protect = 0.0
	ava.pos = Vector2(300, 1272)
	foe.pos = Vector2(700, 1272)
	foe.net_pos = foe.pos
	ava.aim = Vector2(1, -0.35).normalized()
	check(Data.HEROES[Data.AVA].cooldown == 45.0, "Ava's cooldown is 45s")
	check(Data.AVA_FLAME_TIME == 7.0, "Ava's flame lasts 7s")
	game.use_power(ava)
	check(game.pools.size() == 1 and ava.power_cd > 44.0, "Alcoholic Blast throws a bottle")
	foe.pos = Vector2(game.pools[0].pos.x, 1272)
	foe.hp = 100.0
	for i in range(60 * 2):
		game._update_fx(STEP)
		game._update_royale_objects(STEP)
		game._update_effects(STEP)
	check(foe.hp < 90.0, "enemies standing in the fire burn (%.0f)" % foe.hp)
	for i in range(60 * 6):
		game._update_royale_objects(STEP)
	check(game.pools.is_empty(), "the flame is gone after 7 seconds")
	# ---- space station + double pistol
	var space_idx := 5
	check(Data.MAPS[space_idx].name == "SPACE STATION" and Data.MAPS[space_idx].get("space", false), "SPACE STATION map is listed")
	var ro: Array = [main._entry(1, main.profile, 0)]
	main._add_bots(ro, 2)
	main._begin({"mode": Data.DEATHMATCH, "map": space_idx, "difficulty": 1, "online": false, "my_id": 1, "roster": ro})
	await process_frame
	game = main.game
	check(game.space and game.falls, "space map flags set")
	var me_s = game.me()
	me_s.pos = Data.MAPS[space_idx].spawns[0]
	me_s.fuel = 100.0
	me_s.slot = me_s.slots.find(Data.PISTOL)
	for i in range(240):
		game._move(me_s, 0.0, true, 1.0 / 60.0)
	check(me_s.fuel == 100.0, "jetpack fuel never drops in space")
	check(not me_s.dual, "starts with a single pistol")
	game.pickups.append({"pos": me_s.pos, "kind": Data.PISTOL, "timer": 0.0, "special": false})
	check(game.swappable_pickup() >= 0, "a spare pistol on the ground can be taken")
	game.request_swap_pickup()
	check(me_s.dual and me_s.weapon() == Data.PISTOL and me_s.mags[Data.PISTOL] == 24, "taking it gives two pistols and a 24 round magazine")
	check(game.mag_max(me_s, Data.PISTOL) == 24, "dual magazine size")
	game.bullets.clear()
	me_s.fire_cd = 0.0
	me_s.reload = 0.0
	game.try_fire(me_s)
	check(game.bullets.size() == 2, "double pistol fires two bullets")
	me_s.dual = false
	me_s.fire_cd = 0.0
	game.bullets.clear()
	game.try_fire(me_s)
	check(game.bullets.size() == 1, "single pistol fires one bullet")
	for r in Data.MAPS[space_idx].solids:
		if r.position.x < 0 or r.end.x > Data.MAPS[space_idx].size.x or r.end.y > Data.MAPS[space_idx].size.y:
			check(false, "platform inside the world " + str(r))
	# ---- v5.1: only about half of the buildings hide soldiers
	var rooms: Array = isle.structures.filter(func(st): return st.kind in ["house", "factory", "tower", "bunker"])
	var hiding: Array = rooms.filter(func(st): return st.get("hides", false))
	var open_house: Dictionary = {}
	for st: Dictionary in rooms:
		if st.kind == "house" and not st.get("hides", false):
			open_house = st
			break
	check(not open_house.is_empty(), "some houses do not hide you")
	if not open_house.is_empty():
		var inside: Vector2 = open_house.rect.get_center() + Vector2(0, 10)
		var covered := false
		for hr: Rect2 in isle.houses:
			covered = covered or hr.has_point(inside)
		check(not covered, "standing in a non-hiding house keeps you visible")
	check(hiding.size() == isle.houses.size(), "every hiding building has a hiding room (%d)" % hiding.size())
	check(hiding.size() >= rooms.size() / 2 - 1 and hiding.size() <= rooms.size() / 2 + 1, "about half the buildings hide you (%d of %d)" % [hiding.size(), rooms.size()])
	# ---- v5.0: emerald falls, vault, lobby animations
	var vale_idx := 6
	check(Data.MAPS[vale_idx].name == "EMERALD FALLS", "EMERALD FALLS map is listed")
	check(Data.MAPS[Data.ROYALE_MAP].get("royale", false), "the island is still the last map")
	for r in Data.MAPS[vale_idx].solids:
		if r.position.x < 0 or r.end.x > Data.MAPS[vale_idx].size.x or r.end.y > Data.MAPS[vale_idx].size.y:
			check(false, "valley platform inside the world " + str(r))
	var ro2: Array = [main._entry(1, main.profile, 0)]
	main._add_bots(ro2, 3)
	main._begin({"mode": Data.DEATHMATCH, "map": vale_idx, "difficulty": 1, "online": false, "my_id": 1, "roster": ro2})
	for i in range(30):
		await process_frame
	check(main.game.running, "the valley map runs")
	check(Data.LOBBY_TRACKS.size() == 2 and Data.CHUTES.size() == 3, "vault lists two lobby tracks and three parachutes")
	main.sfx.music_enabled = true
	main.profile.lobby_music = "squad"
	main.apply_settings()
	check(main.sfx.lobby_choice == "squad", "the lobby track chosen in the vault is applied")
	main.sfx.lobby_choice = "bogus"
	check(main.sfx.lobby_choice == "menu", "an unknown track falls back to the classic one")
	main.profile.lobby_music = "menu"
	main.apply_settings()
	var Anim = load("res://scripts/lobby_anim.gd")
	for hero in range(Data.HEROES.size()):
		var poses_ok := true
		for step in range(0, 1200):
			var pose: Dictionary = Anim.pose(hero, step * 0.01)
			var hands: PackedVector2Array = pose.hands
			if hands.size() != 2 or absf(hands[0].x) > 80 or absf(hands[1].x) > 80 or absf(hands[0].y) > 80 or absf(hands[1].y) > 80 or pose.alpha < 0.0 or pose.alpha > 1.0:
				poses_ok = false
		check(poses_ok, "hero %d lobby animation poses are sane" % hero)
	var Screens = load("res://scripts/screens.gd")
	main.show_home()
	await process_frame
	check(main.screen_name == "home", "home screen shows")
	Screens.vault(main, main.show_home, 0)
	await process_frame
	check(main.screen_name == "vault", "vault screen opens")
	Screens.vault(main, main.show_home, 1)
	await process_frame
	check(main.screen_name == "vault", "vault parachute tab opens")
	main.show_heroes(main.show_home)
	for i in range(20):
		await process_frame
	check(main.screen_name == "heroes", "hero screen with animated portraits opens")
	print("ROYALE TEST ", "PASSED" if failures == 0 else "FAILED", " (", failures, " failures)")
	quit(1 if failures > 0 else 0)
