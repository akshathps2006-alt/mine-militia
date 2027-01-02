extends Node
## App shell: profile, menus, LAN lobby and results screen.

const Data := preload("res://scripts/data.gd")
const Art := preload("res://scripts/art.gd")
const Game := preload("res://scripts/game.gd")
const Hud := preload("res://scripts/hud.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Wardrobe := preload("res://scripts/wardrobe.gd")
const LobbyAnim := preload("res://scripts/lobby_anim.gd")
const Screens := preload("res://scripts/screens.gd")
const LobbyArt := preload("res://scripts/lobbyart.gd")
const PostFX := preload("res://scripts/postfx.gd")
const Social := preload("res://scripts/social.gd")
const Store := preload("res://scripts/store.gd")
const Mail := preload("res://scripts/mail.gd")
const Daily := preload("res://scripts/daily.gd")
const Updater := preload("res://scripts/updater.gd")
const Packs := preload("res://scripts/packs.gd")
const Story := preload("res://scripts/story.gd")
const Chat := preload("res://scripts/chat.gd")
const Lucky := preload("res://scripts/lucky.gd")
const LuckyUI := preload("res://scripts/lucky_ui.gd")

const VERSION := "9.5"
const FPS_STEPS := [30, 40, 50, 60, 90, 120]
const TITLE_IMAGES := ["res://assets/title.png", "res://assets/title.jpg", "res://assets/title.jpeg", "res://assets/title.webp"]
const PORT := 8910
const MAX_PLAYERS := 8
const SAVE_PATH := "user://profile.cfg"

## Animated jungle scene behind the menus.
class MenuArt extends Control:
	var time := 0.0
	func _process(delta: float) -> void:
		time += delta
		queue_redraw()
	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), size, Vector2(0, h)]), PackedColorArray([Color("#16233f"), Color("#16233f"), Color("#c9734f"), Color("#c9734f")]))
		draw_texture_rect(Art.puff(), Rect2(w * 0.62, h * 0.18, 420, 420), false, Color("#ffd08a", 0.5))
		for i in range(5):
			var x := fposmod(i * 330.0 + time * 14.0, w + 500.0) - 250.0
			for blob in [Vector3(0, 0, 60), Vector3(55, -14, 75), Vector3(115, 4, 55)]:
				draw_texture_rect(Art.puff(), Rect2(x + blob.x - blob.z, 90 + (i % 3) * 55 + blob.y - blob.z * 0.6, blob.z * 2, blob.z * 1.2), false, Color(1.0, 0.8, 0.72, 0.3))
		for layer in range(3):
			var base := h * (0.66 + layer * 0.11)
			var color: Color = [Color("#5b4a68"), Color("#33485a"), Color("#1c3634")][layer]
			var pts := PackedVector2Array([Vector2(0, h)])
			for i in range(0, 25):
				var x := w * i / 24.0
				pts.append(Vector2(x, base - absf(sin(i * (1.3 + layer * 0.4) + layer * 2.0)) * (120.0 - layer * 35.0)))
			pts.append(Vector2(w, h))
			draw_colored_polygon(pts, color)

## One drawing pass of an animated portrait (behind the soldier, the soldier, in front).
class AnimLayer extends Control:
	var painter := Callable()
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		if painter.is_valid():
			painter.call(self)

class Portrait extends Control:
	var accent := Color.WHITE
	var look := {}
	var hero := -1
	var weapon := 1
	var k := 3.0
	var head_only := false # zoom in for wardrobe thumbnails
	var focus := 0.0 # shift the view down the body, in soldier pixels
	var animate := false # play the hero's lobby action (set before adding to the tree)
	var _clock := 0.5
	var _pose := {}
	var _layers: Array[AnimLayer] = []
	var _emote: Control
	signal tapped
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			tapped.emit()
	## Shows an emote bubble above the head for a few seconds.
	func play_emote(kind: String, text: String, secs: float) -> void:
		if _emote != null:
			_emote.queue_free()
		var ep = load("res://scripts/screens.gd").EmotePreview.new()
		ep.kind = kind
		ep.text = text
		ep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ep.size = Vector2(160, 150)
		ep.position = Vector2(size.x * 0.5 - 80.0, maxf(0.0, size.y * 0.5 - 150.0))
		add_child(ep)
		_emote = ep
		get_tree().create_timer(secs).timeout.connect(func():
			if is_instance_valid(ep):
				ep.queue_free()
		)
	func _ready() -> void:
		if not animate or hero < 0:
			return
		clip_contents = true
		for painter in [_paint_back, _paint_body, _paint_front]:
			var layer := AnimLayer.new()
			layer.painter = painter
			add_child(layer)
			_layers.append(layer)
		_pose = LobbyAnim.pose(hero, _clock)
	func _origin() -> Vector2:
		if animate and not _layers.is_empty(): # feet near the bottom, headroom for the effects above
			return Vector2(size.x * 0.5 - 8.0, size.y - 30.0 * k - 8.0)
		if focus != 0.0:
			return size * 0.5 + Vector2(0, -focus * k)
		return size * 0.5 + (Vector2(-2.0 * k, 25.0 * k) if head_only else Vector2(-8, 4 * k))
	func _tint() -> Color:
		return Wardrobe.COLORS[look.color] if look.color > 0 else accent
	func _shown() -> Dictionary:
		return Art.cat_look(look, hero)
	func _paint_back(c: CanvasItem) -> void:
		var shift: Vector2 = _pose.shift
		c.draw_texture_rect(Art.puff(), Rect2(size * 0.5 + Vector2(-30 * k, 28 * k - 4) + shift * k, Vector2(60 * k, 10 * k)), false, Color(0, 0, 0, 0.55))
		LobbyAnim.back(c, hero, _clock, _origin(), k)
	func _paint_body(c: CanvasItem) -> void:
		var shift: Vector2 = _pose.shift
		var at := _origin() + shift * k
		for g: Dictionary in _pose.ghosts:
			if g.a > 0.02:
				c.draw_texture_rect(Art.puff(), Rect2(at + g.off * k - Vector2(22, 38) * k, Vector2(44, 76) * k), false, Color(accent, g.a))
		var aim := Vector2(1, -0.08).normalized()
		Art.soldier(c, at, aim, _tint(), Color("#f2c94c"), -1, _shown(), 0.0, false, Time.get_ticks_msec() * 0.001, k, _pose.lean, false, 0.0, Color.WHITE, 0.0, Vector2.RIGHT, false, _pose.hands)
	func _paint_front(c: CanvasItem) -> void:
		LobbyAnim.front(c, hero, _clock, _origin(), k, _pose.shift, _pose.hands)
	func _draw() -> void:
		if not _layers.is_empty():
			return
		var tint: Color = Wardrobe.COLORS[look.color] if look.color > 0 else accent
		var at := _origin()
		if not head_only and focus == 0.0:
			draw_texture_rect(Art.puff(), Rect2(size * 0.5 + Vector2(-30 * k, 28 * k - 4), Vector2(60 * k, 10 * k)), false, Color(0, 0, 0, 0.55))
		Art.soldier(self, at, Vector2(1, -0.08).normalized(), tint, Color("#f2c94c"), weapon, _shown(), 0.0, false, 0.0 if head_only else Time.get_ticks_msec() * 0.001, k)
	func _process(delta: float) -> void:
		if not _layers.is_empty():
			_clock += delta
			_pose = LobbyAnim.pose(hero, _clock)
			_layers[1].modulate.a = _pose.alpha
			for layer in _layers:
				layer.queue_redraw()
		elif not head_only:
			queue_redraw()

var profile := {"name": "Soldier", "hero": 0, "helmet": 0, "difficulty": 1, "map": 0, "mode": 0, "sensitivity": 1.0, "xp": 0, "best_wave": 0,
	"look": {}, "owned_bundles": [], "bundle_on": "", "ice_button": false, "daily_day": 0, "daily_last": "", "owned_jetfx": false, "jetfx_on": false, "gold_v": 0, "diamond_v": 0, "gold_pity": 0, "diamond_pity": 0, "br_played": 0, "br_wins": 0, "mission_base": {}, "server": "", "lan_mode": 0, "music": true, "lobby_music": "menu", "chute": 0, "fx": true, "kill_sound": true, "graphics": 2, "fps": 3, "hud": {}, "hud_scale": 1.0, "hud_alpha": 1.0,
	"event_winter": 0, "event_winter_claimed": false, "owned_skins": [], "equipped_skins": {}, "event_wave": 0, "event_wave_claimed": false, "owned_emotes": [], "emote": "", "pid": "", "friends": [], "matches": 0, "kills": 0, "coins": 0, "rxp": 0, "rank_migrated": false, "owned_chutes": [0, 1, 2], "lobby_bg": "frozen", "bg_ver": 0, "owned_laser": false, "laser_on": true, "bloom": true, "crate_month": "", "crates_bought": 0, "gaba_level": 0, "mail_read": [], "mail_claimed": [], "mail_cache": []}
var game: Node2D
var postfx: CanvasLayer
var hud: Control
var sfx: Node
var ui: CanvasLayer
var screen: Control
var screen_name := ""
var back_action := Callable() # what the Android back button does on this screen
var lobby := {} # peer id -> {name, team, ready, hero, helmet}
var online := false
var hosting := false
var fill_bots := true
var status := ""
var last_address := ""
var story_level := 1
var last_br_squad := 1 # 1 solo, 2 duo, 4 squad
var _event_note := ""
var last_br_map := Data.ROYALE_MAP # the battle royale map picked last, for PLAY AGAIN
var _roster_box: HBoxContainer
var _status_label: Label
var _first_run := false
# public online play
var public := false # in a match found through the matchmaking server
var server_mode := false # this process is a dedicated match server
var srv := {}
var _mm := {} # matchmaking state: url, mode, ticket, state, players, left
var _mm_label: Label
var _mm_busy := false
var _mm_poll := 0.0

func _ready() -> void:
	Packs.load_installed()
	_load_profile()
	sfx = Sfx.new()
	sfx.name = "Sfx"
	add_child(sfx)
	game = Game.new()
	game.name = "Game"
	game.sfx = sfx
	add_child(game)
	postfx = PostFX.new()
	add_child(postfx)
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 2
	add_child(hud_layer)
	hud = Hud.new()
	hud.game = game
	hud.visible = false
	hud_layer.add_child(hud)
	game.hud = hud
	hud.pause_pressed.connect(_toggle_pause)
	hud.chat_pressed.connect(open_match_chat)
	game.match_ended.connect(_on_match_ended)
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	apply_settings()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_leave_network.bind("Could not reach that host."))
	multiplayer.server_disconnected.connect(_on_host_lost)
	var args := OS.get_cmdline_user_args()
	if args.has("--server"):
		_start_server(args)
	else:
		_invite_udp = PacketPeerUDP.new()
		if _invite_udp.bind(Social.INVITE_PORT) != OK:
			_invite_udp = null # another copy is already listening; invites just will not arrive
		show_title()
		_queue_warmup()
		if DisplayServer.get_name() != "headless":
			Updater.check(self, VERSION)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and game != null:
		if back_action.is_valid():
			back_action.call()
		elif game.running and not game.over:
			_toggle_pause()
		elif screen_name != "home":
			_back_to_home()
		else:
			get_tree().quit()

# ---------------------------------------------------------------- profile

func _load_profile() -> void:
	var cfg := ConfigFile.new()
	_first_run = not FileAccess.file_exists(SAVE_PATH)
	if cfg.load(SAVE_PATH) == OK:
		for key in profile:
			var value: Variant = cfg.get_value("profile", key, profile[key])
			if typeof(value) == typeof(profile[key]):
				profile[key] = value
	# Saves from before 4.3 had one sound switch and only a choice of headgear.
	profile.fx = cfg.get_value("profile", "fx", cfg.get_value("profile", "sound", true))
	profile.music = cfg.get_value("profile", "music", true)
	if int(profile.bg_ver) < 2: # v6.9: the Frozen Falls picture is the default lobby
		profile.lobby_bg = "frozen"
		profile.bg_ver = 2
	if int(profile.hero) == Data.GABA and int(profile.gaba_level) <= 0:
		profile.hero = 0 # GABA has to be bought first
	if profile.look.is_empty():
		profile.look = {"hat": profile.helmet}
	profile.look = Wardrobe.clean(profile.look)
	# every player gets one permanent ID the first time the game runs
	if Social.clean_pid(profile.pid) == "":
		profile.pid = Social.new_pid()
		_save_profile()
	# the old XP counter becomes the first rank XP, once
	if not profile.rank_migrated:
		profile.rank_migrated = true
		profile.rxp = int(profile.xp) / 5
		_save_profile()
	for base_chute in [0, 1, 2]:
		if not profile.owned_chutes.has(base_chute):
			profile.owned_chutes.append(base_chute)
	if not profile.owned_chutes.has(profile.chute):
		profile.chute = 0
	profile.friends = profile.friends.filter(func(f: Variant) -> bool: return f is Dictionary and Social.clean_pid(f.get("id", "")) != "" and f.has("name"))

