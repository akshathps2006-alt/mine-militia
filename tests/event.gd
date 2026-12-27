extends SceneTree
## v6.4: jump master, winter event, skins: godot --headless --path . --script tests/event.gd
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	var Data = load("res://scripts/data.gd")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(Data.CHUTES.size() == 8 and Data.CHUTES.slice(0, 3).all(func(c): return c.price == 0), "three free and five paid parachutes")
	main.profile.event_winter = 0
	main.profile.event_winter_claimed = false
	main.profile.owned_skins = []
	main.profile.equipped_skins = {}
	# duo: bots wait for the player and jump with them
	main.start_solo_royale(Data.NYC_MAP, 2)
	var g = main.game
	g.set_process(false)
	var me = g.me()
	var mate = g.soldiers.values().filter(func(o): return o.id != me.id and o.team == me.team)[0]
	check(me.aboard and mate.aboard, "both on the plane")
	mate.jump_x = 0.0
	for i in 200: g._process(1.0 / 60.0)
	check(mate.aboard and me.aboard, "bot waits for the jump master")
	g.player_jump()
	check(not me.aboard and not mate.aboard and mate.chute, "bot jumped with the player")
	# solo: bots still jump by themselves
	main.start_solo_royale(Data.NYC_MAP, 1)
	g = main.game
	g.set_process(false)
	# event progress counts finished New York royale matches
	main._on_match_ended({"mode": Data.ROYALE, "kills": 0, "place": 5, "rows": [], "title": "x", "wave": 0})
	check(main.profile.event_winter == 1, "match counted")
	for i in 6:
		main._on_match_ended({"mode": Data.ROYALE, "kills": 0, "place": 5, "rows": [], "title": "x", "wave": 0})
	check(main.profile.event_winter == Data.WINTER_MATCHES, "progress capped at 5")
	# events and weapon screens build
	main.show_events(main.show_home)
	check(main.screen_name == "events", "events screen opens")
	main.profile.event_winter_claimed = true
	main.profile.owned_skins = ["winter_pistol"]
	main.profile.equipped_skins = {"0": "winter_pistol"}
	main.apply_settings()
	main.show_weapons(main.show_home)
	check(main.screen_name == "weapons", "weapons screen opens")
	main.show_skin(Data.SKINS[0], main.show_home)
	check(main.screen_name == "skin", "skin screen opens")
	# skin stats apply to the local player offline
	main.start_solo(0)
	g = main.game
	g.set_process(false)
	me = g.me()
	check(not g.skin_of(me, Data.PISTOL).is_empty(), "skin active on the pistol")
	check(g.skin_of(me, Data.ASSAULT).is_empty(), "no skin on the assault rifle")
	me.slots[0] = Data.PISTOL
	me.slot = 0
	me.fire_cd = 0.0
	me.mags[Data.PISTOL] = 12
	g.try_fire(me)
	check(absf(me.fire_cd - 0.26 / 1.2) < 0.001, "fire rate +20%")
	me.reload = 0.0
	g.start_reload(me)
	check(absf(me.reload - 0.9 * 0.95) < 0.001, "reload -5%")
	# wave emote event
	main.profile.event_wave = 0
	main.profile.event_wave_claimed = false
	main.profile.owned_emotes = []
	main.profile.emote = ""
	main._on_match_ended({"mode": Data.SURVIVAL, "kills": 10, "place": 0, "rows": [], "title": "x", "wave": 3, "story": {}})
	main._on_match_ended({"mode": Data.SURVIVAL, "kills": 30, "place": 0, "rows": [], "title": "x", "wave": 3, "story": {}})
	check(main.profile.event_wave == Data.WAVE_KILLS, "survival kills add up to 25 and stop")
	main.show_events(main.show_home)
	check(main.screen_name == "events", "events screen with two events opens")
	main.profile.event_wave_claimed = true
	main.profile.owned_emotes = ["wave"]
	main.profile.emote = "wave"
	main.apply_settings()
	main.start_solo(0)
	g = main.game
	g.set_process(false)
	me = g.me()
	check(g.emote_id == "wave", "equipped emote reaches the game")
	g.play_emote(me)
	check(me.emote_t > 2.0, "emote plays above the player")
	for i in 10: g._process(1.0 / 60.0)
	main.profile.emote = ""
	main.apply_settings()
	check(g.emote_id == "", "no emote when none is equipped")
	load("res://scripts/screens.gd").vault(main, main.show_home, 2)
	check(main.screen_name == "vault", "vault emote tab opens")
	check(main._clean_skins({"0": "winter_pistol", "5": "hack", "9": "winter_pistol"}) == {"0": "winter_pistol"}, "host keeps only valid skins")
	check(main._clean_skins("x").is_empty(), "bad skin data ignored")
	for i in range(3): Art_check()
	print("EVENT TEST failures: ", failures)
	quit()
func Art_check() -> void:
	var Art = load("res://scripts/art.gd")
	check(Art.skin_texture(0) != null and Art.skin_big() != null, "skin textures")
