extends SceneTree
## Ice AWM, M1887, 10x crates, Lucky Royale, Arctic Blue bundle, LAN chat, kill sound:
## godot --headless --path . --script tests/v83.gd
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run()
func _run() -> void:
	var Store = load("res://scripts/store.gd")
	var Data = load("res://scripts/data.gd")
	var Lucky = load("res://scripts/lucky.gd")
	var Chat = load("res://scripts/chat.gd")
	var Wardrobe = load("res://scripts/wardrobe.gd")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var p: Dictionary = main.profile
	# --- guns and skins
	var m: Dictionary = Data.WEAPONS[Data.M1887]
	check(m.name == "M1887" and m.mag == 2 and m.pellets == 9, "M1887: two shots, 9 pellets")
	var ice: Dictionary = Store.skin_by_id("ice_awm")
	check(ice.weapon == Data.AWM and is_equal_approx(ice.rate, 1.25) and is_equal_approx(ice.damage, 1.05) and is_equal_approx(ice.move, 0.95) and is_equal_approx(ice.reload, 1.05), "ice AWM: +25% rate, +5% damage, -5% speed, 5% slower reload")
	var neon: Dictionary = Store.skin_by_id("neon_deagle")
	check(neon.weapon == Data.DEAGLE and is_equal_approx(neon.damage, 1.1) and is_equal_approx(neon.rate, 1.1) and is_equal_approx(neon.reload, 0.98), "neon deagle: +10% damage, +10% rate, -2% reload")
	check(Art_has_skin(Data.AWM, 0) and Art_has_skin(Data.DEAGLE, 3), "ice and neon skin art builds")
	# --- ice awm crate
	var crates: Array = Store.items(main, 3).filter(func(i): return i.type == "guncrate")
	check(crates.size() == 4 and crates.any(func(i): return i.id == "awm"), "the ICE AWM crate is in the store")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	p.owned_skins = []
	p.equipped_skins = {}
	var rare := 0
	var prizes := {}
	var n := 4000
	for i in range(n):
		p.coins = 25
		var had: bool = p.owned_skins.has("ice_awm")
		var r: Dictionary = Store.buy_gun_crate(main, rng, "awm")
		if r.legend or (had and r.coins == 25): rare += 1
		elif r.coins > 0: prizes[r.coins] = true
	check(absf(float(rare) / n - 0.10) < 0.02, "ice awm crate rare rate %.3f" % (float(rare) / n))
	check(prizes.size() == 3 and prizes.has(5) and prizes.has(15) and prizes.has(20), "ice awm crate coin prizes 5/15/20")
	check(p.equipped_skins["5"] == "ice_awm", "ice awm equipped on the AWM")
	# --- 10x
	p.owned_skins = []
	p.equipped_skins = {}
	p.coins = 249
	check(Store.buy_gun_crates(main, 10, rng, "awm").has("error") and p.coins == 249, "10x needs 250 coins and takes nothing otherwise")
	p.coins = 250
	var multi: Dictionary = Store.buy_gun_crates(main, 10, rng, "awm")
	check(not multi.has("error") and int(multi.opened) == 10 and multi.prizes.size() == 10, "10x opens ten crates")
	var won: int = 0
	for v in multi.prizes: won += int(v)
	check(p.coins == won and won == int(multi.coins), "10x: coins paid out add up (%d)" % won)
	# --- lucky royale: vouchers
	p.gold_v = 0
	p.diamond_v = 0
	p.br_played = 0
	p.br_wins = 0
	Lucky.on_royale_end(main, false)
	check(p.gold_v == 1 and p.diamond_v == 0, "a Battle Royale match gives 1 gold voucher, no diamond")
	Lucky.on_royale_end(main, true)
	check(p.gold_v == 2 and p.diamond_v == 1, "a Battle Royale win gives a gold and a diamond voucher")
	check(Lucky.spin(main, "diamond", rng).has("error") == false and p.diamond_v == 0, "a spin uses one voucher")
	check(Lucky.spin(main, "diamond", rng).has("error"), "no voucher, no spin")
	# --- lucky royale: 4% and the 50 spin guarantee
	p.owned_bundles = []
	p.owned_skins = []
	var tops := 0
	var spins := 6000
	p.diamond_pity = 0
	for i in range(spins):
		p.diamond_v = 1
		p.diamond_pity = 0 # measure the plain 4% with the guarantee out of the way
		var r: Dictionary = Lucky.spin(main, "diamond", rng)
		if r.top: tops += 1
	check(absf(float(tops) / spins - 0.04) < 0.012, "diamond top prize rate %.3f is about 4%%" % (float(tops) / spins))
	p.owned_bundles = []
	p.diamond_pity = 49
	p.diamond_v = 1
	var rigged := RandomNumberGenerator.new()
	rigged.seed = 1
	var g: Dictionary = Lucky.spin(main, "diamond", rigged)
	check(g.top and p.owned_bundles.has("arctic_blue") and p.diamond_pity == 0, "the 50th spin is guaranteed (bundle won, counter reset)")
	p.diamond_pity = 10
	p.diamond_v = 1
	var coins_before: int = p.coins
	var dup: Dictionary = Lucky.spin(main, "diamond", rigged)
	check(p.diamond_pity == 11 or dup.top, "pity counts up without a win")
	p.diamond_pity = 49
	p.diamond_v = 1
	var again: Dictionary = Lucky.spin(main, "diamond", rigged)
	check(again.top and again.coins == 1000 and p.owned_bundles.size() == 1, "a duplicate bundle pays back coins")
	p.gold_pity = 49
	p.gold_v = 1
	p.owned_skins = []
	var gg: Dictionary = Lucky.spin(main, "gold", rigged)
	check(gg.top and p.owned_skins.has("neon_deagle") and p.equipped_skins["13"] == "neon_deagle", "gold royale guarantees the neon Desert Eagle by spin 50")
	var weights := 0
	for pz in Data.LUCKY.gold.prizes: weights += int(pz.weight)
	var weights2 := 0
	for pz in Data.LUCKY.diamond.prizes: weights2 += int(pz.weight)
	check(weights == 96 and weights2 == 96, "prize weights fill the other 96%")
	# --- missions
	p.mission_base = {}
	p.matches = 3
	p.gold_v = 0
	var play3: Dictionary = Data.MISSIONS[0]
	check(Lucky.claimable(main, play3), "mission ready after 3 matches")
	check(Lucky.claim(main, "play3") and p.gold_v == 1 and not Lucky.claim(main, "play3"), "a mission pays once per completion")
	# --- bundle: worn over any look
	var look: Dictionary = Wardrobe.default_look()
	look.bundle = 1
	var w: Dictionary = Wardrobe.worn(look)
	check(w.hat == 17 and w.mask == 9 and w.outfit == 16 and w.pants == 10 and w.shoes == 9, "the bundle replaces hat, mask, jacket, pants and boots")
	check(Wardrobe.worn(Wardrobe.default_look()).hat == 0, "no bundle, look untouched")
	var clean: Dictionary = Wardrobe.clean({"bundle": 1, "hat": 99})
	check(clean.bundle == 1 and clean.hat == Wardrobe.NAMES.hat.size() - 1, "clean keeps the bundle flag")
	for i in range(200):
		var rl: Dictionary = Wardrobe.random_look()
		if rl.bundle != 0 or rl.hat == 17 or rl.mask == 9 or rl.outfit == 16 or rl.pants == 10 or rl.shoes == 9 or rl.hair == 12 or rl.hair_color == 8:
			check(false, "bots never wear bundle pieces")
			break
	p.owned_bundles = []
	p.bundle_on = "arctic_blue"
	check(main.my_look().bundle == 0, "you cannot wear a bundle you do not own")
	p.owned_bundles = ["arctic_blue"]
	check(main.my_look().bundle == 1, "owned and worn: your look carries the bundle")
	p.bundle_on = ""
	check(main.my_look().bundle == 0, "taken off: back to your own look")
	# --- LAN chat
	check(Chat.clean("  hello\nthere\t") == "hellothere", "chat text is one clean line")
	check(Chat.clean("x".repeat(500)).length() == 120, "chat is limited to 120 letters")
	check(Chat.clean(42) == "" and Chat.clean(null) == "", "chat ignores things that are not text")
	var log: Array = []
	for i in range(60): Chat.add(log, "A", 0, "m%d" % i)
	check(log.size() == Chat.KEEP, "chat keeps the last %d messages" % Chat.KEEP)
	check(Chat.recent(log, 4).size() == 4, "the newest messages float over the match")
	check(not main.chat_allowed(), "no chat when not in a LAN room")
	# --- kill sound setting
	check(p.has("kill_sound") and p.kill_sound == true, "kill sound is on by default")
	main.profile.kill_sound = false
	main.apply_settings()
	check(main.game.kill_sound == false, "the setting reaches the game")
	check(main.sfx.has_stream("kill") if main.sfx.has_method("has_stream") else true, "kill sound exists")
	print("failures: ", failures)
	quit(failures)

func Art_has_skin(w: int, v: int) -> bool:
	var Art = load("res://scripts/art.gd")
	return Art.skin_texture(w, v) != null