func _save_profile() -> void:
	var cfg := ConfigFile.new()
	for key in profile:
		cfg.set_value("profile", key, profile[key])
	cfg.save(SAVE_PATH)

## Pushes the saved settings into the sound, HUD and game objects.
func apply_settings() -> void:
	# The cap is a ceiling: a phone that cannot reach it simply runs as fast as it can.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = FPS_STEPS[clampi(profile.fps, 0, FPS_STEPS.size() - 1)]
	sfx.enabled = profile.fx
	sfx.music_enabled = profile.music
	sfx.lobby_choice = profile.lobby_music
	game.emote_id = profile.emote if profile.owned_emotes.has(profile.emote) else ""
	game.laser = bool(profile.owned_laser) and bool(profile.laser_on)
	game.kill_sound = bool(profile.kill_sound)
	game.ice_button = bool(profile.ice_button)
	game.chute_style = clampi(profile.chute, 0, Data.CHUTES.size() - 1)
	var quality: int = clampi(profile.graphics, 0, 3)
	get_viewport().msaa_2d = Viewport.MSAA_4X if quality == 3 else Viewport.MSAA_DISABLED
	hud.sensitivity = profile.sensitivity
	hud.layout = profile.hud
	hud.button_scale = profile.hud_scale
	hud.button_alpha = profile.hud_alpha
	hud.quality = quality
	game.quality = quality
	if postfx != null:
		postfx.set_state(bool(profile.bloom) and game.running, quality)
	if game.running:
		game.scenery.quality = quality
		game.scenery.build(game.map_index, game.camera)

func _rank() -> String:
	var ranks := ["RECRUIT", "PRIVATE", "CORPORAL", "SERGEANT", "CAPTAIN", "MAJOR", "COMMANDER"]
	return ranks[mini(int(sqrt(profile.xp / 50.0)), ranks.size() - 1)]

# ---------------------------------------------------------------- widgets

func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(10)
	s.border_width_bottom = 6
	s.set_content_margin_all(12)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 4
	return s

func _new_screen(id: String, dim := false) -> VBoxContainer:
	if screen != null:
		ui.remove_child(screen)
		screen.queue_free()
	screen_name = id
	back_action = Callable()
	if sfx != null and not game.running:
		sfx.play_music("menu")
	_roster_box = null
	_status_label = null
	screen = ColorRect.new()
	screen.color = Color(0.03, 0.05, 0.08, 0.72) if dim else Color("#0d131f")
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ui.add_child(screen)
	if not dim:
		var bg: String = profile.lobby_bg
		var bloom_q: int = clampi(profile.graphics, 0, 3) if profile.bloom else 0
		if bg == "classic":
			var art := MenuArt.new()
			art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			screen.add_child(art)
			if bloom_q > 0:
				screen.add_child(PostFX.make_rect(bloom_q))
		else:
			screen.add_child(LobbyArt.build(bg, bloom_q))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	screen.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)
	return col

func _label(parent: Node, text: String, font_size := 18, color := Color("#e8edf5"), centre := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if centre:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

func _button(parent: Node, text: String, action: Callable, height := 52.0, accent := Color("#3a5172")) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", _style(Color("#172235"), accent))
	b.add_theme_stylebox_override("hover", _style(Color("#223350"), accent.lightened(0.3)))
	b.add_theme_stylebox_override("pressed", _style(Color("#2c456b"), Color("#8fd4ff")))
	b.add_theme_stylebox_override("disabled", _style(Color("#121823"), Color("#2a3342")))
	b.pressed.connect(action)
	parent.add_child(b)
	return b

## A button that steps through a list of values and relabels itself.
func _cycle(parent: Node, title: String, key: String, names: Array, changed := Callable()) -> Button:
	if int(profile[key]) >= names.size():
		profile[key] = 0 # e.g. a hidden story map index
	var b := _button(parent, "%s: %s" % [title, names[profile[key]]], func(): pass)
	b.pressed.connect(func():
		profile[key] = (profile[key] + 1) % names.size()
		b.text = "%s: %s" % [title, names[profile[key]]]
		_save_profile()
		if changed.is_valid():
			changed.call()
	)
	return b

func _row(parent: Node) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 12)
	parent.add_child(r)
	return r

func _column(parent: Node) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 10)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(c)
	return c

## Maps for every mode except battle royale, which has its own island.
## Index in Data.MAPS of the nth map of the MAP picker (downloaded maps come after the battle royale islands).
func _real_map(n: int) -> int:
	var list: Array = []
	for i in range(Data.MAPS.size()):
		if not Data.MAPS[i].get("royale", false) and not Data.MAPS[i].get("hidden", false):
			list.append(i)
	return list[clampi(n, 0, list.size() - 1)]

func _map_names() -> Array:
	return Data.MAPS.filter(func(m): return not m.get("royale", false) and not m.get("hidden", false)).map(func(m): return m.name)

# ---------------------------------------------------------------- names and heroes

static func clean_name(raw: String) -> String:
	var text := raw.replace("\n", " ").replace("\t", " ").strip_edges().left(16).strip_edges()
	return "Soldier" if text.is_empty() else text

## Makes a name unique among the other players in the room.
func unique_name(raw: String, owner_id: int) -> String:
	var wanted := clean_name(raw)
	var taken: Array = []
	for id in lobby:
		if id != owner_id:
			taken.append(lobby[id].name.to_lower())
	var result := wanted
	var n := 2
	while taken.has(result.to_lower()):
		result = "%s %d" % [wanted.left(13), n]
		n += 1
	return result

func _name_field(parent: Node, changed: Callable) -> LineEdit:
	var input := LineEdit.new()
	input.text = "" if profile.name == "Soldier" else profile.name
	input.max_length = 16
	input.placeholder_text = "Type your player name"
	input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	input.custom_minimum_size = Vector2(0, 50)
	input.add_theme_font_size_override("font_size", 22)
	input.text_changed.connect(func(t: String):
		profile.name = clean_name(t)
		_save_profile()
	)
	var done := func(): changed.call()
	input.text_submitted.connect(func(_t): done.call())
	input.focus_exited.connect(done)
	parent.add_child(input)
	return input

## First screen: your own artwork (assets/title.png) with TAP TO BEGIN.
func show_title() -> void:
	var root := _new_screen("title")
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	var found := ""
	for path in TITLE_IMAGES:
		if ResourceLoader.exists(path):
			found = path
			break
	if found != "":
		# a dimmed copy fills the screen, the picture itself is shown whole in front of it
		for fit in [false, true]:
			var pic := TextureRect.new()
			pic.texture = load(found)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if fit else TextureRect.STRETCH_KEEP_ASPECT_COVERED
			pic.modulate = Color.WHITE if fit else Color(0.28, 0.28, 0.32)
			pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			screen.add_child(pic)
			screen.move_child(pic, 0 if not fit else 1)
	else:
		root.alignment = BoxContainer.ALIGNMENT_CENTER
		var title := _label(root, "MINE MILITIA", 78, Color("#ffd23f"))
		title.add_theme_color_override("font_outline_color", Color("#3a1d10"))
		title.add_theme_constant_override("outline_size", 18)
	if found != "": # the game's name across the top of the picture
		var name_label := Label.new()
		name_label.text = "MINE MILITIA"
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.add_theme_font_size_override("font_size", 64)
		name_label.add_theme_color_override("font_color", Color("#ffd23f"))
		name_label.add_theme_color_override("font_outline_color", Color("#3a1d10"))
		name_label.add_theme_constant_override("outline_size", 16)
		name_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		name_label.offset_top = 30
		name_label.offset_bottom = 120
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		screen.add_child(name_label)
	var tap := Label.new()
	tap.text = "TAP TO BEGIN"
	tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tap.add_theme_font_size_override("font_size", 34)
	tap.add_theme_color_override("font_color", Color.WHITE)
	tap.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	tap.add_theme_constant_override("outline_size", 10)
	tap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tap.offset_top = -110
	tap.offset_bottom = -50
	tap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(tap)
	var blink := tap.create_tween().set_loops()
	blink.tween_property(tap, "modulate:a", 0.25, 0.7)
	blink.tween_property(tap, "modulate:a", 1.0, 0.7)
	var begin := func():
		if screen_name != "title":
			return
		blink.kill()
		if _first_run:
			show_name_prompt()
		else:
			show_home()
	screen.gui_input.connect(func(event: InputEvent):
		if (event is InputEventMouseButton or event is InputEventScreenTouch or event is InputEventKey) and event.pressed:
			begin.call()
	)
	back_action = func(): get_tree().quit()

func show_name_prompt() -> void:
	var root := _new_screen("name")
	root.alignment = BoxContainer.ALIGNMENT_BEGIN # stay above the phone keyboard
	_label(root, "CHOOSE YOUR NAME", 40, Color("#ffd23f"))
	_label(root, "Other players see this above your soldier. You can change it any time.", 16)
	var input := _name_field(root, func(): pass)
	input.text_submitted.connect(func(_t): show_home())
	_button(root, "CONTINUE", func():
		_save_profile()
		show_home()
	, 60, Color("#c79a3c"))

func show_heroes(back: Callable) -> void:
	var root := _new_screen("heroes")
	_label(root, "CHOOSE YOUR HERO", 30, Color("#ffd23f"))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	root.add_child(grid)
	for i in range(Data.HEROES.size()):
		var hero: Dictionary = Data.HEROES[i]
		var locked: bool = i == Data.GABA and int(profile.get("gaba_level", 0)) <= 0
		var card := _button(grid, "", func():
			if locked:
				Store.screen(self, show_heroes.bind(back), 6, 0, "")
				return
			profile.hero = i
			_save_profile()
			back.call()
		, 0, hero.color if i == profile.hero else Color("#3a5172"))
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(row)
		var portrait := Portrait.new()
		portrait.custom_minimum_size = Vector2(100, 0)
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.accent = hero.color
		portrait.hero = i
		portrait.look = profile.look
		portrait.k = 1.5
		portrait.animate = true
		row.add_child(portrait)
		var text := _column(row)
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label(text, hero.name + ("  (selected)" if i == profile.hero else ""), 22, hero.color, false)
		var info := _label(text, "%s\nCooldown %ds" % [hero.desc, int(hero.cooldown)], 13, Color("#dbe4f2"), false)
		if i == Data.GABA:
			var gl := maxi(1, int(profile.get("gaba_level", 0)))
			info.text = "%s\n%s" % [hero.desc, Store.gaba_stats(gl)]
			if locked:
				info.text += "\nLOCKED: buy in the STORE for %d coins (tap)" % Data.GABA_PRICE
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(root, "BACK", back, 48)
	back_action = back

# ---------------------------------------------------------------- home

func show_home() -> void:
	var root := _new_screen("home")
	var title := _label(root, "MINE MILITIA", 62, Color("#ffd23f"))
	title.add_theme_color_override("font_outline_color", Color("#3a1d10"))
	title.add_theme_constant_override("outline_size", 16)
	var sub := _label(root, "v%s  •  %s  •  BEST SURVIVAL WAVE %d" % [VERSION, Data.RANKS[Data.rank_of(int(profile.rxp))].name, profile.best_wave], 15, Color("#e8eefb"))
	sub.add_theme_color_override("font_outline_color", Color("#06101e"))
	sub.add_theme_constant_override("outline_size", 8)
	var body := _row(root)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left := _column(body)
	var portrait := Portrait.new()
	portrait.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait.custom_minimum_size = Vector2(0, 190)
	portrait.accent = Data.HEROES[profile.hero].color
	portrait.hero = profile.hero
	portrait.look = my_look()
	portrait.animate = true
	portrait.k = 2.3
	left.add_child(portrait)
	portrait.tapped.connect(func():
		var id: String = str(profile.emote)
		if id == "" or not profile.owned_emotes.has(id):
			_toast_hint(portrait, "No emote yet. Get one in the STORE or EVENTS.")
			return
		for e: Dictionary in Data.EMOTES:
			if e.id == id:
				portrait.play_emote(id, str(e.text), 4.5 if id == "dance" else 2.6)
	)
	_label(left, "YOUR NAME", 13, Color("#ffd23f"))
	_name_field(left, func(): pass)
	var hero_info := _label(left, "%s: %s" % [Data.HEROES[profile.hero].ability, Data.HEROES[profile.hero].desc], 14, Color("#e8eefb"))
	hero_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var look := _row(left)
	_button(look, "HERO: " + Data.HEROES[profile.hero].name, show_heroes.bind(show_home), 52, Data.HEROES[profile.hero].color)
	_button(look, "AVATAR", Screens.wardrobe.bind(self, show_home), 52, Color("#b06ad9"))
	var right := _column(body)
	var gold := Color("#c79a3c")
	_button(right, "QUICK PLAY", func(): start_solo(_quick_mode()), 68, gold)
	_button(right, "SURVIVAL", func(): start_solo(Data.SURVIVAL), 68, gold)
	_button(right, "BATTLE ROYALE", show_br_maps, 68, Color("#3fa7d6"))
	_button(right, "ONLINE PLAY", show_online, 68, Color("#4cae6a"))
	_button(right, "LAN MULTIPLAYER", show_lobby, 68)
	var opts := _row(right)
	_cycle(opts, "MODE", "mode", ["DEATHMATCH", "TEAMS", "CAPTURE FLAG"])
	_cycle(opts, "MAP", "map", _map_names())
	var opts2 := _row(right)
	_cycle(opts2, "BOTS", "difficulty", Data.DIFFICULTY.map(func(d): return d.name))
	_button(opts2, "STORE", Store.screen.bind(self, show_home), 0, Color("#ffd23f"))
	_button(opts2, "VAULT", Screens.vault.bind(self, show_home), 0, Color("#d9a441"))
	_button(opts2, "SETTINGS", Screens.settings.bind(self, show_home))
	_weapons_button()
	_social_buttons()
	_label(root, "Touch: left thumb moves (push up to fly), right thumb aims and fires.   Keyboard: A/D, W or Space, mouse, G, 1-3 or T, E, R, Q, F, V punch, C scope, Esc.", 13, Color("#e8eefb"))

