extends SceneTree
## Daily login gifts, green hat bundle, Crimson Frost, blue flame jetpack, friend invites:
## godot --headless --path . --script tests/v85.gd
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run()
func _run() -> void:
	var Data = load("res://scripts/data.gd")
	var Daily = load("res://scripts/daily.gd")
	var Store = load("res://scripts/store.gd")
	var Wardrobe = load("res://scripts/wardrobe.gd")
	var Art = load("res://scripts/art.gd")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var p: Dictionary = main.profile
	p.coins = 0; p.gold_v = 0; p.diamond_v = 0; p.owned_bundles = []; p.owned_skins = []; p.daily_day = 0; p.daily_last = ""; p.owned_jetfx = false; p.jetfx_on = false; p.bundle_on = ""
	check(Data.DAILY.size() == 5, "five daily gifts")
	check(Daily.can_claim(main), "gift ready on a fresh day")
	Daily.claim(main)
	check(p.coins == 5, "day 1: 5 coins")
	check(not Daily.can_claim(main) and Daily.claim(main).has("error"), "only one gift per day")
	p.daily_last = ""
	Daily.claim(main)
	check(p.owned_bundles.has("green_hat"), "day 2: green hat bundle")
	p.daily_last = ""
	Daily.claim(main)
	check(p.coins == 30 and p.diamond_v == 5, "day 3: 25 coins + 5 diamond vouchers")
	p.daily_last = ""
	Daily.claim(main)
	check(p.coins == 80 and p.gold_v == 10 and p.diamond_v == 15, "day 4: 50 coins + 10 gold + 10 diamond vouchers")
	p.daily_last = ""
	Daily.claim(main)
	var cf: Dictionary = Store.skin_by_id("crimson_frost")
	check(p.owned_skins.has("crimson_frost") and p.equipped_skins["1"] == "crimson_frost", "day 5: Crimson Frost owned and equipped")
	check(cf.weapon == Data.ASSAULT and is_equal_approx(cf.damage, 1.1) and is_equal_approx(cf.rate, 1.0), "Crimson Frost: Assault, +10% damage only")
	p.daily_last = ""
	Daily.claim(main)
	check(p.coins == 85, "day 6 starts the cycle again (5 coins)")
	# bundle: worn pieces
	var l: Dictionary = Wardrobe.default_look()
	l.bundle = 2
	var w: Dictionary = Wardrobe.worn(l)
	check(w.hat == 18 and w.outfit == 17 and w.shoes == 10 and w.pants == l.pants, "green bundle swaps hat, jacket and boots only")
	check(Wardrobe.clean(l).bundle == 2, "bundle 2 survives clean()")
	check(Wardrobe.plain_count("hat") == 17 and Wardrobe.plain_count("outfit") == 16 and Wardrobe.plain_count("shoes") == 9, "bundle pieces are never listed")
	for i in range(30):
		var r: Dictionary = Wardrobe.random_look()
		check(r.hat < 17 and r.outfit < 16 and r.shoes < 9 and r.jetfx == 0 and r.bundle == 0, "random look is plain") if i == 0 else null
	check(Art.skin_svg(Data.ASSAULT, 4) != Art.gun_svg(Data.ASSAULT), "Crimson Frost art differs from the plain Assault")
	# blue jetpack
	p.coins = 100
	check(Store.buy_jetfx(main) != "" and not p.owned_jetfx, "jetpack needs 200 coins")
	p.coins = 200
	check(Store.buy_jetfx(main) == "" and p.owned_jetfx and p.jetfx_on and p.coins == 0, "blue flame jetpack costs 200 coins")
	check(main.my_look().jetfx == 1, "worn jetpack flame travels in the look")
	p.jetfx_on = false
	check(main.my_look().jetfx == 0, "jetpack flame can be switched off")
	p.bundle_on = "green_hat"
	check(main.my_look().bundle == 2, "my_look wears the green bundle")
	quit(1 if failures > 0 else 0)
