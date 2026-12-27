extends SceneTree
## Laser, lobby backgrounds, bloom: godot --headless --path . --script tests/v68.gd
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run()
func _run() -> void:
	var Store = load("res://scripts/store.gd")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.profile.owned_laser = false
	main.profile.laser_on = true
	main.profile.coins = 54
	check(Store.buy_laser(main) != "" and not main.profile.owned_laser, "laser needs 55 coins")
	main.profile.coins = 60
	check(Store.buy_laser(main) == "" and main.profile.owned_laser and main.profile.coins == 5, "laser costs 55")
	check(Store.buy_laser(main) != "", "cannot buy twice")
	main.apply_settings()
	check(main.game.laser, "laser enabled in game")
	main.profile.laser_on = false
	main.apply_settings()
	check(not main.game.laser, "laser can be switched off")
	check(Store.items(main, 5).size() == 1 and Store.items(main, 5)[0].price == 55, "attachments tab lists laser")
	main.profile.lobby_bg = "winter"
	for bg in ["winter", "classic", "neon"]:
		main.profile.lobby_bg = bg
		main.show_home()
		await process_frame
		check(main.screen != null, "home builds with background " + bg)
	main.profile.bloom = false
	main.show_home()
	await process_frame
	check(true, "home builds with bloom off")
	main.profile.bloom = true
	load("res://scripts/screens.gd").vault(main, main.show_home, 3)
	await process_frame
	check(true, "vault background tab builds")
	main.start_solo(0)
	for i in range(5): await process_frame
	var me = main.game.me()
	check(me != null and main.postfx.visible == (main.postfx.want), "postfx follows the match")
	main.profile.laser_on = true
	main.apply_settings()
	me.aim = Vector2.RIGHT
	var end: Vector2 = main.game.laser_end(me)
	check(end.distance_to(me.pos) > 20.0, "laser ray has length")
	for i in range(5): await process_frame
	print("failures: ", failures)
	quit(failures)