## Round PROFILE and FRIENDS buttons in the top-right corner of the lobby.
## The player's coins, top left of the lobby. Tapping it opens the store.
func _coin_pill() -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		var st := StyleBoxFlat.new()
		st.bg_color = Color("#101a2e") if state != "hover" else Color("#1b2c4a")
		st.set_corner_radius_all(30)
		st.set_border_width_all(3)
		st.border_color = Color("#ffd23f")
		b.add_theme_stylebox_override(state, st)
	b.position = Vector2(14, 12)
	b.size = Vector2(190, 56)
	var coin := Store.Coin.new()
	coin.custom_minimum_size = Vector2(34, 34)
	coin.size = Vector2(34, 34)
	coin.position = Vector2(12, 11)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(coin)
	var l := Label.new()
	l.text = "%d" % int(profile.coins)
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color("#ffd23f"))
	l.position = Vector2(56, 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	b.pressed.connect(func(): Store.screen(self, show_home, 0, 0, ""))
	screen.add_child(b)

func _toast_hint(near: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color("#ffd23f"))
	l.add_theme_color_override("font_outline_color", Color("#06101e"))
	l.add_theme_constant_override("outline_size", 6)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(200, 0)
	l.position = Vector2(8, 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	near.add_child(l)
	get_tree().create_timer(2.2).timeout.connect(func():
		if is_instance_valid(l):
			l.queue_free()
	)

func _social_buttons() -> void:
	_coin_pill()
	var specs := [
		[Art.icon_friends(), Social.friends_screen.bind(self, show_home), Color("#4cae6a"), profile.friends.size()],
		[Art.icon_profile(), Social.profile_screen.bind(self, show_home), Color("#3fa7d6"), 0],
		[Art.icon_mail(), Mail.screen.bind(self, show_home), Color("#e8a33d"), Mail.unread(self)],
		[Art.icon_gift(), Daily.screen.bind(self, show_home, ""), Color("#ff5f8a"), 1 if Daily.can_claim(self) else 0],
	]
	for n in range(specs.size()):
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for state in ["normal", "hover", "pressed"]:
			var st := StyleBoxFlat.new()
			st.bg_color = Color("#101a2e") if state != "hover" else Color("#1b2c4a")
			st.set_corner_radius_all(40)
			st.set_border_width_all(4)
			st.border_color = specs[n][2] if state != "pressed" else Color("#ffd23f")
			st.shadow_color = Color(specs[n][2], 0.45)
			st.shadow_size = 8
			b.add_theme_stylebox_override(state, st)
		b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		b.offset_right = -14 - n * 92
		b.offset_left = b.offset_right - 80
		b.offset_top = 10
		b.offset_bottom = 90
		var icon := TextureRect.new()
		icon.texture = specs[n][0]
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 16
		icon.offset_right = -16
		icon.offset_top = 16
		icon.offset_bottom = -16
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(icon)
		if specs[n][3] > 0:
			var badge := Label.new()
			badge.text = str(specs[n][3])
			badge.add_theme_font_size_override("font_size", 14)
			badge.add_theme_color_override("font_color", Color("#14161c"))
			var bs := StyleBoxFlat.new()
			bs.bg_color = Color("#ffd23f")
			bs.set_corner_radius_all(10)
			bs.content_margin_left = 6
			bs.content_margin_right = 6
			badge.add_theme_stylebox_override("normal", bs)
			badge.position = Vector2(54, 0)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(badge)
		b.pressed.connect(specs[n][1])
		screen.add_child(b)

## A round gun button on the left of the home screen opens the weapon list.
func _weapons_button() -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(84, 84)
	b.size = Vector2(84, 84)
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		var st := StyleBoxFlat.new()
		st.bg_color = Color("#172235") if state != "hover" else Color("#223350")
		st.set_corner_radius_all(42)
		st.set_border_width_all(4)
		st.border_color = Color("#d9a441") if state != "pressed" else Color("#8fd4ff")
		b.add_theme_stylebox_override(state, st)
	b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	b.offset_left = 14
	b.offset_right = 90
	b.offset_top = -221
	b.offset_bottom = -145
	var icon := TextureRect.new()
	icon.texture = Art.gun_texture(Data.ASSAULT)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 10
	icon.offset_right = -10
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	b.pressed.connect(show_weapons.bind(show_home))
	screen.add_child(b)
	_cloud_button()
	_royale_button()
	_story_button()
	_events_button()

## A round cloud button under the weapons button opens the DOWNLOADS screen.
func _cloud_button() -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		var st := StyleBoxFlat.new()
		st.bg_color = Color("#172235") if state != "hover" else Color("#223350")
		st.set_corner_radius_all(42)
		st.set_border_width_all(4)
		st.border_color = Color("#6fc3ff") if state != "pressed" else Color("#ffd23f")
		b.add_theme_stylebox_override(state, st)
	b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	b.offset_left = 14
	b.offset_right = 90
	b.offset_top = -137
	b.offset_bottom = -61
	var icon := TextureRect.new()
	icon.texture = Art.svg("cloud_icon", 64, 48, '<path d="M16 38 A11 11 0 0 1 17 16 A15 15 0 0 1 46 14 A12 12 0 0 1 50 38Z" fill="#dff1ff" stroke="#14161c" stroke-width="2.5"/><path d="M32 18 L32 32 M26 27 L32 33 L38 27" stroke="#2f86d6" stroke-width="3.5" fill="none" stroke-linecap="round" stroke-linejoin="round"/>')
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 12
	icon.offset_right = -12
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	b.pressed.connect(show_downloads.bind(show_home))
	screen.add_child(b)

## The LUCKY ROYALE button, middle left of the lobby (a golden spinning wheel).
func _royale_button() -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		var st := StyleBoxFlat.new()
		st.bg_color = Color("#2a1f08") if state != "hover" else Color("#3d2f0e")
		st.set_corner_radius_all(42)
		st.set_border_width_all(4)
		st.border_color = Color("#ffd23f") if state != "pressed" else Color("#4be3ff")
		b.add_theme_stylebox_override(state, st)
	b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	b.offset_left = 14
	b.offset_right = 90
	b.offset_top = -53
	b.offset_bottom = 23
	var icon := TextureRect.new()
	icon.texture = Art.svg("lucky_icon", 64, 64, '<circle cx="32" cy="32" r="26" fill="#f2b21f" stroke="#14161c" stroke-width="3"/><g stroke="#14161c" stroke-width="2"><path d="M32 6 L32 58 M6 32 L58 32 M13.6 13.6 L50.4 50.4 M50.4 13.6 L13.6 50.4"/></g><circle cx="32" cy="32" r="8" fill="#4be3ff" stroke="#14161c" stroke-width="2.5"/><path d="M32 2 L28 11 L36 11Z" fill="#ff4f5a" stroke="#14161c" stroke-width="2"/><circle cx="32" cy="14" r="2.4" fill="#fff"/><circle cx="50" cy="32" r="2.4" fill="#fff"/><circle cx="32" cy="50" r="2.4" fill="#fff"/><circle cx="14" cy="32" r="2.4" fill="#fff"/>')
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 10
	icon.offset_right = -10
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	if Lucky.vouchers(self, "gold") + Lucky.vouchers(self, "diamond") > 0 or Lucky.missions_ready(self) > 0: # something to spin or claim
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(16, 16)
		dot.size = Vector2(16, 16)
		dot.position = Vector2(58, 2)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ds := StyleBoxFlat.new()
		ds.bg_color = Color("#ff3b3b")
		ds.set_corner_radius_all(8)
		dot.add_theme_stylebox_override("panel", ds)
		b.add_child(dot)
	b.pressed.connect(func(): LuckyUI.screen(self, show_home, "gold"))
	screen.add_child(b)

## Round book button under the cloud button: opens the story, or the downloads if the story is not installed yet.
func _story_button() -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		var st := StyleBoxFlat.new()
		st.bg_color = Color("#2a1b2e") if state != "hover" else Color("#3d2742")
		st.set_corner_radius_all(42)
		st.set_border_width_all(4)
		st.border_color = Color("#ff8a4c") if state != "pressed" else Color("#ffd23f")
		b.add_theme_stylebox_override(state, st)
	b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	b.offset_left = 14
	b.offset_right = 90
	b.offset_top = 31
	b.offset_bottom = 107
	var icon := TextureRect.new()
	icon.texture = Art.svg("story_icon", 64, 56, '<path d="M8 12 Q20 6 32 14 Q44 6 56 12 L56 46 Q44 40 32 48 Q20 40 8 46Z" fill="#f6e7c1" stroke="#14161c" stroke-width="2.5"/><path d="M32 14 L32 48" stroke="#14161c" stroke-width="2.5"/><path d="M36 24 L50 22 M36 31 L50 29 M36 38 L50 36" stroke="#b5651d" stroke-width="2.5"/><path d="M14 24 L28 26 M14 31 L28 33" stroke="#b5651d" stroke-width="2.5"/>')
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 12
	icon.offset_right = -12
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	b.pressed.connect(open_story)
	screen.add_child(b)

## Round snowflake button under the book button opens the EVENTS screen.
func _events_button() -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		var st := StyleBoxFlat.new()
		st.bg_color = Color("#12263a") if state != "hover" else Color("#1d3a57")
		st.set_corner_radius_all(42)
		st.set_border_width_all(4)
		st.border_color = Color("#9fe0ff") if state != "pressed" else Color("#ffd23f")
		b.add_theme_stylebox_override(state, st)
	b.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	b.offset_left = 14
	b.offset_right = 90
	b.offset_top = 115
	b.offset_bottom = 191
	var icon := TextureRect.new()
	icon.texture = Art.svg("events_icon", 64, 64, '<g stroke="#e8f8ff" stroke-width="4" stroke-linecap="round" fill="none"><path d="M32 8 L32 56 M11 20 L53 44 M11 44 L53 20"/><path d="M26 10 L32 16 L38 10 M26 54 L32 48 L38 54 M8 27 L16 25 L14 17 M56 37 L48 39 L50 47 M8 37 L16 39 L14 47 M56 27 L48 25 L50 17" stroke-width="2.6"/></g><circle cx="32" cy="32" r="4" fill="#ffd23f"/>')
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 12
	icon.offset_right = -12
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	if (profile.event_winter >= Data.WINTER_MATCHES and not profile.event_winter_claimed) or (profile.event_wave >= Data.WAVE_KILLS and not profile.event_wave_claimed): # a reward is waiting
		var dot := Panel.new()
		dot.add_theme_stylebox_override("panel", _style(Color("#ff4a3d"), Color.WHITE))
		dot.custom_minimum_size = Vector2(22, 22)
		dot.size = Vector2(22, 22)
		dot.position = Vector2(60, 0)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(dot)
	b.pressed.connect(show_events.bind(show_home))
	screen.add_child(b)

## Lets a finger drag a list: panels and buttons inside a ScrollContainer must pass touches on to it.
func _scroll_friendly(node: Node) -> void:
	if node is Control and not (node is LineEdit) and not (node is ScrollContainer) and node.mouse_filter == Control.MOUSE_FILTER_STOP:
		node.mouse_filter = Control.MOUSE_FILTER_PASS
	for child in node.get_children():
		_scroll_friendly(child)

## A snowy banner for the Winter Land event.
class SnowBanner extends Control:
	func _process(_delta: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var t := Time.get_ticks_msec() * 0.001
		var w := size.x
		var h := size.y
		for i in range(12):
			var y := h * float(i) / 12.0
			draw_rect(Rect2(0, y, w, h / 12.0 + 1.0), Color("#0d2a4a").lerp(Color("#5aa6d8"), float(i) / 11.0))
		for m in [[0.12, 0.62, 0.22], [0.36, 0.5, 0.28], [0.64, 0.6, 0.25], [0.88, 0.52, 0.22]]:
			var base := Vector2(w * float(m[0]), h)
			var peak := Vector2(w * float(m[0]), h * float(m[1]))
			var half: float = w * float(m[2]) * 0.5
			draw_colored_polygon(PackedVector2Array([base + Vector2(-half, 0), peak, base + Vector2(half, 0)]), Color("#cfe9fb"))
			draw_polyline(PackedVector2Array([base + Vector2(-half, 0), peak, base + Vector2(half, 0)]), Color("#1a1d24"), 2.0)
		draw_rect(Rect2(0, h - 22, w, 22), Color("#f4fbff"))
		for i in range(60):
			var fx := fposmod(float(i) * 97.0 + sin(t * 0.8 + i) * 18.0, maxf(w, 1.0))
			var fy := fposmod(t * (22.0 + (i % 5) * 8.0) + float(i) * 53.0, maxf(h, 1.0))
			draw_circle(Vector2(fx, fy), 1.5 + float(i % 3) * 0.8, Color(1, 1, 1, 0.9))
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(0, h * 0.42), "WINTER LAND", HORIZONTAL_ALIGNMENT_CENTER, w, 46, Color("#ffffff"))
		draw_string(font, Vector2(0, h * 0.42 + 34), "EVENT", HORIZONTAL_ALIGNMENT_CENTER, w, 24, Color("#ffd23f"))

## Events list. Winter Land: play battle royale on New York, then claim the winter pistol skin.
func show_events(back: Callable) -> void:
	var root := _new_screen("events")
	_label(root, "EVENTS", 34, Color("#ffd23f"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.add_child(list)
	var banner := SnowBanner.new()
	banner.custom_minimum_size = Vector2(0, 170)
	banner.mouse_filter = Control.MOUSE_FILTER_PASS
	list.add_child(banner)
	var done: int = mini(profile.event_winter, Data.WINTER_MATCHES)
	var claimed: bool = profile.event_winter_claimed
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style(Color("#15273b"), Color("#9fe0ff")))
	list.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	card.add_child(col)
	_label(col, "MISSION: PLAY %d BATTLE ROYALE MATCHES ON NEW YORK" % Data.WINTER_MATCHES, 18, Color("#ffffff"))
	var how := _label(col, "Choose BATTLE ROYALE, then the NEW YORK map, and finish a match (win or lose). Each finished match counts.", 14, Color("#bcd3e8"))
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bar := _row(col)
	for i in range(Data.WINTER_MATCHES):
		var seg := Panel.new()
		seg.custom_minimum_size = Vector2(0, 26)
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.add_theme_stylebox_override("panel", _style(Color("#4cc3ff") if i < done else Color("#243447"), Color("#9fe0ff") if i < done else Color("#3b5068")))
		seg.mouse_filter = Control.MOUSE_FILTER_PASS
		bar.add_child(seg)
	_label(col, "%d / %d MATCHES" % [done, Data.WINTER_MATCHES], 18, Color("#ffd23f"))
	_button(col, "PLAY BATTLE ROYALE: NEW YORK", show_br_teams.bind(Data.NYC_MAP), 56, Color("#3fa7d6"))
	var reward := PanelContainer.new()
	reward.add_theme_stylebox_override("panel", _style(Color("#102236"), Color("#ffd23f")))
	list.add_child(reward)
	var rcol := VBoxContainer.new()
	rcol.add_theme_constant_override("separation", 8)
	reward.add_child(rcol)
	_label(rcol, "REWARD", 15, Color("#ffd23f"))
	var pic := TextureRect.new()
	pic.texture = Art.skin_big()
	pic.custom_minimum_size = Vector2(0, 130)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_PASS
	rcol.add_child(pic)
	var skin: Dictionary = Data.SKINS[0]
	_label(rcol, skin.name, 22, Color("#bfe6fb"))
	var power := _label(rcol, _skin_power_text(skin), 15, Color("#e8f6ff"))
	power.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var claim: Button
	if claimed:
		claim = _button(rcol, "CLAIMED  -  see it in WEAPONS", show_weapons.bind(show_home), 58, Color("#4cae6a"))
	else:
		claim = _button(rcol, "CLAIM" if done >= Data.WINTER_MATCHES else "LOCKED  -  %d MORE TO PLAY" % (Data.WINTER_MATCHES - done), func():
			profile.event_winter_claimed = true
			if not profile.owned_skins.has(skin.id):
				profile.owned_skins.append(skin.id)
			profile.equipped_skins[str(skin.weapon)] = skin.id
			_save_profile()
			apply_settings()
			show_events(back)
		, 58, Color("#e0a82c") if done >= Data.WINTER_MATCHES else Color("#3a4658"))
		claim.disabled = done < Data.WINTER_MATCHES
	if claimed:
		var note := _label(rcol, "Equipped on your pistol. Open WEAPONS and tap the pistol to change it.", 13, Color("#bcd3e8"))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# second event: kill 25 in survival, get the wave emote
	var wave_done: int = mini(profile.event_wave, Data.WAVE_KILLS)
	var wave_claimed: bool = profile.event_wave_claimed
	var wcard := PanelContainer.new()
	wcard.add_theme_stylebox_override("panel", _style(Color("#2a1f3a"), Color("#ffd23f")))
	list.add_child(wcard)
	var wcol := VBoxContainer.new()
	wcol.add_theme_constant_override("separation", 10)
	wcard.add_child(wcol)
	_label(wcol, "EVENT: HAI!  -  FREE WAVE EMOTE", 22, Color("#ffd23f"))
	_label(wcol, "MISSION: GET %d KILLS IN SURVIVAL" % Data.WAVE_KILLS, 18, Color.WHITE)
	var whow := _label(wcol, "Kill players or bots in SURVIVAL mode. Kills add up across matches (story fights do not count).", 14, Color("#d8c9ee"))
	whow.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var wbar := ProgressBar.new()
	wbar.min_value = 0
	wbar.max_value = Data.WAVE_KILLS
	wbar.value = wave_done
	wbar.show_percentage = false
	wbar.custom_minimum_size = Vector2(0, 26)
	wbar.mouse_filter = Control.MOUSE_FILTER_PASS
	wcol.add_child(wbar)
	_label(wcol, "%d / %d KILLS" % [wave_done, Data.WAVE_KILLS], 18, Color("#ffd23f"))
	_button(wcol, "PLAY SURVIVAL", func(): start_solo(Data.SURVIVAL), 56, Color("#9a6ad0"))
	_label(wcol, "REWARD: WAVE EMOTE  (a hand waves and says HAI! above your head)", 15, Color("#ffffff"))
	if wave_claimed:
		_button(wcol, "CLAIMED  -  equip it in VAULT > EMOTE", Screens.vault.bind(self, show_home, 2), 58, Color("#4cae6a"))
	else:
		var wclaim := _button(wcol, "CLAIM" if wave_done >= Data.WAVE_KILLS else "LOCKED  -  %d MORE KILLS" % (Data.WAVE_KILLS - wave_done), func():
			profile.event_wave_claimed = true
			if not profile.owned_emotes.has("wave"):
				profile.owned_emotes.append("wave")
			profile.emote = "wave"
			_save_profile()
			apply_settings()
			show_events(back)
		, 58, Color("#e0a82c") if wave_done >= Data.WAVE_KILLS else Color("#3a4658"))
		wclaim.disabled = wave_done < Data.WAVE_KILLS
	_label(list, "More events coming soon.", 14, Color("#9fb3c8"))
	_scroll_friendly(list)
	_button(root, "BACK", back, 52)
	back_action = back

func _skin_power_text(skin: Dictionary) -> String:
	return "SKIN POWER\n+%d%% rate of fire\n+%d%% damage\n-%d%% reload time" % [roundi((skin.rate - 1.0) * 100.0), roundi((skin.damage - 1.0) * 100.0), roundi((1.0 - skin.reload) * 100.0)]

func open_story() -> void:
	if not Story.installed():
		show_downloads(show_home)
		return
	# Story content is a cloud download: if a newer version is up there, send the player to update it first.
	var http := HTTPRequest.new()
	http.timeout = 6.0
	ui.add_child(http)
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		var stale: Array = []
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			for pack: Dictionary in Packs.parse_manifest(body):
				var have := Packs.installed_version(pack.id)
				if pack.id in ["story_mode", "cherry_plaza"] and have != "" and have != pack.version:
					stale.append(pack.name.capitalize())
		if stale.is_empty():
			_open_story_chapters()
		else:
			show_downloads(show_home, "NEW STORY CONTENT: tap UPDATE on " + ", ".join(stale) + ", then close and reopen the game."))
	if http.request(Packs.MANIFEST_URL) != OK:
		http.queue_free()
		_open_story_chapters()

func _open_story_chapters() -> void:
	var chapters: Array = []
	for n in range(1, 10):
		var lv := Story.load_level(n)
		if lv.is_empty():
			break
		chapters.append(lv)
	if chapters.size() <= 1:
		start_story(1, true)
		return
	var root := _new_screen("story_chapters")
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	_label(root, "STORY MODE", 34, Color("#ffd23f"))
	for i in range(chapters.size()):
		var n := i + 1
		_button(root, "CHAPTER %d   %s" % [n, str(chapters[i].get("title", "")).get_slice("\u2022", 1).strip_edges()], func(): start_story(n, true), 64, Color("#9a6ad0"))
	_button(root, "BACK", show_home, 52)
	back_action = show_home

## Every map a level needs: its own and the ones its fights name.
func _story_maps_ok(level: Dictionary) -> bool:
	if Story.map_index(level) < 0:
		return false
	for id in level.get("fights", {}):
		var f: Dictionary = level.fights[id]
		if f.has("map") and Story.map_index({"map": f.map}) < 0:
			return false
	return true

var story_data := {}
var story_pos := 0 # index into the level's "sequence" (cut scenes and fights, in order)

func start_story(n: int, from_start: bool) -> void:
	var level := Story.load_level(n)
	if level.is_empty() or not _story_maps_ok(level):
		show_downloads(show_home)
		return
	story_level = n
	story_data = level
	if from_start:
		story_pos = 0
	_leave_network("", false)
	sfx.story_stream = Story.music(story_data)
	_story_step()

## Plays the current step of the story: a cut scene, or a fight (which comes back here when won).
func _story_step() -> void:
	var seq: Array = story_data.get("sequence", [])
	if story_pos >= seq.size():
		_story_finished()
		return
	var step: Dictionary = seq[story_pos]
	if step.has("scene"):
		_play_cutscene(story_data.scenes.get(step.scene, []), func() -> void:
			story_pos += 1
			_story_step())
	else:
		_story_fight(step.fight)

func _story_fight(id: String) -> void:
	var fight: Dictionary = story_data.fights[id].duplicate()
	var me_entry := _entry(1, profile, 0)
	if fight.has("hero"): # the story decides who you play in this fight
		for i in range(Data.HEROES.size()):
			if Data.HEROES[i].name == fight.hero:
				me_entry.hero = i
		me_entry.look = Wardrobe.clean({})
	var cfg := {"mode": Data.SURVIVAL, "map": Story.map_index({"map": fight.get("map", story_data.get("map", ""))}), "difficulty": profile.difficulty, "online": false, "my_id": 1, "roster": [me_entry], "story": fight}
	_begin(cfg)
	sfx.play_music("story")
	game._say(str(fight.get("title", "")), 3.0)

func _story_step_again() -> void:
	story_pos = clampi(story_pos, 0, story_data.sequence.size() - 1)
	while story_pos > 0 and not story_data.sequence[story_pos].has("fight"):
		story_pos -= 1
	_story_step()

func _story_finished() -> void:
	profile.xp += 100
	_save_profile()
	game.over = true
	_results_screen({"rows": [], "mode": Data.SURVIVAL, "title": "LEVEL COMPLETE", "story": story_data, "story_win": true, "wave": 1, "place": 0, "kills": 0, "deaths": 0, "players": [], "teams": [0, 0]})

func _play_cutscene(beats: Array, done: Callable) -> void:
	_new_screen("story_scene")
	sfx.story_stream = Story.music(story_data)
	sfx.play_music("story")
	var scene := Story.Cutscene.new()
	scene.beats = beats
	scene.cast = Story.build_cast(story_data, profile)
	scene.me_name = str(profile.name)
	ui.add_child(scene)
	scene.finished.connect(done)

## Extra content (new maps and other big files) that players download when they want it.
func show_downloads(back: Callable, notice := "") -> void:
	var root := _new_screen("downloads")
	_label(root, "DOWNLOADS", 30, Color("#ffd23f"))
	var note := _label(root, notice if notice != "" else "Extra maps and files, free. Use Wi-Fi for big ones.", 14, Color("#ffd23f") if notice != "" else Color("#9fb3c8"))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var status := _label(root, "Checking the cloud...", 16, Color("#dbe4f2"))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	_button(root, "BACK", back, 48)
	back_action = back
	var http := HTTPRequest.new()
	http.timeout = 12.0
	root.add_child(http)
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		var packs := Packs.parse_manifest(body) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else []
		if packs.is_empty():
			status.text = "Could not reach the cloud. Check your internet and try again." if result != HTTPRequest.RESULT_SUCCESS or code != 200 else "Nothing to download yet. Check back after the next update."
			return
		status.text = "%d download%s available" % [packs.size(), "" if packs.size() == 1 else "s"]
		for pack: Dictionary in packs:
			_download_row(list, pack)
		_scroll_friendly(list))
	http.request(Packs.MANIFEST_URL)

func _download_row(list: VBoxContainer, pack: Dictionary) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style(Color("#172235"), Color("#6fc3ff")))
	list.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	_label(col, "%s   •   %s" % [pack.name, Packs.size_text(pack.size)], 20, Color("#ffd23f"), false)
	var desc := _label(col, pack.desc, 13, Color("#dbe4f2"), false)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 14)
	bar.max_value = 1.0
	bar.show_percentage = false
	bar.visible = false
	col.add_child(bar)
	var button := Button.new()
	button.custom_minimum_size = Vector2(170, 56)
	button.focus_mode = Control.FOCUS_NONE
	row.add_child(button)
	var del := Button.new()
	del.text = "DELETE"
	del.custom_minimum_size = Vector2(100, 56)
	del.focus_mode = Control.FOCUS_NONE
	row.add_child(del)
	var http := HTTPRequest.new()
	http.use_threads = true
	card.add_child(http)
	var refresh := func() -> void:
		del.visible = Packs.installed_version(pack.id) != ""
		var have := Packs.installed_version(pack.id)
		if have == "":
			button.text = "DOWNLOAD"
		elif have != pack.version:
			button.text = "UPDATE"
		else:
			button.text = "DOWNLOADED"
		button.disabled = have == pack.version
	refresh.call()
	del.pressed.connect(func() -> void:
		Packs.remove(pack.id)
		refresh.call()
		desc.text = pack.desc + "  (removed; the map disappears after you restart the game)")
	var tick := Timer.new()
	tick.wait_time = 0.15
	card.add_child(tick)
	tick.timeout.connect(func() -> void:
		var total := http.get_body_size()
		bar.value = float(http.get_downloaded_bytes()) / float(total) if total > 0 else 0.0
		button.text = "%d%%" % int(bar.value * 100.0))
	button.pressed.connect(func() -> void:
		button.disabled = true
		bar.visible = true
		bar.value = 0.0
		DirAccess.make_dir_recursive_absolute(Packs.DIR)
		http.download_file = Packs.file_for(pack.id) + ".part"
		tick.start()
		if http.request(pack.url) != OK:
			tick.stop()
			button.text = "FAILED, RETRY"
			button.disabled = false)
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
		tick.stop()
		bar.visible = false
		var was_mounted := Packs.mounted.has(pack.id)
		if result == HTTPRequest.RESULT_SUCCESS and code == 200 and Packs.finish_download(pack):
			sfx.play("pickup")
			refresh.call()
			if was_mounted:
				desc.text = pack.desc + "  (UPDATED: close and reopen the game to use the new version)"
		else:
			DirAccess.remove_absolute(Packs.file_for(pack.id) + ".part")
			button.text = "FAILED, RETRY"
			button.disabled = false)

