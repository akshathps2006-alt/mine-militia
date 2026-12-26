extends RefCounted
## Player profile, unique player ID, friends list and LAN invites.
## Friends are kept on the phone by their ID. Invites travel over the local network
## (same Wi-Fi or hotspot), and an invite text can be pasted into any chat app.

const Data := preload("res://scripts/data.gd")
const GOLD := Color("#c79a3c")
const INVITE_PORT := 24571
const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

static func new_pid() -> String:
	var out := "MM-"
	for i in range(8):
		out += ALPHABET[randi() % ALPHABET.length()]
	return out

## Returns the ID in clean upper-case form, or "" when it is not a valid player ID.
static func clean_pid(raw: Variant) -> String:
	var text := str(raw).strip_edges().to_upper()
	if text.length() != 11 or not text.begins_with("MM-"):
		return ""
	for i in range(3, 11):
		if not ALPHABET.contains(text[i]):
			return ""
	return text

static func is_friend(app: Node, pid: String) -> bool:
	for f: Dictionary in app.profile.friends:
		if f.id == pid:
			return true
	return false

static func add_friend(app: Node, pid: String, name := "") -> String:
	pid = clean_pid(pid)
	if pid == "":
		return "That is not a valid player ID. IDs look like MM-AB32CD94."
	if pid == app.profile.pid:
		return "That is your own ID."
	if is_friend(app, pid):
		return "Already your friend."
	if app.profile.friends.size() >= 100:
		return "Friends list is full (100)."
	app.profile.friends.append({"id": pid, "name": name if name != "" else "Friend " + pid.right(4)})
	app._save_profile()
	return "Friend added!"

static func remove_friend(app: Node, pid: String) -> void:
	app.profile.friends = app.profile.friends.filter(func(f: Dictionary) -> bool: return f.id != pid)
	app._save_profile()

## When a friend shows up in a room, keep their real name.
static func note_seen(app: Node, pid: String, name: String) -> void:
	for f: Dictionary in app.profile.friends:
		if f.id == pid and f.name != name:
			f.name = name
			app._save_profile()

static func level(xp: int) -> int:
	return 1 + xp / 400

# ---------------------------------------------------------------- screens

static func profile_screen(app: Node, back: Callable) -> void:
	var root: VBoxContainer = app._new_screen("profile")
	app.back_action = back
	app._label(root, "MY PROFILE", 34, Color("#ffd23f"))
	var body := app._row(root) as HBoxContainer
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left: VBoxContainer = app._column(body)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var portrait = app.Portrait.new()
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait.custom_minimum_size = Vector2(0, 220)
	portrait.accent = Data.HEROES[app.profile.hero].color
	portrait.hero = app.profile.hero
	portrait.look = app.profile.look
	portrait.animate = true
	portrait.k = 2.4
	left.add_child(portrait)
	var right: VBoxContainer = app._column(body)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	app._label(right, "PLAYER NAME", 13, Color("#ffd23f"))
	app._name_field(right, func(): pass)
	app._label(right, "PLAYER ID", 13, Color("#ffd23f"))
	app._label(right, app.profile.pid, 34, Color("#8fd4ff"))
	var status: Label = app._label(right, "Share your ID so friends can add you.", 14, Color("#9fb3c8"))
	var row := app._row(right) as HBoxContainer
	app._button(row, "COPY ID", func():
		DisplayServer.clipboard_set(app.profile.pid)
		status.text = "ID copied!"
	, 52, GOLD)
	app._button(row, "COPY INVITE TEXT", func():
		DisplayServer.clipboard_set("Add me in MINE MILITIA! My player ID: %s (name: %s)" % [app.profile.pid, app.profile.name])
		status.text = "Invite text copied - paste it in any chat."
	, 52)
	var lvl := level(int(app.profile.xp))
	app._label(right, "LEVEL %d   •   XP %d" % [lvl, app.profile.xp], 20, Color("#e8eefb"))
	app._label(right, "Matches %d   •   Kills %d   •   Best survival wave %d   •   Friends %d" % [app.profile.matches, app.profile.kills, app.profile.best_wave, app.profile.friends.size()], 15, Color("#c9d6ea"))
	var nav := app._row(right) as HBoxContainer
	app._button(nav, "FRIENDS", friends_screen.bind(app, profile_screen.bind(app, back)), 56, Color("#4cae6a"))
	app._button(nav, "BACK", back, 56)

