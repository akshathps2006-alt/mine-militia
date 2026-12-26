extends SceneTree
## Profile ID, friends and invites: godot --headless --path . --script tests/social.gd
var failures := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: failures += 1
func _initialize() -> void:
	_run()
func _run() -> void:
	var Social = load("res://scripts/social.gd")
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	check(Social.clean_pid(main.profile.pid) == main.profile.pid, "player has a valid unique ID: " + main.profile.pid)
	check(Social.new_pid() != Social.new_pid(), "IDs differ")
	check(Social.clean_pid("mm-ab32cd94") == "MM-AB32CD94" and Social.clean_pid("MM-AB12CD3O") == "" and Social.clean_pid("xx") == "", "ID validation")
	main.profile.friends = []
	check(Social.add_friend(main, "MM-AB32CD94") == "Friend added!", "add friend")
	check(Social.add_friend(main, "MM-AB32CD94") == "Already your friend.", "no duplicates")
	check(Social.add_friend(main, main.profile.pid).begins_with("That is your own"), "cannot add yourself")
	check(Social.add_friend(main, "nope").begins_with("That is not"), "bad ID refused")
	Social.note_seen(main, "MM-AB32CD94", "Rahul")
	check(main.profile.friends[0].name == "Rahul", "name updates when seen")
	for screen in ["profile", "friends"]:
		if screen == "profile": Social.profile_screen(main, main.show_home)
		else: Social.friends_screen(main, main.show_home)
		await process_frame
		check(main.screen_name == screen, screen + " screen opens")
	main.show_home()
	await process_frame
	# invite over the network stack (loopback)
	var rx := PacketPeerUDP.new()
	check(rx.bind(24999) == OK, "listener binds")
	var tx := PacketPeerUDP.new()
	tx.set_dest_address("127.0.0.1", 24999)
	tx.put_packet(JSON.stringify({"g": "MINE-MILITIA", "t": "invite", "to": main.profile.pid, "from": "Rahul", "fid": "MM-AB32CD94", "ip": "192.168.1.7"}).to_utf8_buffer())
	await create_timer(0.3).timeout
	var inv: Dictionary = Social.read_invite(main, rx)
	check(inv.get("ip", "") == "192.168.1.7" and inv.get("from", "") == "Rahul", "invite addressed to me is read")
	tx.put_packet(JSON.stringify({"g": "MINE-MILITIA", "t": "invite", "to": "MM-ZZZZZZZZ", "from": "X", "fid": "MM-AB32CD94", "ip": "192.168.1.7"}).to_utf8_buffer())
	tx.put_packet(JSON.stringify({"g": "MINE-MILITIA", "t": "invite", "to": main.profile.pid, "from": "X", "fid": "MM-AB32CD94", "ip": "not an ip"}).to_utf8_buffer())
	await create_timer(0.3).timeout
	check(Social.read_invite(main, rx).is_empty(), "invites for others or with a bad IP are ignored")
	Social.show_invite(main, inv)
	check(main.ui.has_node("InvitePopup"), "invite popup shows")
	# lobby roster shows + FRIEND
	main.host_game(8955)
	await process_frame
	check(main.lobby[1].pid == main.profile.pid, "lobby carries my ID")
	print("failures: ", failures)
	quit(failures)