## Every weapon in the game with its numbers.
func show_weapons(back: Callable) -> void:
	var root := _new_screen("weapons")
	_label(root, "WEAPONS  •  %d GUNS  •  %d MELEE  •  7 GRENADES" % [Data.WEAPONS.size(), Data.MELEE.size()], 30, Color("#ffd23f"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)
	for k: Dictionary in Data.SKINS: # claimed skins come first
		if not profile.owned_skins.has(k.id) or k.weapon < 0:
			continue
		var equipped: bool = profile.equipped_skins.get(str(k.weapon), "") == k.id
		var kcard := PanelContainer.new()
		kcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kcard.add_theme_stylebox_override("panel", _style(Color("#12304a"), Color("#bfe6fb")))
		grid.add_child(kcard)
		var krow := HBoxContainer.new()
		krow.add_theme_constant_override("separation", 12)
		kcard.add_child(krow)
		var kpic := TextureRect.new()
		kpic.texture = Art.skin_big(k.weapon, int(k.get("v", 0)))
		kpic.custom_minimum_size = Vector2(130, 70)
		kpic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		kpic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		krow.add_child(kpic)
		var kcol := VBoxContainer.new()
		kcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		krow.add_child(kcol)
		_label(kcol, k.name + ("   [EQUIPPED]" if equipped else ""), 18, Color("#bfe6fb"), false)
		var kinfo := _label(kcol, "SKIN  •  +%d%% fire rate  •  +%d%% damage  •  -%d%% reload" % [roundi((k.rate - 1.0) * 100.0), roundi((k.damage - 1.0) * 100.0), roundi((1.0 - k.reload) * 100.0)], 13, Color("#dbe4f2"), false)
		kinfo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_button(kcol, "VIEW SKIN", show_skin.bind(k, back), 40, Color("#4aa3d8"))
	for i in range(Data.WEAPONS.size()):
		var w: Dictionary = Data.WEAPONS[i]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _style(Color("#172235"), w.color))
		grid.add_child(card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)
		var pic := TextureRect.new()
		pic.texture = Art.gun_texture(i)
		pic.custom_minimum_size = Vector2(130, 70)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(pic)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		_label(col, w.name, 20, w.color, false)
		var info: String
		if w.get("stream", 0) > 0:
			info = "%s beam  •  %d rounds  •  reload %.1fs" % ["Flame" if w.stream == 1 else "Laser", w.mag, w.reload]
		else:
			var shots := ("%d x %d dmg" % [w.pellets, int(w.damage)]) if w.pellets > 1 else ("%d dmg" % int(w.damage))
			info = "%s  •  %.1f shots/s\n%d rounds  •  reload %.1fs" % [shots, 1.0 / w.delay, w.mag, w.reload]
		var l := _label(col, info, 13, Color("#dbe4f2"), false)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		for k: Dictionary in Data.SKINS: # tap the gun to see the skins you own for it
			if k.weapon == i and profile.owned_skins.has(k.id):
				_button(col, "SKINS  (1)", show_skin.bind(k, back), 40, Color("#4aa3d8"))
	_weapons_extra(grid)
	_scroll_friendly(grid)
	_button(root, "BACK", back, 48)
	back_action = back

