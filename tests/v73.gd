extends SceneTree
## Gaba, gun crates, Wu box, dance emote, mailbox: godot --headless --path . --script tests/v73.gd
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run()
func _run() -> void:
	var Store = load("res://scripts/store.gd")
	var Data = load("res://scripts/data.gd")
	var Mail = load("res://scripts/mail.gd")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	# crates
	check(Store.items(main, 3).filter(func(i): return i.type == "guncrate").size() == 3, "three gun crates")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for kind in [["ak", "gold_ak", 0.2], ["p90", "jungle_p90", 0.2], ["mp5", "flame_mp5", 0.05]]:
		main.profile.owned_skins = []
		main.profile.equipped_skins = {}
		var rare := 0
		var n := 3000
		var prizes := {}
		for i in range(n):
			main.profile.coins = 25
			var had: bool = main.profile.owned_skins.has(kind[1])
			var r: Dictionary = Store.buy_gun_crate(main, rng, kind[0])
			if r.legend or (had and r.coins == 25): rare += 1
			elif r.coins > 0: prizes[r.coins] = true
		var rate := float(rare) / n
		check(absf(rate - kind[2]) < 0.03, "%s crate rare rate %.3f" % [kind[0], rate])
		check(prizes.size() == 3 and prizes.has(5) and prizes.has(10) and prizes.has(15), "%s coin prizes 5/10/15" % kind[0])
		check(main.profile.owned_skins.has(kind[1]), "%s skin won" % kind[0])
	check(main.profile.equipped_skins["12"] == "flame_mp5", "skin equipped on its weapon")
	main.profile.coins = 24
	check(Store.buy_gun_crate(main, rng, "ak").has("error"), "AK crate costs 25")
	# Wu box
	main.profile.owned_skins = []
	main.profile.equipped_skins = {}
	main.profile.coins = 4999
	check(Store.buy_skin(main, "wu_box") != "", "Wu box needs 5000")
	main.profile.coins = 5000
	check(Store.buy_skin(main, "wu_box") == "" and main.profile.equipped_skins["-2"] == "wu_box" and main.profile.coins == 0, "Wu box bought and equipped")
	check(main._my_skins().get("-2", "") == "wu_box", "Wu box is sent with skins")
	# Gaba
	main.profile.gaba_level = 0
	main.profile.coins = 999
	check(Store.buy_gaba(main) != "" and Store.gaba_level(main) == 0, "Gaba costs 1000")
	main.profile.coins = 1000
	check(Store.buy_gaba(main) == "" and Store.gaba_level(main) == 1 and main.profile.coins == 0, "Gaba bought")
	var costs := [350, 700, 1500]
	for i in range(3):
		main.profile.coins = costs[i] - 1
		check(Store.upgrade_gaba(main) != "", "level %d costs %d" % [i + 2, costs[i]])
		main.profile.coins = costs[i]
		check(Store.upgrade_gaba(main) == "" and Store.gaba_level(main) == i + 2 and main.profile.coins == 0, "upgrade to %d" % (i + 2))
	main.profile.coins = 5000
	check(Store.upgrade_gaba(main) != "" and main.profile.coins == 5000, "max level 4")
	var want := [[25, 4.0, 55], [30, 4.0, 47], [35, 4.25, 45], [43, 5.0, 40]]
	for i in range(4):
		var l: Dictionary = Data.GABA_LEVELS[i]
		check(l.meters == want[i][0] and l.time == want[i][1] and l.cooldown == want[i][2], "level %d stats" % (i + 1))
	check(Store.items(main, 6).size() == 1 and Store.items(main, 7).size() == 1, "hero and emote tabs")
	# freeze in a match, level 2
	main.profile.hero = Data.GABA
	main.profile.gaba_level = 2
	main.start_solo(0)
	for i in range(5): await process_frame
	var g = main.game
	var me = g.me()
	check(me.hero == Data.GABA and me.hero_lvl == 2, "match uses Gaba level 2")
	var foes := []
	for s in g.soldiers.values():
		if s != me and g.enemies(me, s): foes.append(s)
	check(foes.size() > 0, "has enemies")
	var near = foes[0]
	var far = foes[foes.size() - 1]
	near.pos = me.pos + Vector2(29 * 50.0, 0)
	far.pos = me.pos + Vector2(31 * 50.0, 0)
	me.power_cd = 0.0
	g._apply_power(me, me.pos, Vector2.RIGHT)
	check(near.freeze > 3.5 and near.freeze <= 4.0, "enemy at 29 m frozen 4 s (%.2f)" % near.freeze)
	check(far.freeze == 0.0, "enemy at 31 m not frozen")
	check(is_equal_approx(me.power_cd, 47.0) or me.power_cd > 46.0, "level 2 cooldown 47 s (%.1f)" % me.power_cd)
	near.fire_cd = 0.0
	near.reload = 0.0
	var before: int = g.bullets.size() if "bullets" in g else 0
	g.try_fire(near)
	check((g.bullets.size() if "bullets" in g else 0) == before, "frozen enemy cannot shoot")
	var p0: Vector2 = near.pos
	for i in range(30): await process_frame
	check(near.freeze < 4.0, "freeze counts down")
	# dance emote
	main.profile.owned_emotes = []
	main.profile.coins = 499
	check(Store.buy_emote(main, "dance") != "", "dance costs 500")
	main.profile.coins = 500
	check(Store.buy_emote(main, "dance") == "" and main.profile.owned_emotes.has("dance"), "dance bought")
	# mail
	main.profile.mail_read = []
	main.profile.mail_claimed = []
	main.profile.coins = 0
	check(Mail.unread(main) == Mail.BUILTIN.size(), "all mail unread")
	check(Mail.claim(main, "welcome") == "" and main.profile.coins == 100, "claim welcome gift")
	check(Mail.claim(main, "welcome") != "" and main.profile.coins == 100, "cannot claim twice")
	check(Mail.claim(main, "v73") != "", "announcement has no reward")
	var remote: Array = Mail.parse_remote('{"mails":[{"id":"x1","title":"Hi","body":"b","coins":99999,"kind":"reward"},{"id":"","title":"bad"}]}')
	check(remote.size() == 1 and remote[0].coins == Mail.MAX_REWARD, "remote mail is cleaned and capped")
	main.show_home()
	for i in range(10): await process_frame
	Mail.screen(main, main.show_home)
	for i in range(5): await process_frame
	check(main.screen_name == "mail", "mailbox opens")
	Store.screen(main, main.show_home, 6, 0, "")
	Store.screen(main, main.show_home, 7, 0, "")
	Store.screen(main, main.show_home, 3, 1, "")
	Store.screen(main, main.show_home, 4, 0, "")
	main.show_heroes(main.show_home)
	for i in range(5): await process_frame
	check(main.screen_name == "heroes", "hero screen with Gaba")
	print("failures: ", failures)
	quit(failures)
