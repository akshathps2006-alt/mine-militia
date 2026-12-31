extends RefCounted
## Player profile, unique player ID, friends list and LAN invites.
## Friends are kept on the phone by their ID. Invites travel over the local network
## (same Wi-Fi or hotspot), and an invite text can be pasted into any chat app.

const Data := preload("res://scripts/data.gd")
const Art := preload("res://scripts/art.gd")
const Store := preload("res://scripts/store.gd")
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
static func note_seen(app: Node, pid: String, name: String, info := {}) -> void:
	for f: Dictionary in app.profile.friends:
		if f.id == pid:
			var changed: bool = f.name != name
			f.name = name
			for key in ["rxp", "hero", "look"]:
				if info.has(key) and f.get(key) != info[key]:
					f[key] = info[key]
					changed = true
			if changed:
				app._save_profile()

static func level(xp: int) -> int:
	return 1 + xp / 400

# ---------------------------------------------------------------- widgets

## A rank shield: chevrons for mid ranks, stars for officers, a crowned shield for generals.
class RankBadge extends Control:
	var rank := 0
	func _draw() -> void:
		var col: Color = Data.RANKS[clampi(rank, 0, Data.RANKS.size() - 1)].color
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		var shield := PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.7), c + Vector2(r * 0.8, -r * 0.7), c + Vector2(r * 0.8, r * 0.1), c + Vector2(0, r), c + Vector2(-r * 0.8, r * 0.1)])
		draw_colored_polygon(shield, col.darkened(0.55))
		var inner := PackedVector2Array()
		for p in shield:
			inner.append(c + (p - c) * 0.84)
		draw_colored_polygon(inner, col.darkened(0.2))
		draw_polyline(shield + PackedVector2Array([shield[0]]), col.lightened(0.35), 2.5)
		var n := (rank - 1) % 3 + 1
		if rank == 0:
			draw_circle(c, r * 0.14, Color.WHITE)
		elif rank <= 3: # chevrons
			for k in range(n):
				var y := c.y - r * 0.15 + k * r * 0.26
				draw_polyline(PackedVector2Array([Vector2(c.x - r * 0.4, y), Vector2(c.x, y - r * 0.22), Vector2(c.x + r * 0.4, y)]), Color.WHITE, 3.0)
		else:
			var stars := n
			for k in range(stars):
				var sx := c.x + (k - (stars - 1) * 0.5) * r * 0.5
				_star(Vector2(sx, c.y + r * 0.05), r * (0.26 if rank >= 7 else 0.22), Color("#fff2a8") if rank >= 7 else Color.WHITE)
			if rank >= 7: # crown
				draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.4, -r * 0.45), c + Vector2(-r * 0.4, -r * 0.8), c + Vector2(-r * 0.2, -r * 0.6), c + Vector2(0, -r * 0.9), c + Vector2(r * 0.2, -r * 0.6), c + Vector2(r * 0.4, -r * 0.8), c + Vector2(r * 0.4, -r * 0.45)]), Color("#ffd23f"))
	func _star(at: Vector2, rad: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for k in range(10):
			var a := -PI / 2.0 + k * PI / 5.0
			pts.append(at + Vector2(cos(a), sin(a)) * (rad if k % 2 == 0 else rad * 0.45))
		draw_colored_polygon(pts, col)

## Round friend avatar: hero colour with an initial and a ring in the rank colour.
class Avatar extends Control:
	var hero := 0
	var rank := 0
	var initial := "?"
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		draw_circle(c, r, Data.RANKS[clampi(rank, 0, Data.RANKS.size() - 1)].color)
		draw_circle(c, r - 3.0, Data.HEROES[clampi(hero, 0, Data.HEROES.size() - 1)].color.darkened(0.3))
		draw_string(ThemeDB.fallback_font, c + Vector2(-9, 9), initial, HORIZONTAL_ALIGNMENT_CENTER, 18, 26, Color.WHITE)

static func _data_of_self(app: Node) -> Dictionary:
	return {"name": app.profile.name, "pid": app.profile.pid, "rxp": int(app.profile.rxp), "hero": app.profile.hero, "look": app.my_look(), "me": true}

## The profile card, the same for your own profile and for someone you inspect.
static func profile_card(app: Node, parent: Control, d: Dictionary) -> void:
	var rxp := int(d.get("rxp", 0))
	var rank := Data.rank_of(rxp)
	var info: Dictionary = Data.RANKS[rank]
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", app._style(Color("#101a2b"), GOLD))
	parent.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)
	var head := app._row(col) as HBoxContainer
	var badge := RankBadge.new()
	badge.rank = rank
	badge.custom_minimum_size = Vector2(96, 100)
	head.add_child(badge)
	var names: VBoxContainer = app._column(head)
	app._label(names, str(d.name), 28, Color("#ffffff"), false)
	var uid: Label = app._label(names, "UID: %s" % d.pid, 17, Color("#8fd4ff"), false)
	var rl: Label = app._label(names, "%s   •   %s" % [info.name, info.group], 18, info.color, false)
	rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# rank progress
	var prog := Data.rank_progress(rxp)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 22)
	bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = info.color
	fill.set_corner_radius_all(6)
	var back_style := StyleBoxFlat.new()
	back_style.bg_color = Color("#1c2940")
	back_style.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back_style)
	bar.max_value = maxi(1, int(prog[1])) if int(prog[1]) > 0 else 1
	bar.value = prog[0] if int(prog[1]) > 0 else 1
	col.add_child(bar)
	var next := ""
	if int(prog[1]) > 0:
		next = "%d / %d XP to %s" % [prog[0], prog[1], Data.RANKS[rank + 1].name]
	else:
		next = "TOP RANK  •  %d XP" % rxp
	app._label(col, next, 14, Color("#c9d6ea"), false)
	if d.has("matches"):
		var stats := app._row(col) as HBoxContainer
		for t in [["MATCHES", d.matches], ["KILLS", d.kills], ["BEST WAVE", d.best_wave], ["FRIENDS", d.friends]]:
			var tile := PanelContainer.new()
			tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tile.add_theme_stylebox_override("panel", app._style(Color("#16243b"), Color("#2c456b")))
			stats.add_child(tile)
			var tc := VBoxContainer.new()
			tile.add_child(tc)
			app._label(tc, str(t[1]), 24, GOLD)
			app._label(tc, t[0], 12, Color("#9fb3c8"))
		# the skins you wear, shown like the weapon strip on a Free Fire profile
		var skin_row := app._row(col) as HBoxContainer
		var shown := 0
		for k: Dictionary in Data.SKINS:
			if k.weapon >= 0 and app.profile.owned_skins.has(k.id) and app.profile.equipped_skins.get(str(k.weapon), "") == k.id:
				var tr := TextureRect.new()
				tr.texture = Art.skin_big(k.weapon, int(k.get("v", 0)))
				tr.custom_minimum_size = Vector2(150, 64)
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				skin_row.add_child(tr)
				shown += 1
		if shown == 0:
			app._label(skin_row, "No weapon skins yet - get them in the STORE.", 13, Color("#9fb3c8"), false)