## Melee weapons and every kind of grenade, after the guns.
const NADE_INFO := [
	{"type": 0, "name": "FRAG GRENADE", "info": "Explodes after 1.7 s. 95 damage in a blast, burns grass.", "color": Color("#6bbf4a")},
	{"type": 1, "name": "SMOKE GRENADE", "info": "A thick cloud that hides everyone inside it.", "color": Color("#c9d1d8")},
	{"type": 2, "name": "BLACK HOLE", "info": "Pulls everything nearby into a swirling hole.", "color": Color("#a45cff")},
	{"type": 3, "name": "SENSOR GRENADE", "info": "Sticks to a surface and shows enemies near it.", "color": Color("#ff5a5a")},
	{"type": 4, "name": "WEB BOMB", "info": "Bursts into sticky webs that slow whoever touches them.", "color": Color("#e8ecf2")},
	{"type": 5, "name": "SPIDER BOMB", "info": "Sticks, then spiders attack nearby enemies.", "color": Color("#b78cff")},
	{"type": 6, "name": "ICE GRENADE", "info": "Not thrown: an ice wall rises in front of you to block shots.", "color": Color("#aee6ff")},
]

func _weapons_extra(grid: GridContainer) -> void:
	_section_head(grid, "MELEE  •  %d" % Data.MELEE.size())
	for i in range(Data.MELEE.size()):
		var m: Dictionary = Data.MELEE[i]
		_info_card(grid, Art.fist_icon() if i == 0 else Art.melee_texture(i), m.name, Color("#e8b84a"), "%d dmg  •  reach %d m  •  %.1f hits/s" % [int(m.damage), int(float(m.reach) / Data.METER), 1.0 / float(m.delay)] + ("\nAlways with you. Pick up a bat, sword or katana on the map." if i == 0 else ""))
	_section_head(grid, "GRENADES  •  %d" % NADE_INFO.size())
	for n: Dictionary in NADE_INFO:
		_info_card(grid, Art.nade_texture(int(n.type)), n.name, n.color, n.info)

func _section_head(grid: GridContainer, text: String) -> void:
	if grid.get_child_count() % grid.columns != 0:
		grid.add_child(Control.new())
	_label(grid, text, 26, Color("#ffd23f"), false)
	grid.add_child(Control.new())