static func friends_screen(app: Node, back: Callable) -> void:
	var root: VBoxContainer = app._new_screen("friends")
	app.back_action = back
	app._label(root, "FRIENDS  •  %d" % app.profile.friends.size(), 32, Color("#ffd23f"))
	var mine: Label = app._label(root, "Your ID: %s" % app.profile.pid, 18, Color("#8fd4ff"))
	var note: Label = app._label(root, "", 14, Color("#9fd0ff"))
	var add := app._row(root) as HBoxContainer
	var field := LineEdit.new()
	field.placeholder_text = "Friend's ID, e.g. MM-AB32CD94"
	field.custom_minimum_size = Vector2(0, 52)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.max_length = 11
	add.add_child(field)
	var here := friends_screen.bind(app, back)
	app._button(add, "ADD FRIEND", func():
		note.text = add_friend(app, field.text)
		if note.text == "Friend added!":
			here.call()
	, 52, Color("#4cae6a"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	if app.profile.friends.is_empty():
		app._label(list, "No friends yet. Add a friend by ID above, or tap + FRIEND next to a player in a room.", 16, Color("#c9d6ea"))
	var in_room := {}
	for id in app.lobby:
		in_room[str(app.lobby[id].get("pid", ""))] = id
	for f: Dictionary in app.profile.friends:
		var r := app._row(list) as HBoxContainer
		var there := in_room.has(f.id)
		var txt: Label = app._label(r, "%s   %s%s" % [f.name, f.id, "   • IN YOUR ROOM" if there else ""], 17, Color("#74e3a3") if there else Color("#e8eefb"), false)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if app.online and app.hosting and not there:
			var b: Button = app._button(r, "INVITE", func(): pass, 46, GOLD)
			b.size_flags_horizontal = Control.SIZE_SHRINK_END
			b.pressed.connect(func():
				send_invite(app, f.id)
				note.text = "Invite sent to %s (works on the same Wi-Fi or hotspot)." % f.name
			)
		var rm: Button = app._button(r, "REMOVE", func():
			remove_friend(app, f.id)
			here.call()
		, 46, Color("#a8484a"))
		rm.size_flags_horizontal = Control.SIZE_SHRINK_END
	if app.online and app.hosting:
		app._button(root, "COPY ROOM INVITE TEXT (send in any chat)", func():
			DisplayServer.clipboard_set(invite_text(app))
			note.text = "Copied! Friends on your Wi-Fi/hotspot type the IP in LAN MULTIPLAYER > JOIN."
		, 52, GOLD)
	app._button(root, "BACK", back, 56)
	app._scroll_friendly(list)

# ---------------------------------------------------------------- invites

static func invite_text(app: Node) -> String:
	return "Join my MINE MILITIA room! Open LAN MULTIPLAYER > JOIN and type this IP: %s  (same Wi-Fi or hotspot). My ID: %s" % [app.local_addresses(), app.profile.pid]

## Broadcasts an invite on the local network. Only the phone with the matching ID reacts.
static func send_invite(app: Node, to_pid: String) -> void:
	var ips: Array = Array(IP.get_local_addresses()).filter(func(a: String) -> bool: return a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."))
	if ips.is_empty():
		return
	var packet := JSON.stringify({"g": "MINE-MILITIA", "t": "invite", "to": to_pid, "from": app.profile.name, "fid": app.profile.pid, "ip": ips[0], "v": app.VERSION}).to_utf8_buffer()
	var udp := PacketPeerUDP.new()
	udp.set_broadcast_enabled(true)
	for dest in ["255.255.255.255", _subnet_broadcast(ips[0])]:
		udp.set_dest_address(dest, INVITE_PORT)
		udp.put_packet(packet)
	udp.close()

static func _subnet_broadcast(ip: String) -> String:
	var p := ip.split(".")
	return "%s.%s.%s.255" % [p[0], p[1], p[2]]

## Reads one waiting invite packet, if any. Returns {} when there is none for this player.
static func read_invite(app: Node, udp: PacketPeerUDP) -> Dictionary:
	while udp.get_available_packet_count() > 0:
		var raw := udp.get_packet().get_string_from_utf8()
		var j: Variant = JSON.parse_string(raw)
		if not (j is Dictionary) or j.get("g", "") != "MINE-MILITIA" or j.get("t", "") != "invite":
			continue
		if clean_pid(j.get("to", "")) != app.profile.pid or str(j.get("fid", "")) == app.profile.pid:
			continue
		var ip := str(j.get("ip", ""))
		var parts := ip.split(".")
		if parts.size() != 4 or not ip.is_valid_ip_address():
			continue
		return {"from": str(j.get("from", "A friend")).left(16), "ip": ip}
	return {}

static func show_invite(app: Node, inv: Dictionary) -> void:
	if app.ui.has_node("InvitePopup"):
		return
	var panel := PanelContainer.new()
	panel.name = "InvitePopup"
	panel.add_theme_stylebox_override("panel", app._style(Color("#101d31"), Color("#ffd23f")))
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.position.y = 20
	var col := VBoxContainer.new()
	panel.add_child(col)
	app._label(col, "%s invited you to a room!" % inv.from, 22, Color("#ffd23f"))
	var row := app._row(col) as HBoxContainer
	app._button(row, "JOIN", func():
		panel.queue_free()
		if not app.game.running and not app.online:
			app.last_address = inv.ip
			app.join_game(inv.ip)
	, 50, Color("#4cae6a"))
	app._button(row, "IGNORE", func(): panel.queue_free(), 50, Color("#a8484a"))
	app.ui.add_child(panel)
	app.get_tree().create_timer(20.0).timeout.connect(func():
		if is_instance_valid(panel):
			panel.queue_free()
	)