# ---------------------------------------------------------------- screens

static func profile_screen(app: Node, back: Callable) -> void:
	var root: VBoxContainer = app._new_screen("profile")
	app.back_action = back
	var top := app._row(root) as HBoxContainer
	app._label(top, "PROFILE", 32, GOLD, false)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var coin := Store.Coin.new()
	coin.custom_minimum_size = Vector2(30, 30)
	top.add_child(coin)
	app._label(top, "%d" % app.profile.coins, 24, GOLD, false)
	var body := app._row(root) as HBoxContainer
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left: VBoxContainer = app._column(body)
	var portrait = app.Portrait.new()
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait.custom_minimum_size = Vector2(0, 220)
	portrait.accent = Data.HEROES[app.profile.hero].color
	portrait.hero = app.profile.hero
	portrait.look = app.my_look()
	portrait.animate = true
	portrait.k = 2.4
	left.add_child(portrait)
	var right: VBoxContainer = app._column(body)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.6
	app._name_field(right, func(): pass)
	var d := _data_of_self(app)
	d["matches"] = app.profile.matches
	d["kills"] = app.profile.kills
	d["best_wave"] = app.profile.best_wave
	d["friends"] = app.profile.friends.size()
	profile_card(app, right, d)
	var status: Label = app._label(right, "Share your ID so friends can add you.", 14, Color("#9fb3c8"), false)
	var row := app._row(right) as HBoxContainer
	app._button(row, "COPY ID", func():
		DisplayServer.clipboard_set(app.profile.pid)
		status.text = "ID copied!"
	, 48, GOLD)
	app._button(row, "COPY INVITE TEXT", func():
		DisplayServer.clipboard_set("Add me in MINE MILITIA! My player ID: %s (name: %s)" % [app.profile.pid, app.profile.name])
		status.text = "Invite text copied - paste it in any chat."
	, 48)
	var nav := app._row(right) as HBoxContainer
	app._button(nav, "FRIENDS", friends_screen.bind(app, profile_screen.bind(app, back)), 52, Color("#4cae6a"))
	app._button(nav, "STORE", Store.screen.bind(app, profile_screen.bind(app, back)), 52, GOLD)
	app._button(nav, "BACK", back, 52)