func _info_card(grid: GridContainer, tex: Texture2D, title: String, color: Color, info: String) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _style(Color("#172235"), color))
	grid.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var pic := TextureRect.new()
	pic.texture = tex
	pic.custom_minimum_size = Vector2(130, 70)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(pic)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	_label(col, title, 20, color, false)
	var l := _label(col, info, 13, Color("#dbe4f2"), false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

## A big icy stage that shows a weapon skin, like the gun preview in Free Fire.
class SkinStage extends Control:
	var texture: Texture2D
	func _process(_delta: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var t := Time.get_ticks_msec() * 0.001
		var w := size.x
		var h := size.y
		for i in range(10):
			draw_rect(Rect2(0, h * i / 10.0, w, h / 10.0 + 1.0), Color("#0f2d4d").lerp(Color("#3f8fc4"), float(i) / 9.0))
		draw_circle(Vector2(w * 0.5, h * 0.5), minf(w, h) * 0.42, Color(0.7, 0.92, 1.0, 0.14))
		for i in range(40):
			var fx := fposmod(float(i) * 83.0 + sin(t * 0.7 + i) * 16.0, maxf(w, 1.0))
			var fy := fposmod(t * (24.0 + (i % 5) * 8.0) + float(i) * 47.0, maxf(h, 1.0))
			draw_circle(Vector2(fx, fy), 1.4 + float(i % 3) * 0.8, Color(1, 1, 1, 0.85))
		if texture != null:
			var gw := minf(w * 0.8, 440.0)
			var gh := gw * 26.0 / 60.0
			var bob := sin(t * 1.6) * 6.0
			draw_texture_rect(texture, Rect2(w * 0.5 - gw * 0.5, h * 0.5 - gh * 0.5 + bob, gw, gh), false)
			var sp := fposmod(t * 0.7, 1.0)
			draw_circle(Vector2(w * 0.5 - gw * 0.4 + gw * 0.8 * sp, h * 0.5 - gh * 0.25 + bob), 3.0 + sin(sp * PI) * 3.0, Color(1, 1, 1, sin(sp * PI)))

## One weapon skin: big preview, its power and an equip button.
func show_skin(skin: Dictionary, back: Callable) -> void:
	var root := _new_screen("skin")
	var weapon_name: String = Data.WEAPONS[skin.weapon].name
	_label(root, skin.name, 32, Color("#bfe6fb"))
	_label(root, "%s skin" % weapon_name, 15, Color("#9fb3c8"))
	var body := _row(root)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stage := SkinStage.new()
	stage.texture = Art.skin_big(skin.weapon, int(skin.get("v", 0)))
	stage.custom_minimum_size = Vector2(420, 220)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.clip_contents = true
	body.add_child(stage)
	var side := _column(body)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var base: Dictionary = Data.WEAPONS[skin.weapon]
	_label(side, "SKIN POWER", 18, Color("#ffd23f"))
	var stats := _label(side, "Rate of fire  +%d%%\n   %.1f  >  %.1f shots/s\nDamage  +%d%%\n   %.1f  >  %.1f\nReload time  -%d%%\n   %.2f  >  %.2f s" % [roundi((skin.rate - 1.0) * 100.0), 1.0 / base.delay, skin.rate / base.delay, roundi((skin.damage - 1.0) * 100.0), base.damage, base.damage * skin.damage, roundi((1.0 - skin.reload) * 100.0), base.reload, base.reload * skin.reload], 17, Color("#e8f6ff"), false)
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var note := _label(side, "Works in every mode, online too.", 13, Color("#9fb3c8"), false)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var key := str(skin.weapon)
	var on: bool = profile.equipped_skins.get(key, "") == skin.id
	_button(side, "EQUIPPED  -  TAP TO REMOVE" if on else "EQUIP", func():
		if on:
			profile.equipped_skins.erase(key)
		else:
			profile.equipped_skins[key] = skin.id
		_save_profile()
		apply_settings()
		show_skin(skin, back)
	, 60, Color("#4cae6a") if on else Color("#e0a82c"))
	_button(root, "BACK", show_weapons.bind(back), 52)
	back_action = show_weapons.bind(back)

# ---------------------------------------------------------------- starting matches

## Your look as others see it: your own look, with the Arctic Blue bundle over it when you wear it.
func my_look() -> Dictionary:
	var look: Dictionary = profile.look.duplicate()
	look.bundle = 0
	if profile.owned_bundles.has(profile.bundle_on) and Data.BUNDLES.has(profile.bundle_on):
		look.bundle = int(Data.BUNDLES[profile.bundle_on].code)
	look.jetfx = 1 if profile.owned_jetfx and profile.jetfx_on else 0
	return Wardrobe.clean(look)

func _entry(id: int, info: Dictionary, team: int) -> Dictionary:
	return {"id": id, "name": info.name, "team": team, "hero": info.hero, "look": my_look() if info.has("equipped_skins") else info.look, "skins": _my_skins() if info.has("equipped_skins") else info.get("skins", {}), "bot": false}

## Adds bots until there are `total` soldiers, balancing the two teams.
func _add_bots(roster: Array, total: int, royale := false) -> void:
	var used: Array = roster.map(func(e): return e.name.to_lower())
	var names: Array = (Data.BOT_NAMES + Data.EXTRA_BOT_NAMES).filter(func(n: String): return not used.has(n.to_lower()))
	names.shuffle()
	var id := -1
	while roster.size() < total:
		var blue := roster.filter(func(e): return e.team == 0).size()
		roster.append({"id": id, "name": names[(-id - 1) % names.size()], "team": 0 if blue * 2 <= roster.size() else 1, "hero": randi() % Data.HEROES.size(), "look": Wardrobe.random_look(), "bot": true, "tier": randi() % Data.ROYALE_TIERS.size() if royale else -1})
		id -= 1

## Quick play mode picked on the home screen: 0 deathmatch, 1 teams, 2 capture the flag.
func _quick_mode() -> int:
	return [Data.DEATHMATCH, Data.TEAM, Data.CTF][clampi(int(profile.mode), 0, 2)]

func start_solo(mode: int) -> void:
	_leave_network("", false)
	var roster: Array = [_entry(1, profile, 0)]
	if mode != Data.SURVIVAL:
		_add_bots(roster, 6)
	_begin({"mode": mode, "map": _real_map(profile.map), "difficulty": profile.difficulty, "online": false, "my_id": 1, "roster": roster})

## Offline battle royale: you and 29 bots of mixed difficulty on the Bermuda Triangle.
## Battle royale map choice: Bermuda Triangle or New York.
func show_br_maps() -> void:
	var root := _new_screen("br_maps")
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	_label(root, "BATTLE ROYALE  •  CHOOSE A MAP", 30, Color("#ffd76a"))
	var row := _row(root)
	for entry in [[Data.ROYALE_MAP, "1.  BERMUDA TRIANGLE", "A jungle island: beaches, a clock tower, a factory, a snowy peak and a bunker.", Color("#3fa7d6")], [Data.NYC_MAP, "2.  NEW YORK", "A huge city twice as wide: Avengers Tower, the Statue of Liberty, a hot-air balloon and mystery drones.", Color("#c79a3c")]]:
		var col := _column(row)
		_button(col, entry[1], show_br_teams.bind(entry[0]), 80, entry[3])
		var note := _label(col, entry[2], 14, Color("#dbe3ee"))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(root, "BACK", show_home)

## Second step of Battle Royale: play alone, as a duo or as a squad of four (teammates are bots).
func show_br_teams(map: int) -> void:
	var root := _new_screen("br_teams")
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	_label(root, "BATTLE ROYALE  •  CHOOSE YOUR TEAM", 30, Color("#ffd76a"))
	var row := _row(root)
	for entry in [[1, "SOLO", "Every fighter for themselves. Last one standing wins.", Color("#3fa7d6")], [2, "DUO", "You and one teammate against everyone. Last team standing wins.", Color("#4cae6b")], [4, "SQUAD", "You and three teammates (blue). Last squad standing wins.", Color("#c79a3c")]]:
		var col := _column(row)
		_button(col, entry[1], start_solo_royale.bind(map, entry[0]), 80, entry[3])
		var note := _label(col, entry[2], 14, Color("#dbe3ee"))
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button(root, "BACK", show_br_maps)
	back_action = show_br_maps

func start_solo_royale(map: int = Data.ROYALE_MAP, squad: int = -1) -> void:
	last_br_map = map
	if squad > 0:
		last_br_squad = squad
	_leave_network("", false)
	var roster: Array = [_entry(1, profile, 0)]
	_add_bots(roster, Data.ROYALE_PLAYERS, true)
	if last_br_squad > 1:
		for i in range(roster.size()):
			roster[i].team = i / last_br_squad
	_begin({"mode": Data.ROYALE, "squad": last_br_squad if last_br_squad > 1 else 1, "map": map, "difficulty": profile.difficulty, "online": false, "my_id": 1, "roster": roster})

var _starting := false
var _warm: Array = []

## Gets the art the first frame of a match needs ready while the lobby is idle, so
## the match starts without a long freeze on a phone.
func _queue_warmup() -> void:
	if not _warm.is_empty() or DisplayServer.get_name() == "headless":
		return
	_warm = [Art.puff, Art.pack, Art.fist_icon, Art.medkit, Art.grenade_texture, Art.cat_head, Art.gaba_head, Art.rish_head]
	for w in range(Data.WEAPONS.size()):
		_warm.append(Art.gun_texture.bind(w))
	for t in range(8):
		_warm.append(Art.nade_texture.bind(t))
	for i in range(1, 4):
		_warm.append(Art.melee_texture.bind(i))
	for k: Dictionary in Data.SKINS:
		if k.weapon >= 0:
			_warm.append(Art.skin_texture.bind(int(k.weapon), int(k.get("v", 0))))

func _warm_step() -> void:
	var t0 := Time.get_ticks_usec()
	while not _warm.is_empty() and Time.get_ticks_usec() - t0 < 4000:
		var c: Callable = _warm.pop_front()
		c.call()

func _begin(cfg: Dictionary) -> void:
	if _starting:
		return
	if screen != null:
		ui.remove_child(screen)
		screen.queue_free()
		screen = null
	screen_name = ""
	back_action = Callable()
	if DisplayServer.get_name() != "headless":
		# Show LOADING straight away so the tap is answered, then do the heavy start.
		_starting = true
		var veil := ColorRect.new()
		veil.color = Color(0.02, 0.04, 0.09, 0.96)
		veil.set_anchors_preset(Control.PRESET_FULL_RECT)
		var lbl := Label.new()
		lbl.text = "LOADING MATCH..."
		lbl.add_theme_font_size_override("font_size", 34)
		lbl.add_theme_color_override("font_color", Color("#ffd23f"))
		lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		veil.add_child(lbl)
		ui.add_child(veil)
		await get_tree().process_frame
		await get_tree().process_frame
		veil.queue_free()
		_starting = false
	hud.reset()
	hud.visible = true
	game.chat_enabled = chat_allowed()
	close_match_chat()
	if cfg.get("story", {}).is_empty() == false and story_data.has("music"):
		sfx.story_stream = Story.music(story_data) # this chapter has its own soundtrack, fights included
		sfx.play_music("story")
	else:
		sfx.play_music("battle")
	game.start(cfg)

func _end_game() -> void:
	game.stop()
	hud.visible = false

func _back_to_home() -> void:
	_end_game()
	_leave_network("", false)
	show_home()

func _toggle_pause() -> void:
	if not game.running or game.over:
		return
	game.paused = not game.paused
	hud.reset()
	if not game.paused:
		ui.remove_child(screen)
		screen.queue_free()
		screen = null
		screen_name = ""
		back_action = Callable()
		return
	_show_pause()

func _show_pause() -> void:
	var root := _new_screen("pause", true)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	_label(root, "PAUSED" if not online else "MENU  (the match keeps running)", 36)
	_button(root, "RESUME", _toggle_pause, 64)
	_button(root, "SETTINGS", Screens.settings.bind(self, _show_pause), 64)
	_button(root, "LEAVE MATCH", _back_to_home, 64, Color("#a8484a"))

func _on_match_ended(result: Dictionary) -> void:
	close_match_chat()
	_event_note = ""
	if result.mode == Data.SURVIVAL and result.get("story", {}).is_empty() and not profile.event_wave_claimed and profile.event_wave < Data.WAVE_KILLS and int(result.kills) > 0:
		profile.event_wave = mini(Data.WAVE_KILLS, profile.event_wave + int(result.kills))
		_event_note = "HAI! EVENT: %d / %d survival kills" % [profile.event_wave, Data.WAVE_KILLS]
		if profile.event_wave >= Data.WAVE_KILLS:
			_event_note += "  -  reward ready in EVENTS!"
	if result.mode == Data.ROYALE and not online and game.map_index == Data.NYC_MAP and not profile.event_winter_claimed and profile.event_winter < Data.WINTER_MATCHES:
		profile.event_winter += 1
		_event_note = "WINTER LAND EVENT: %d / %d matches" % [profile.event_winter, Data.WINTER_MATCHES]
		if profile.event_winter >= Data.WINTER_MATCHES:
			_event_note += "  -  reward ready in EVENTS!"
	_award(result)
	profile.matches += 1
	profile.kills += int(result.kills)
	profile.xp += result.kills * 10
	if result.mode == Data.ROYALE:
		profile.xp += maxi(0, 31 - result.place) * 3
	if result.mode == Data.SURVIVAL and result.get("story", {}).is_empty():
		profile.xp += result.wave * 15
		profile.best_wave = maxi(profile.best_wave, result.wave)
	_save_profile()
	game.paused = false
	hud.visible = false
	if result.get("story_win", false):
		if story_pos < story_data.get("sequence", []).size() and story_data.sequence[story_pos].has("fight"):
			story_pos += 1
			_story_step()
			return
	_results_screen(result)

var _award_note := ""

## Coins and rank XP for a finished match.
func _award(result: Dictionary) -> void:
	var coins := Data.COINS_GAME
	var title := str(result.title)
	var won: bool = title.contains("CHAMPION") or result.get("story_win", false)
	if title.ends_with("WINS"):
		if result.mode == Data.TEAM or result.mode == Data.CTF:
			won = title.begins_with("BLUE")
		else:
			won = title.begins_with(profile.name.to_upper())
	if result.mode == Data.ROYALE and title.contains("CHAMPION"):
		coins = Data.COINS_BR_WIN
	var xp := 20 + 8 * int(result.kills) + (40 if won else 0)
	if result.mode == Data.ROYALE:
		xp += maxi(0, 31 - int(result.place)) * 2
	if result.mode == Data.SURVIVAL:
		xp += int(result.wave) * 10
	var before := Data.rank_of(int(profile.rxp))
	profile.coins += coins
	profile.rxp += xp
	var after := Data.rank_of(int(profile.rxp))
	_award_note = "+%d COINS   •   +%d RANK XP" % [coins, xp]
	if result.mode == Data.ROYALE:
		_award_note += "\n" + Lucky.on_royale_end(self, title.contains("CHAMPION"))
	if after > before:
		_award_note += "\nPROMOTED TO %s!" % Data.RANKS[after].name

func _results_screen(result: Dictionary) -> void:
	var root := _new_screen("results", true)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	_label(root, result.title, 40, Color("#ffd76a"))
	if result.get("story_win", false):
		var done_note := _label(root, str(result.story.get("complete_text", "")), 18, Color("#dbe3ee"))
		done_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	elif result.mode == Data.SURVIVAL and not result.get("story", {}).is_empty():
		_label(root, "The fortress holds. Try again.", 18)
	elif result.mode == Data.SURVIVAL:
		_label(root, "Best wave: %d" % profile.best_wave, 20)
	elif result.mode == Data.TEAM or result.mode == Data.CTF:
		_label(root, "BLUE %d  -  %d RED" % [result.teams[0], result.teams[1]], 22)
	if _event_note != "":
		_label(root, _event_note, 18, Color("#9fe0ff"))
	if _award_note != "":
		_label(root, _award_note, 18, Color("#ffd23f"))
	for r in result.rows:
		if result.mode == Data.ROYALE:
			_label(root, "#%d   %s     %d kills" % [r.place, r.name, r.kills], 18, Color("#8fe0ff") if r.me else Color("#dbe3ee"))
			continue
		var team_tag := ("[BLUE] " if r.team == 0 else "[RED] ") if result.mode == Data.TEAM or result.mode == Data.CTF else ""
		_label(root, "%s%s     %d kills     %d deaths" % [team_tag, r.name, r.kills, r.deaths], 18, Color("#8fe0ff") if r.me else Color("#dbe3ee"))
	var row := _row(root)
	if online:
		if public:
			pass # public matches end here: just the main menu button below
		elif hosting:
			_button(row, "BACK TO LOBBY", _host_return_to_lobby, 60)
		else:
			_label(root, "Waiting for the host...", 16)
	else:
		_button(row, "PLAY AGAIN", func():
			var mode: int = result.mode
			_end_game()
			if not result.get("story", {}).is_empty():
				_story_step_again()
			elif mode == Data.ROYALE:
				start_solo_royale(last_br_map)
			else:
				start_solo(mode)
		, 60, Color("#c79a3c"))
	_button(row, "MAIN MENU", _back_to_home, 60)

# ---------------------------------------------------------------- LAN lobby

func show_lobby() -> void:
	var root := _new_screen("lobby")
	_label(root, "LAN BATTLE ROOM  •  SAME WI-FI OR HOTSPOT  •  8 PLAYERS", 26, Color("#ffd76a"))
	_status_label = _label(root, status, 16, Color("#9fd0ff"))
	if not online:
		var address := LineEdit.new()
		address.placeholder_text = "Host's IP address, for example 192.168.1.5"
		address.text = last_address
		address.custom_minimum_size = Vector2(0, 52)
		address.alignment = HORIZONTAL_ALIGNMENT_CENTER
		address.text_changed.connect(func(t: String): last_address = t)
		root.add_child(address)
		var row := _row(root)
		_button(row, "HOST A ROOM", host_game, 64, Color("#c79a3c"))
		_button(row, "JOIN", func(): join_game(last_address), 64)
		_button(root, "BACK", _back_to_home)
		return
	var me_row := _row(root)
	var field := _name_field(me_row, func(): _change_me("name", profile.name))
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(me_row, "HERO: " + Data.HEROES[profile.hero].name, show_heroes.bind(func():
		show_lobby()
		_change_me("hero", profile.hero)
	), 50, Data.HEROES[profile.hero].color)
	var back := func():
		show_lobby()
		_change_me("look", profile.look)
	_button(me_row, "AVATAR", Screens.wardrobe.bind(self, back), 50, Color("#b06ad9"))
	_button(me_row, "VAULT", Screens.vault.bind(self, back), 50, Color("#d9a441"))
	_button(me_row, "SETTINGS", Screens.settings.bind(self, show_lobby), 50)
	var middle := _row(root)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_roster_box = _row(middle)
	_roster_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster_box.size_flags_stretch_ratio = 2.0
	var fpanel := PanelContainer.new()
	fpanel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fpanel.add_theme_stylebox_override("panel", _style(Color("#0f1a2c"), Color("#2c456b")))
	middle.add_child(fpanel)
	var fcol := VBoxContainer.new()
	fpanel.add_child(fcol)
	_label(fcol, "FRIENDS", 18, Color("#ffd23f"))
	_friend_note = _label(fcol, "", 12, Color("#9fd0ff"))
	var fscroll := ScrollContainer.new()
	fscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fcol.add_child(fscroll)
	_friend_box = VBoxContainer.new()
	_friend_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_friend_box.add_theme_constant_override("separation", 6)
	fscroll.add_child(_friend_box)
	_scroll_friendly(_friend_box)
	_chat_panel(root)
	var controls := _row(root)
	_button(controls, "READY / NOT READY", func(): _change_me("ready"))
	_button(controls, "SWITCH TEAM", func(): _change_me("team"))
	if hosting:
		var opts := _row(root)
		_cycle(opts, "MODE", "lan_mode", ["DEATHMATCH", "TEAMS", "BATTLE ROYALE"])
		_cycle(opts, "MAP", "map", _map_names())
		var bots := _button(opts, "FILL BOTS: " + ("ON" if fill_bots else "OFF"), func(): pass)
		bots.pressed.connect(func():
			fill_bots = not fill_bots
			bots.text = "FILL BOTS: " + ("ON" if fill_bots else "OFF")
		)
	var last := _row(root)
	if hosting:
		_button(last, "START MATCH", start_online_match, 60, Color("#c79a3c"))
	_button(last, "FRIENDS / INVITE", Social.friends_screen.bind(self, show_lobby), 60, Color("#4cae6a"))
	_button(last, "LEAVE ROOM", _leave_network.bind("Left the room."), 60, Color("#a8484a"))
	_refresh_roster()

var _friend_box: VBoxContainer
var _friend_note: Label

func _refresh_roster() -> void:
	if _roster_box == null or not is_instance_valid(_roster_box):
		return
	if _friend_box != null and is_instance_valid(_friend_box):
		Social.fill_friends(self, _friend_box, _friend_note, show_lobby, true)
	for child in _roster_box.get_children():
		_roster_box.remove_child(child)
		child.queue_free()
	var my_id := multiplayer.get_unique_id()
	for team in range(2):
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", _style(Color("#101d31") if team == 0 else Color("#291719"), Color("#287bbd") if team == 0 else Color("#b74747")))
		_roster_box.add_child(panel)
		var col := _column(panel)
		var members: Array = lobby.keys().filter(func(id): return lobby[id].team == team)
		_label(col, "%s TEAM  %d" % [["BLUE", "RED"][team], members.size()], 20)
		for id in members:
			var info: Dictionary = lobby[id]
			var tags := (" (host)" if id == 1 else "") + (" (you)" if id == my_id else "")
			var pid := str(info.get("pid", ""))
			Social.note_seen(self, pid, info.name, {"rxp": info.get("rxp", 0), "hero": info.hero, "look": info.look})
			var line := _row(col)
			var txt := _label(line, "%s%s  [%s]  -  %s%s" % [info.name, tags, Data.HEROES[info.hero].name, "READY" if info.ready else "waiting", "  ★" if Social.is_friend(self, pid) else ""], 17, Color("#74e3a3") if info.ready else Color("#d8b169"), false)
			txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var view := _button(line, "VIEW", Social.inspect_screen.bind(self, {"name": info.name, "pid": pid, "rxp": info.get("rxp", 0), "hero": info.hero, "look": info.look}, show_lobby), 34, Color("#3a5172"))
			view.size_flags_horizontal = Control.SIZE_SHRINK_END
			if pid != "" and pid != profile.pid and not Social.is_friend(self, pid):
				var add := _button(line, "+ FRIEND", func(): pass, 34, Color("#4cae6a"))
				add.size_flags_horizontal = Control.SIZE_SHRINK_END
				add.pressed.connect(func():
					Social.add_friend(self, pid, info.name)
					_refresh_roster()
				)

func _set_status(text: String) -> void:
	status = text
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = text

## The weapon skins this player has equipped and owns: weapon index (text) -> skin id.
func _my_skins() -> Dictionary:
	var out := {}
	for k: Dictionary in Data.SKINS:
		if profile.owned_skins.has(k.id) and profile.equipped_skins.get(str(k.weapon), "") == k.id:
			out[str(k.weapon)] = k.id
	if profile.hero == Data.GABA and int(profile.get("gaba_level", 0)) > 0:
		out["lvl"] = clampi(int(profile.gaba_level), 1, Data.GABA_LEVELS.size())
	return out

## Keeps only real skins, each on its own weapon (the host does not trust what a player sends).
func _clean_skins(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for k: Dictionary in Data.SKINS:
			if raw.get(str(k.weapon), "") == k.id:
				out[str(k.weapon)] = k.id
		if raw.has("lvl"):
			out["lvl"] = clampi(int(raw.lvl), 1, Data.GABA_LEVELS.size())
	return out

func _my_info() -> Dictionary:
	return {"name": profile.name, "team": 0, "ready": false, "hero": profile.hero, "look": my_look(), "skins": _my_skins(), "pid": profile.pid, "rxp": int(profile.rxp)}

func local_addresses() -> String:
	var found: Array = Array(IP.get_local_addresses()).filter(func(a: String): return a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."))
	return ", ".join(found) if not found.is_empty() else "not found (check Wi-Fi settings)"

func host_game(port := PORT) -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		_set_status("Could not host: " + error_string(err))
		return
	multiplayer.multiplayer_peer = peer
	online = true
	hosting = true
	lobby = {1: _my_info()}
	status = "Friends join with this IP: " + local_addresses()
	show_lobby()

func join_game(address: String, port := PORT) -> void:
	address = address.strip_edges()
	if address.is_empty():
		_set_status("Enter the host's IP address first.")
		return
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		_set_status("Could not join: " + error_string(err))
		return
	multiplayer.multiplayer_peer = peer
	online = true
	hosting = false
	lobby = {}
	status = "Connecting to %s..." % address
	show_lobby()

func _leave_network(message := "", redraw := true) -> void:
	var was_public := public
	public = false
	if online and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	# Godot's offline peer, never null, so multiplayer calls stay valid.
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	hosting = false
	lobby = {}
	chat_log = []
	game.chat_log = chat_log
	close_match_chat()
	status = message
	if redraw:
		if was_public:
			show_online()
		else:
			show_lobby()

func _on_host_lost() -> void:
	_end_game()
	_leave_network("The host disconnected.")

# ---------------------------------------------------------------- LAN chat

var chat_log: Array = []
var _chat_label: Label
var _chat_bar: Chat.Bar
var _chat_last := {} # peer id -> last message time (the host limits how fast anyone can talk)

func chat_allowed() -> bool:
	return online and not public and not server_mode

func chat_send(text: String) -> void:
	var t := Chat.clean(text)
	if t == "" or not chat_allowed():
		return
	if hosting:
		_host_chat(1, t)
	else:
		net_chat.rpc_id(1, t)

func _host_chat(id: int, t: String) -> void:
	var now := Time.get_ticks_msec()
	if t == "" or now - int(_chat_last.get(id, -10000)) < 600 or not lobby.has(id):
		return
	_chat_last[id] = now
	net_chat_msg.rpc(str(lobby[id].name), int(lobby[id].team), t)

@rpc("any_peer", "call_remote", "reliable")
func net_chat(text: Variant) -> void:
	if hosting and chat_allowed():
		_host_chat(multiplayer.get_remote_sender_id(), Chat.clean(text))

@rpc("authority", "call_local", "reliable")
func net_chat_msg(who: Variant, team: Variant, text: Variant) -> void:
	var t := Chat.clean(text)
	if t == "" or typeof(who) != TYPE_STRING:
		return
	Chat.add(chat_log, str(who), int(team) if typeof(team) == TYPE_INT else 0, t)
	game.chat_log = chat_log
	_refresh_chat()

func _refresh_chat() -> void:
	if _chat_label != null and is_instance_valid(_chat_label):
		var lines: Array[String] = []
		for e: Dictionary in chat_log.slice(maxi(0, chat_log.size() - 3)):
			lines.append(Chat.line(e))
		_chat_label.text = "\n".join(lines) if not lines.is_empty() else "No messages yet."

## The chat box in the LAN room.
func _chat_panel(parent: Node) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(Color("#0f1a2c"), Color("#2c456b")))
	parent.add_child(panel)
	var col := VBoxContainer.new()
	panel.add_child(col)
	_chat_label = _label(col, "", 14, Color("#dbe8ff"), false)
	_chat_label.custom_minimum_size = Vector2(0, 54)
	_chat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chat_label.clip_text = true
	var bar := Chat.Bar.new()
	bar.closed.connect(func(): bar.edit.release_focus())
	bar.sent.connect(chat_send)
	col.add_child(bar)
	_refresh_chat()

## The in-match chat box (the CHAT button on the HUD opens it).
func open_match_chat() -> void:
	if _chat_bar != null and is_instance_valid(_chat_bar) or not chat_allowed():
		return
	_chat_bar = Chat.Bar.new()
	_chat_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_chat_bar.offset_left = 120
	_chat_bar.offset_right = -120
	_chat_bar.offset_top = -64
	_chat_bar.offset_bottom = -8
	_chat_bar.add_theme_stylebox_override("panel", _style(Color("#0f1a2c"), Color("#4a78b8")))
	ui.add_child(_chat_bar)
	game.chat_open = true
	_chat_bar.closed.connect(close_match_chat)
	_chat_bar.sent.connect(func(t: String):
		chat_send(t)
		close_match_chat()
	)
	_chat_bar.edit.grab_focus()

func close_match_chat() -> void:
	game.chat_open = false
	if _chat_bar != null and is_instance_valid(_chat_bar):
		_chat_bar.queue_free()
	_chat_bar = null

func _on_peer_connected(_id: int) -> void:
	pass # the newcomer introduces itself with net_hello

func _on_peer_disconnected(id: int) -> void:
	if not hosting:
		return
	lobby.erase(id)
	if game.running:
		game.remove_peer(id)
	_push_lobby()

func _on_connected() -> void:
	if public:
		_set_status("Connected. The match starts in a moment...")
		net_hello.rpc_id(1, _my_info(), VERSION)
		return
	_set_status("Connected. Press READY when you are set.")
	net_hello.rpc_id(1, _my_info(), VERSION)

@rpc("any_peer", "call_remote", "reliable")
func net_hello(info: Dictionary, version: String) -> void:
	if not hosting:
		return
	var id := multiplayer.get_remote_sender_id()
	if version != VERSION or game.running or (server_mode and lobby.size() >= int(srv.get("cap", 7))):
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	var blue := lobby.values().filter(func(e): return e.team == 0).size()
	lobby[id] = {
		"name": unique_name(str(info.get("name", "Soldier")), id),
		"team": 0 if blue * 2 <= lobby.size() else 1,
		"ready": false,
		"hero": clampi(int(info.get("hero", 0)), 0, Data.HEROES.size() - 1),
		"look": Wardrobe.clean(info.get("look")),
		"skins": _clean_skins(info.get("skins")),
		"pid": Social.clean_pid(info.get("pid", "")),
		"rxp": clampi(int(info.get("rxp", 0)), 0, 200000),
	}
	_push_lobby()

func _change_me(field: String, value: Variant = null) -> void:
	if not online:
		return
	if hosting:
		_apply_change(1, field, value)
	elif multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		net_change.rpc_id(1, field, value)

@rpc("any_peer", "call_remote", "reliable")
func net_change(field: String, value: Variant) -> void:
	if hosting:
		_apply_change(multiplayer.get_remote_sender_id(), field, value)

func _apply_change(id: int, field: String, value: Variant) -> void:
	if not lobby.has(id) or game.running:
		return
	match field:
		"ready": lobby[id].ready = not lobby[id].ready
		"team": lobby[id].team = 1 - lobby[id].team
		"name": lobby[id].name = unique_name(str(value), id)
		"hero": lobby[id].hero = clampi(int(value), 0, Data.HEROES.size() - 1)
		"look": lobby[id].look = Wardrobe.clean(value)
	_push_lobby()

func _push_lobby() -> void:
	net_lobby.rpc(lobby)
	_refresh_roster()

@rpc("authority", "call_remote", "reliable")
func net_lobby(snapshot: Dictionary) -> void:
	lobby = snapshot
	_refresh_roster()

func start_online_match() -> void:
	if not hosting:
		return
	for info in lobby.values():
		if not info.ready:
			_set_status("Everyone (including you) must press READY first.")
			return
	var roster: Array = []
	for id in lobby:
		roster.append(_entry(id, lobby[id], lobby[id].team))
	var royale: bool = profile.lan_mode == 2
	if royale:
		_add_bots(roster, maxi(Data.ROYALE_PLAYERS, roster.size()), true)
	elif fill_bots:
		_add_bots(roster, maxi(6, roster.size()))
	var cfg := {"mode": profile.mode, "map": (_real_map(profile.map) if _real_map(profile.map) < Data.ROYALE_MAP else 0), "difficulty": profile.difficulty, "online": true, "roster": roster}
	if profile.lan_mode == 1:
		cfg.mode = Data.TEAM
	elif profile.lan_mode == 0:
		cfg.mode = Data.DEATHMATCH
	if royale:
		cfg.mode = Data.ROYALE
		cfg.map = Data.ROYALE_MAP
	for id in multiplayer.get_peers():
		if lobby.has(id):
			net_begin.rpc_id(id, cfg)
	cfg["my_id"] = 1
	_begin(cfg)

@rpc("authority", "call_remote", "reliable")
func net_begin(cfg: Dictionary) -> void:
	cfg["my_id"] = multiplayer.get_unique_id()
	_begin(cfg)

func _host_return_to_lobby() -> void:
	for id in lobby:
		lobby[id].ready = false
	net_return.rpc()
	net_return()
	_push_lobby()

@rpc("authority", "call_remote", "reliable")
func net_return() -> void:
	_end_game()
	show_lobby()


# ---------------------------------------------------------------- public online play

const MODES_ONLINE := [
	{"key": "br", "name": "BATTLE ROYALE", "desc": "30 fighters on the Bermuda Triangle. Searching takes 30 s, then bots fill the empty slots.", "color": Color("#3fa7d6")},
	{"key": "team", "name": "TEAM DEATH MATCH", "desc": "Blue against Red. Searching takes 30 s, bots fill to 4 v 4.", "color": Color("#c79a3c")},
	{"key": "solo", "name": "SOLO PLAY", "desc": "Free for all, first to the kill limit. Searching takes 30 s, bots fill to 8.", "color": Color("#b06ad9")},
]

func _server_url() -> String:
	var u: String = str(profile.server).strip_edges()
	if u.is_empty():
		u = Data.ONLINE_SERVER
	if u.is_empty():
		return ""
	if not u.begins_with("http"):
		u = "http://" + u
	return u.trim_suffix("/")

func _server_host(url: String) -> String:
	var h := url.replace("http://", "").replace("https://", "")
	h = h.split("/")[0]
	return h.split(":")[0]

func show_online() -> void:
	_mm = {}
	var root := _new_screen("online")
	_label(root, "ONLINE PLAY", 40, Color("#ffd23f"))
	_label(root, "Play against real people, any time. Pick a mode and the game searches for other players.", 15)
	_status_label = _label(root, status, 16, Color("#ffb36d"))
	for m in MODES_ONLINE:
		var key: String = m.key
		_button(root, m.name, _mm_begin.bind(key), 74, m.color)
		var d := _label(root, m.desc, 13, Color("#c8d2e4"))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(root, "SERVER ADDRESS (host:port of the matchmaking server)", 12, Color("#ffd23f"))
	var field := LineEdit.new()
	field.placeholder_text = "for example 203.0.113.7:8080"
	field.text = str(profile.server)
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.custom_minimum_size = Vector2(0, 44)
	field.text_changed.connect(func(t: String):
		profile.server = t.strip_edges()
		_save_profile())
	root.add_child(field)
	_button(root, "BACK", _back_to_home, 52)

func _mm_begin(mode_key: String) -> void:
	var url := _server_url()
	if url.is_empty():
		status = "Type the server address below first."
		show_online()
		return
	_mm = {"url": url, "mode": mode_key, "ticket": "", "state": "queueing", "players": 1, "left": 30, "window": 30}
	_mm_busy = false
	_mm_poll = 0.0
	_show_matchmaking()
	_mm_request("/queue", {"mode": mode_key, "name": profile.name}, true)

func _show_matchmaking() -> void:
	var root := _new_screen("matchmaking", true)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	var name := ""
	for m in MODES_ONLINE:
		if m.key == _mm.get("mode", ""):
			name = m.name
	_label(root, name, 34, Color("#ffd76a"))
	_label(root, "SEARCHING FOR PLAYERS", 22)
	_mm_label = _label(root, "", 30, Color("#8fe0ff"))
	_status_label = _label(root, "", 16, Color("#9fd0ff"))
	_button(root, "CANCEL", _mm_cancel, 60, Color("#a8484a"))
	_mm_update_text()

func _mm_update_text() -> void:
	if _mm_label == null or not is_instance_valid(_mm_label):
		return
	match str(_mm.get("state", "")):
		"queueing":
			_mm_label.text = "CONNECTING..."
		"searching":
			_mm_label.text = "%d s    •    %d PLAYER%s FOUND" % [int(ceil(float(_mm.left))), int(_mm.players), "" if int(_mm.players) == 1 else "S"]
			_set_status("Empty slots are filled with bots when the time runs out.")
		"ready":
			_mm_label.text = "MATCH FOUND"
			_set_status("Joining...")

func _mm_cancel() -> void:
	if _mm.get("ticket", "") != "":
		_mm_request("/cancel", {"ticket": _mm.ticket}, true)
	status = ""
	_mm = {}
	show_online()

func _mm_fail(message: String) -> void:
	_mm = {}
	status = message
	show_online()

## One HTTP call to the matchmaker. `post` sends JSON; the answer goes to _mm_answer.
func _mm_request(path: String, body: Dictionary, post: bool) -> void:
	if _mm_busy and path != "/cancel":
		return
	var http := HTTPRequest.new()
	http.timeout = 8.0
	add_child(http)
	var is_cancel := path == "/cancel"
	if not is_cancel:
		_mm_busy = true
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, data: PackedByteArray):
		http.queue_free()
		if is_cancel:
			return
		_mm_busy = false
		if _mm.is_empty():
			return
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			_mm_fail("Could not reach the server at %s." % _server_host(_mm.get("url", "")))
			return
		var parsed: Variant = JSON.parse_string(data.get_string_from_utf8())
		if parsed is Dictionary:
			_mm_answer(parsed))
	var url: String = _mm.get("url", "") + path
	var err: int
	if post:
		err = http.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body))
	else:
		err = http.request(url)
	if err != OK:
		http.queue_free()
		_mm_busy = false
		if not is_cancel:
			_mm_fail("Could not start the request (%s)." % error_string(err))

