extends SceneTree
## Coins, ranks, store, melee, killstreaks: godot --headless --path . --script tests/economy.gd
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run()
func _run() -> void:
	var Data = load("res://scripts/data.gd")
	var Store = load("res://scripts/store.gd")
	var Social = load("res://scripts/social.gd")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.profile.owned_skins = []
	main.profile.equipped_skins = {}
	main.profile.owned_chutes = [0, 1, 2]
	# ranks
	check(Data.RANKS.size() == 10 and Data.RANKS[0].name == "SOLDIER" and Data.RANKS[9].name == "GENERAL", "ten ranks, soldier to general")
	var steps: Array = []
	for i in range(9): steps.append(Data.rank_step(i))
	var rising := true
	for i in range(1, 9): if steps[i] <= steps[i - 1]: rising = false
	check(rising, "each promotion needs more XP: " + str(steps))
	check(Data.rank_of(0) == 0 and Data.rank_of(steps[0] - 1) == 0 and Data.rank_of(steps[0]) == 1, "rank boundaries")
	var total := 0
	for st in steps: total += st
	check(Data.rank_of(total) == 9 and Data.rank_of(total * 5) == 9 and Data.rank_progress(total)[1] == 0, "top rank is General")
	# coins and xp from matches
	main.profile.coins = 0
	main.profile.rxp = 0
	main._award({"title": "DRAW", "mode": Data.DEATHMATCH, "kills": 3, "place": 0, "wave": 0})
	check(main.profile.coins == 5 and main.profile.rxp == 44, "normal game = 5 coins, 44 xp (got %d, %d)" % [main.profile.coins, main.profile.rxp])
	main._award({"title": "CHAMPION!", "mode": Data.ROYALE, "kills": 2, "place": 0, "wave": 0})
	check(main.profile.coins == 20, "battle royale win = 15 coins")
	main._award({"title": "ELIMINATED  •  #12 OF 30", "mode": Data.ROYALE, "kills": 0, "place": 12, "wave": 0})
	check(main.profile.coins == 25, "battle royale loss = 5 coins")
	main.profile.rxp = Data.rank_step(0) - 5
	main._award({"title": "DRAW", "mode": Data.DEATHMATCH, "kills": 0, "place": 0, "wave": 0})
	check(main._award_note.contains("PROMOTED TO LIEUTENANT"), "promotion message")
	# store: skins
	main.profile.coins = 999
	check(Store.buy_skin(main, "winter_ak").begins_with("Not enough"), "AK skin needs 1000 coins")
	main.profile.coins = 1000
	check(Store.buy_skin(main, "winter_ak") == "" and main.profile.coins == 0 and main.profile.owned_skins.has("winter_ak"), "AK skin bought for 1000")
	check(main.profile.equipped_skins.get("14", "") == "winter_ak", "AK skin equipped")
	check(Store.buy_skin(main, "winter_ak") == "You already own this.", "no double purchase")
	check(Store.buy_skin(main, "winter_pistol") == "Not for sale.", "event skin is not sold")
	var sk: Dictionary = Store.skin_by_id("winter_ak")
	check(is_equal_approx(sk.rate, 1.2) and is_equal_approx(sk.damage, 1.1), "AK skin: +20% fire rate, +10% damage")
	main.profile.coins = 9999
	check(Store.buy_skin(main, "flame_wall").begins_with("Not enough"), "flaming wall needs 10000")
	main.profile.coins = 10000
	check(Store.buy_skin(main, "flame_wall") == "" and main._my_skins().get("-1", "") == "flame_wall", "flaming wall bought and travels with the player")
	# parachutes from 100
	var prices: Array = []
	for c in Data.CHUTES: if c.price > 0: prices.append(c.price)
	check(prices[0] == 100 and prices.size() >= 4, "parachutes start at 100: " + str(prices))
	main.profile.coins = 99
	check(Store.buy_chute(main, 3).begins_with("Not enough"), "100 coin chute")
	main.profile.coins = 100
	check(Store.buy_chute(main, 3) == "" and main.profile.owned_chutes.has(3) and main.profile.chute == 3, "chute bought and equipped")
	# crates: 50 coins, 3 per month
	main.profile.coins = 1000
	main.profile.crate_month = ""
	var before: int = main.profile.coins
	var r1: Dictionary = Store.buy_crate(main)
	check(not r1.has("error"), "crate 1 opens: " + str(r1.get("text")))
	check(main.profile.coins == before - 50 + int(r1.coins), "crate costs 50")
	check(not Store.buy_crate(main).has("error") and not Store.buy_crate(main).has("error"), "crates 2 and 3 open")
	check(Store.buy_crate(main).has("error") and Store.crates_left(main) == 0, "4th crate refused this month")
	main.profile.crate_month = "1999-01"
	check(Store.crates_left(main) == 3, "limit resets next month")
	main.profile.coins = 10
	check(Store.buy_crate(main).has("error"), "not enough coins for a crate")
	# screens
	for t in range(5):
		Store.screen(main, main.show_home, t)
		await process_frame
		check(main.screen_name == "store", "store tab %d opens" % t)
	Social.profile_screen(main, main.show_home)
	await process_frame
	check(main.screen_name == "profile", "profile opens")
	Social.inspect_screen(main, {"name": "Rahul", "pid": "MM-AB32CD94", "rxp": 5000, "hero": 1, "look": main.profile.look}, main.show_home)
	await process_frame
	check(main.screen_name == "inspect", "inspect other player's profile opens")
	Screens_check(main)
	# gameplay: melee, streaks, reload sounds
	main.profile.map = 0
	main.start_solo(Data.DEATHMATCH)
	var g = main.game
	g.set_process(false)
	var me = g.me()
	check(g.reload_key(Data.AK47) != g.reload_key(Data.PISTOL) and g.reload_key(Data.SHOTGUN) != g.reload_key(Data.SNIPER) and g.reload_key(Data.ASSAULT) != g.reload_key(Data.MINIGUN), "guns have different reload sounds")
	check(g.pickups.any(func(p): return p.kind is String and p.kind == "katana"), "melee weapons lie on the map")
	var enemy = null
	for o in g.soldiers.values():
		if o != me: enemy = o
	for o in g.soldiers.values():
		if o != me: o.pos = Vector2(100, 50)
	me.melee = 3
	me.pos = Vector2(1400, 600)
	enemy.pos = me.pos + Vector2(100, 0)
	enemy.hp = 200.0
	enemy.max_hp = 200.0
	enemy.protect = 0.0
	me.protect = 0.0
	me.aim = Vector2.RIGHT
	g._resolve_punch(me, Vector2.RIGHT, Data.MELEE[3].reach)
	check(enemy.hp < 200.0 and absf((200.0 - enemy.hp) - Data.MELEE[3].damage) < 0.6, "katana hits for 55 at 100 px (hp %.0f)" % enemy.hp)
	me.melee = 0
	enemy.hp = 200.0
	g._resolve_punch(me, Vector2.RIGHT, Data.MELEE[0].reach)
	check(enemy.hp == 200.0, "fists cannot reach 100 px")
	me.kills = 0
	g._kill_call(me)
	g._kill_call(me)
	check(g.banner == "DOUBLE KILL", "double kill banner: " + g.banner)
	g._kill_call(me)
	check(g.banner.contains("TRIPLE KILL") and g.banner.contains("KILLING SPREE"), "triple kill and killing spree: " + g.banner)
	print("failures: ", failures)
	quit(failures)

func Screens_check(main) -> void:
	main.profile.owned_chutes = [0, 1, 2]
	load("res://scripts/screens.gd").vault(main, main.show_home, 1)
	check(main.screen_name == "vault", "vault shows locked parachutes")