## Looking at somebody else's profile (from a room or the friends list).
static func inspect_screen(app: Node, d: Dictionary, back: Callable) -> void:
	var root: VBoxContainer = app._new_screen("inspect")
	app.back_action = back
	app._label(root, "PLAYER PROFILE", 32, GOLD)
	var body := app._row(root) as HBoxContainer
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left: VBoxContainer = app._column(body)
	var portrait = app.Portrait.new()
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait.custom_minimum_size = Vector2(0, 220)
	portrait.hero = clampi(int(d.get("hero", 0)), 0, Data.HEROES.size() - 1)
	portrait.accent = Data.HEROES[portrait.hero].color
	portrait.look = d.get("look", app.profile.look)
	portrait.animate = true
	portrait.k = 2.4
	left.add_child(portrait)
	var right: VBoxContainer = app._column(body)
	right.size_flags_stretch_ratio = 1.6
	profile_card(app, right, d)
	var note: Label = app._label(right, "", 14, Color("#9fd0ff"), false)
	var pid := str(d.get("pid", ""))
	if pid != "" and pid != app.profile.pid and not is_friend(app, pid):
		app._button(right, "+ ADD FRIEND", func():
			note.text = add_friend(app, pid, str(d.name))
			note_seen(app, pid, str(d.name), d)
		, 52, Color("#4cae6a"))
	app._button(right, "BACK", back, 52)

## The friends list as rows: avatar, name, rank and status, with VIEW and INVITE.
static func fill_friends(app: Node, box: VBoxContainer, note: Label, rebuild: Callable, compact := false) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	if app.profile.friends.is_empty():
		var empty: Label = app._label(box, "No friends yet. Add one by ID, or tap + FRIEND next to a player in a room.", 15, Color("#c9d6ea"), false)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var in_room := {}
	for id in app.lobby:
		in_room[str(app.lobby[id].get("pid", ""))] = id
	for f: Dictionary in app.profile.friends:
		var there := in_room.has(f.id)
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", app._style(Color("#101826"), Color("#74e3a3") if there else Color("#2c3a52")))
		box.add_child(panel)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 10)
		panel.add_child(r)
		var av := Avatar.new()
		av.custom_minimum_size = Vector2(52, 52)
		av.rank = Data.rank_of(int(f.get("rxp", 0)))
		av.hero = int(f.get("hero", 0))
		av.initial = str(f.name).left(1).to_upper()
		r.add_child(av)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(info)
		app._label(info, str(f.name), 18, Color("#ffffff"), false)
		var rank: Dictionary = Data.RANKS[Data.rank_of(int(f.get("rxp", 0)))]
		app._label(info, rank.name, 13, rank.color, false)
		app._label(info, "IN YOUR ROOM" if there else f.id, 12, Color("#74e3a3") if there else Color("#8a9bb5"), false)
		var view: Button = app._button(r, "VIEW", func(): inspect_screen(app, {"name": f.name, "pid": f.id, "rxp": f.get("rxp", 0), "hero": f.get("hero", 0), "look": f.get("look", app.profile.look)}, rebuild), 44)
		view.size_flags_horizontal = Control.SIZE_SHRINK_END
		view.custom_minimum_size.x = 74
		if not there and not (app.online and not app.hosting):
			var inv: Button = app._button(r, "INVITE", func():
				invite_friend(app, f.id, f.name, note)
			, 44, GOLD)
			inv.size_flags_horizontal = Control.SIZE_SHRINK_END
			inv.custom_minimum_size.x = 100
		if not compact:
			var rm: Button = app._button(r, "X", func():
				remove_friend(app, f.id)
				rebuild.call()
			, 44, Color("#a8484a"))
			rm.size_flags_horizontal = Control.SIZE_SHRINK_END
			rm.custom_minimum_size.x = 50

## Free Fire style: tap INVITE and the friend gets a JOIN pop-up. With no room open yet, one is opened for you first.
static func invite_friend(app: Node, pid: String, fname: String, note: Label) -> void:
	if not app.online:
		app.host_game()
		if not app.hosting:
			return
		note = null
	send_invite(app, pid)
	for delay in [1.5, 4.0, 8.0]: # UDP can be missed, so repeat a few times
		app.get_tree().create_timer(delay).timeout.connect(func():
			if app.online and app.hosting:
				send_invite(app, pid)
		)
	if note != null and is_instance_valid(note):
		note.text = "Invite sent to %s (same Wi-Fi or hotspot)." % fname

static func friends_screen(app: Node, back: Callable) -> void:
	var root: VBoxContainer = app._new_screen("friends")
	app.back_action = back
	app._label(root, "FRIENDS  •  %d" % app.profile.friends.size(), 32, GOLD)
	app._label(root, "Your ID: %s" % app.profile.pid, 18, Color("#8fd4ff"))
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
	fill_friends(app, list, note, here)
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