func _mm_answer(reply: Dictionary) -> void:
	if reply.has("ticket"):
		_mm.ticket = reply.ticket
		_mm.window = reply.get("window", 30)
		_mm.left = reply.get("left", _mm.window)
		_mm.state = "searching"
	match str(reply.get("state", "")):
		"searching":
			_mm.state = "searching"
			_mm.players = int(reply.get("players", 1))
			_mm.left = float(reply.get("left", 0))
		"ready":
			if _mm.state != "joining":
				_mm.state = "ready"
				_mm.port = int(reply.port)
				_mm_update_text()
				_mm_join()
		"gone":
			_mm_fail("The search was lost. Try again.")
	_mm_update_text()

func _mm_join() -> void:
	var host := _server_host(_mm.url)
	var port: int = _mm.port
	_mm.state = "joining"
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(host, port)
	if err != OK:
		_mm_fail("Could not join the match: " + error_string(err))
		return
	multiplayer.multiplayer_peer = peer
	online = true
	hosting = false
	public = true
	lobby = {}
	_roster_box = null
	_set_status("Joining the match...")

var _invite_udp: PacketPeerUDP

func _process(delta: float) -> void:
	if not _warm.is_empty() and not game.running:
		_warm_step()
	if postfx != null:
		postfx.visible = postfx.want and game.running
	if server_mode:
		_server_tick(delta)
		return
	if _invite_udp != null and not game.running:
		var inv := Social.read_invite(self, _invite_udp)
		if not inv.is_empty():
			Social.show_invite(self, inv)
	var st := str(_mm.get("state", ""))
	if st == "searching" or st == "queueing" and _mm.get("ticket", "") != "":
		_mm.left = maxf(0.0, float(_mm.get("left", 0)) - delta)
		_mm_poll -= delta
		if _mm_poll <= 0.0 and _mm.get("ticket", "") != "":
			_mm_poll = 1.0
			_mm_request("/status?ticket=" + str(_mm.ticket), {}, false)
		_mm_update_text()

