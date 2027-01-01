extends Control
## Photon hello room: a Connect button, a log and the list of players in the room.
## Open photon/HelloRoom.tscn in the Godot 4.6 editor and press F6 (Run Current Scene). Run it twice
## (two Godot instances, or the editor plus an exported copy) to see two players in one room.
const Cfg := preload("res://photon/config.gd")
var fusion: Object
var log_box: RichTextLabel
var players_label: Label
var name_edit: LineEdit
var room_edit: LineEdit
var connect_btn: Button
var leave_btn: Button
var ping_btn: Button
var status_label: Label

func _ready() -> void:
	_build_ui()
	if not Engine.has_singleton("Fusion"):
		_log("Fusion SDK not found. Copy the addons/fusion folder into this project and restart the editor.", true)
		connect_btn.disabled = true
		return
	fusion = Engine.get_singleton("Fusion")
	fusion.set_app_id(Cfg.APP_ID)
	fusion.connected_to_photon.connect(_on_connected)
	fusion.connection_failed.connect(func(e): _log("CONNECTION FAILED: %s" % str(e), true); _reset_buttons())
	fusion.disconnected_from_photon.connect(func(): _log("Disconnected from Photon"); _reset_buttons())
	fusion.room_joined.connect(_on_room_joined)
	fusion.room_left.connect(func(): _log("Left the room"); _refresh_players())
	fusion.player_joined.connect(func(id, uid): _log("Player %d joined" % id); _refresh_players())
	fusion.player_left.connect(func(id, inactive): _log("Player %d left" % id); _refresh_players())
	fusion.master_client_changed.connect(func(n, o): _log("New master client: %d" % n); _refresh_players())
	_log("Ready. App ID %s... Region '%s'. Press CONNECT." % [Cfg.APP_ID.substr(0, 8), Cfg.REGION])

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#10192b")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 16; box.offset_right = -16; box.offset_top = 16; box.offset_bottom = -16
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	var title := Label.new()
	title.text = "MINE MILITIA  -  PHOTON HELLO ROOM"
	title.add_theme_font_size_override("font_size", 26)
	box.add_child(title)
	name_edit = LineEdit.new()
	name_edit.text = "Player%d" % (randi() % 900 + 100)
	name_edit.placeholder_text = "Your name"
	box.add_child(name_edit)
	room_edit = LineEdit.new()
	room_edit.text = "mm-hello"
	room_edit.placeholder_text = "Room name"
	box.add_child(room_edit)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	connect_btn = Button.new()
	connect_btn.text = "CONNECT"
	connect_btn.custom_minimum_size = Vector2(0, 56)
	connect_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	connect_btn.pressed.connect(_on_connect_pressed)
	row.add_child(connect_btn)
	leave_btn = Button.new()
	leave_btn.text = "LEAVE"
	leave_btn.custom_minimum_size = Vector2(0, 56)
	leave_btn.disabled = true
	leave_btn.pressed.connect(func(): fusion.leave_room(); fusion.disconnect_from_photon())
	row.add_child(leave_btn)
	ping_btn = Button.new()
	ping_btn.text = "PING"
	ping_btn.custom_minimum_size = Vector2(0, 56)
	ping_btn.disabled = true
	ping_btn.pressed.connect(_on_ping)
	row.add_child(ping_btn)
	status_label = Label.new()
	box.add_child(status_label)
	players_label = Label.new()
	players_label.text = "Players: -"
	players_label.add_theme_font_size_override("font_size", 20)
	box.add_child(players_label)
	log_box = RichTextLabel.new()
	log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_box.scroll_following = true
	log_box.bbcode_enabled = true
	box.add_child(log_box)

func _process(_d: float) -> void:
	if fusion == null:
		return
	var names := ["DISCONNECTED", "CONNECTING", "CONNECTED", "JOINING ROOM", "IN ROOM", "ERROR", "DISCONNECTING"]
	var st: int = fusion.get_connection_status()
	status_label.text = "Status: %s%s" % [names[clampi(st, 0, 6)], "   RTT %s ms" % str(snappedf(float(fusion.get_rtt()) * 1000.0, 0.1)) if st == 4 else ""]

func _log(text: String, error := false) -> void:
	log_box.append_text(("[color=#ff7a7a]%s[/color]" if error else "%s") % text + "\n")
	print("[hello] ", text)

func _reset_buttons() -> void:
	connect_btn.disabled = false
	leave_btn.disabled = true
	ping_btn.disabled = true

func _on_connect_pressed() -> void:
	connect_btn.disabled = true
	leave_btn.disabled = false
	_log("Connecting as %s ..." % name_edit.text)
	fusion.connect_to_photon(name_edit.text, Cfg.REGION, Cfg.APP_VERSION, null)

func _on_connected() -> void:
	_log("Connected to Photon. Joining room '%s' ..." % room_edit.text)
	fusion.join_or_create_room(room_edit.text, null)

func _on_room_joined() -> void:
	_log("ROOM JOINED. You are player %d%s." % [fusion.get_local_player_id(), " (master)" if fusion.is_master_client() else ""])
	ping_btn.disabled = false
	_refresh_players()

func _refresh_players() -> void:
	if fusion == null or not fusion.is_in_room():
		players_label.text = "Players: -"
		return
	var room = fusion.get_room()
	var lines := []
	for p in room.get_players():
		lines.append("%s (#%d)%s" % [p.get_name(), p.get_number(), " *" if p.get_is_master_client() else ""])
	players_label.text = "Players in room (%d): %s" % [room.get_player_count(), ", ".join(lines)]

func _on_ping() -> void:
	# Only checks that a room is alive: the player list refreshes from the server.
	_log("Room '%s' has %d player(s)." % [fusion.get_room().get_room_name(), fusion.get_room().get_player_count()])
	_refresh_players()