# ---------------------------------------------------------------- dedicated match server
# Started by the matchmaker as:  godot --headless --path . -- --server --port=9000 --mode=br --humans=5

func _start_server(args: PackedStringArray) -> void:
	server_mode = true
	srv = {"port": 9000, "mode": "br", "humans": 1, "age": 0.0, "started": false, "end_wait": 0.0, "empty": 0.0}
	for a in args:
		if a.begins_with("--port="):
			srv.port = int(a.substr(7))
		elif a.begins_with("--mode="):
			srv.mode = a.substr(7)
		elif a.begins_with("--humans="):
			srv.humans = maxi(1, int(a.substr(9)))
	srv.cap = 29 if srv.mode == "br" else 7
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(srv.port, 40)
	if err != OK:
		push_error("match server could not listen on %d: %s" % [srv.port, error_string(err)])
		get_tree().quit(1)
		return
	multiplayer.multiplayer_peer = peer
	online = true
	hosting = true
	public = true
	lobby = {}
	print("MATCH SERVER listening on ", srv.port, " mode ", srv.mode, " humans ", srv.humans)

func _server_tick(delta: float) -> void:
	srv.age += delta
	if not srv.started:
		var ready: bool = lobby.size() >= int(srv.humans) or (srv.age > 20.0 and not lobby.is_empty())
		if ready:
			_server_begin()
		elif srv.age > 45.0:
			print("MATCH SERVER nobody came, closing")
			get_tree().quit()
		return
	if game.over:
		srv.end_wait += delta
		if srv.end_wait > 20.0:
			print("MATCH SERVER match over, closing")
			get_tree().quit()
	elif lobby.is_empty():
		srv.empty += delta
		if srv.empty > 10.0:
			print("MATCH SERVER everyone left, closing")
			get_tree().quit()

func _server_begin() -> void:
	srv.started = true
	var roster: Array = []
	for id in lobby:
		roster.append(_entry(id, lobby[id], lobby[id].team))
	var royale: bool = srv.mode == "br"
	_add_bots(roster, Data.ROYALE_PLAYERS if royale else 8, royale)
	# the server's own id belongs to one of the bots so every human is a normal peer
	for e in roster:
		if e.bot:
			e.id = 1
			break
	var cfg := {"mode": Data.DEATHMATCH, "map": randi() % 6, "difficulty": 1, "online": true, "roster": roster}
	if royale:
		cfg.mode = Data.ROYALE
		cfg.map = Data.ROYALE_MAP
	elif srv.mode == "team":
		cfg.mode = Data.TEAM
	for id in multiplayer.get_peers():
		if lobby.has(id):
			net_begin.rpc_id(id, cfg)
	cfg["my_id"] = 1
	_begin(cfg)
	print("MATCH SERVER started ", srv.mode, " with ", lobby.size(), " humans and ", roster.size() - lobby.size(), " bots")
