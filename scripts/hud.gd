extends Control
## In-match HUD and controls. Touches are hit-tested here (not with Button nodes)
## so that moving, aiming and pressing buttons work with several fingers at once.

signal pause_pressed
signal chat_pressed

const Data := preload("res://scripts/data.gd")
const Art := preload("res://scripts/art.gd")
const Chat := preload("res://scripts/chat.gd")
const STICK_RADIUS := 80.0

var game: Node2D
var layout := {} # name -> Vector2 position as a fraction of the screen
var button_scale := 1.0
var button_alpha := 1.0
var quality := 2
var use_touch := false
var sensitivity := 1.0
var _move_id := -1
var _aim_id := -1
var _move_origin := Vector2.ZERO
var _aim_origin := Vector2.ZERO
var _move := Vector2.ZERO
var _aim := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	use_touch = DisplayServer.is_touchscreen_available()

func reset() -> void:
	_move_id = -1
	_aim_id = -1
	_move = Vector2.ZERO
	_aim = Vector2.ZERO

## Default place and size of every touch control, for a screen of size `area`.
static func default_layout(area: Vector2) -> Dictionary:
	var w := area.x
	var h := area.y
	return {
		"scope": [Vector2(62, 258), 44.0],
		"emote": [Vector2(62, 350), 40.0],
		"punch": [Vector2(w * 0.64, h * 0.5), 54.0],
		"grenade": [Vector2(w - 70, h - 300), 46.0],
		"type": [Vector2(w - 56, h - 208), 32.0],
		"swap": [Vector2(w - 190, h - 330), 42.0],
		"reload": [Vector2(w - 300, h - 300), 38.0],
		"power": [Vector2(w - 60, h - 420), 44.0],
		"icewall": [Vector2(w - 190, h - 440), 38.0],
		"take": [Vector2(w * 0.5, h - 90), 48.0],
		"jump": [Vector2(w * 0.5, h - 200), 62.0],
		"move": [Vector2(170, h - 150), STICK_RADIUS],
		"aim": [Vector2(w - 190, h - 140), STICK_RADIUS],
	}

## Default layout with the player's custom positions and size applied.
static func custom_layout(area: Vector2, custom: Dictionary, scale_by: float) -> Dictionary:
	var list := default_layout(area)
	for key in list:
		var saved: Variant = custom.get(key)
		if saved is Vector2:
			list[key][0] = saved.clamp(Vector2.ZERO, Vector2.ONE) * area
		if key != "move" and key != "aim":
			list[key][1] *= scale_by
	return list

func _all_controls() -> Dictionary:
	return custom_layout(size, layout, button_scale)

## name -> [centre, radius] for the buttons that are usable right now
func _buttons() -> Dictionary:
	var all := _all_controls()
	var list := {"pause": [Vector2(size.x - 48, 44), 30.0]}
	if game.chat_enabled:
		list["chat"] = [Vector2(44, 196), 28.0]
	var s = game.me()
	list["scope"] = all.scope
	if s != null and s.alive and game.emote_id != "":
		list["emote"] = all.emote
	if s != null and s.alive:
		list["punch"] = all.punch
	if s != null and s.alive and s.aboard:
		list["jump"] = all.jump
	if use_touch:
		for key in ["grenade", "type", "swap", "reload", "power"]:
			list[key] = all[key]
		if game.ice_button and s != null and s.alive:
			list["icewall"] = all.icewall
		if game.swappable_pickup() >= 0:
			list["take"] = all.take
	return list

func _active() -> bool:
	return is_visible_in_tree() and game.running and not game.over and not game.chat_open

func _input(event: InputEvent) -> void:
	if not _active():
		return
	if event is InputEventScreenTouch:
		use_touch = true
		if event.pressed:
			_press(event.index, event.position)
		elif event.index == _move_id:
			_move_id = -1
			_move = Vector2.ZERO
		elif event.index == _aim_id:
			_aim_id = -1
			_aim = Vector2.ZERO
	elif event is InputEventScreenDrag:
		if event.index == _move_id:
			_move = ((event.position - _move_origin) / STICK_RADIUS).limit_length(1.0)
		elif event.index == _aim_id:
			_aim = ((event.position - _aim_origin) / STICK_RADIUS * sensitivity).limit_length(1.0)
	elif event is InputEventMouseButton and event.pressed and not use_touch:
		if event.button_index == MOUSE_BUTTON_LEFT and _hit(event.position) == "pause":
			pause_pressed.emit()
		elif event.button_index == MOUSE_BUTTON_LEFT and _hit(event.position) == "chat":
			chat_pressed.emit()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_action("grenade")
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: pause_pressed.emit()
			KEY_G: _action("grenade")
			KEY_T: _action("type")
			KEY_1: _action("nade0")
			KEY_2: _action("nade1")
			KEY_3: _action("nade2")
			KEY_4: _action("nade3")
			KEY_5: _action("nade4")
			KEY_6: _action("nade5")
			KEY_7: _action("nade6")
			KEY_E: _action("swap")
			KEY_R: _action("reload")
			KEY_Q: _action("power")
			KEY_F: _action("take")
			KEY_V: _action("punch")
			KEY_C: _action("scope")
			KEY_B: _action("emote")
			KEY_J: _action("jump")
			KEY_I:
				if game.ice_button:
					_action("icewall")

func _hit(p: Vector2) -> String:
	var list := _buttons()
	for key in list:
		if p.distance_to(list[key][0]) <= list[key][1] + 10.0:
			return key
	return ""

func _press(index: int, p: Vector2) -> void:
	var key := _hit(p)
	if key != "":
		_action(key)
		return
	# Touching a stick's home uses that stick; elsewhere the screen is split,
	# mirrored for players who have swapped the sticks.
	var all := _all_controls()
	var move_home: Vector2 = all.move[0]
	var aim_home: Vector2 = all.aim[0]
	var on_move := p.x < size.x * 0.45 if move_home.x <= aim_home.x else p.x > size.x * 0.55
	if p.distance_to(move_home) < STICK_RADIUS * 1.5:
		on_move = true
	elif p.distance_to(aim_home) < STICK_RADIUS * 1.5:
		on_move = false
	if on_move and _move_id == -1:
		_move_id = index
		_move_origin = move_home
		_move = ((p - _move_origin) / STICK_RADIUS).limit_length(1.0)
	elif not on_move and _aim_id == -1:
		_aim_id = index
		_aim_origin = aim_home
		_aim = ((p - _aim_origin) / STICK_RADIUS * sensitivity).limit_length(1.0)

func _action(key: String) -> void:
	if key == "pause":
		pause_pressed.emit()
		return
	if key == "chat":
		chat_pressed.emit()
		return
	var s = game.me()
	if s == null or not s.alive or game.paused:
		return
	match key:
		"grenade": game.throw_grenade(s)
		"type": game.cycle_nade(s)
		"nade0": game.select_nade(s, Data.FRAG)
		"nade1": game.select_nade(s, Data.SMOKE)
		"nade2": game.select_nade(s, Data.HOLE)
		"nade3": game.select_nade(s, Data.SENSOR)
		"nade4": game.select_nade(s, Data.WEB)
		"nade5": game.select_nade(s, Data.SPIDER)
		"nade6": game.select_nade(s, Data.ICE)
		"swap": game.swap_weapon(s)
		"reload": game.start_reload(s)
		"power": game.use_power(s)
		"icewall": game.place_ice_wall(s)
		"take": game.request_swap_pickup()
		"jump": game.player_jump()
		"punch": game.try_punch(s)
		"scope": game.cycle_scope()
		"emote": game.play_emote(s)

## mouse_aim is the world-space vector from the soldier to the cursor.
func read_input(mouse_aim: Vector2) -> Dictionary:
	if game.paused or game.chat_open:
		return {"move": 0.0, "jet": false, "aim": Vector2.ZERO, "fire": false}
	if use_touch:
		return {
			"move": _move.x if absf(_move.x) > 0.15 else 0.0,
			"jet": _move.y < -0.38,
			"aim": _aim if _aim.length() > 0.12 else Vector2.ZERO,
			"fire": _aim.length() > 0.55,
		}
	var move := 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		move -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		move += 1.0
	return {
		"move": move,
		"jet": Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_UP),
		"aim": mouse_aim,
		"fire": Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _hit(get_viewport().get_mouse_position()) == "",
	}

func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()

func _text(p: Vector2, text: String, font_size: int, color := Color.WHITE, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, p, text, align, width, font_size, 4, Color(0, 0, 0, 0.75))
	draw_string(font, p, text, align, width, font_size, color)

func _bar(p: Vector2, width: float, ratio: float, color: Color, label: String) -> void:
	var fill := (width - 6) * clampf(ratio, 0.0, 1.0)
	draw_rect(Rect2(p, Vector2(width, 18)), Art.INK)
	draw_rect(Rect2(p + Vector2(3, 3), Vector2(width - 6, 12)), Color("#3a414d"))
	draw_rect(Rect2(p + Vector2(3, 3), Vector2(fill, 12)), color)
	draw_rect(Rect2(p + Vector2(3, 3), Vector2(fill, 4)), color.lightened(0.4))
	_text(p + Vector2(width + 8, 14), label, 15)

func _panel(area: Rect2) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.09, 0.13, 0.62)
	box.border_color = Color(1, 1, 1, 0.18)
	box.set_border_width_all(2)
	box.set_corner_radius_all(12)
	draw_style_box(box, area)

## The newest LAN chat messages float at the left for a few seconds.
func _chat_log(h: float) -> void:
	var shown := Chat.recent(game.chat_log, 4)
	var y := h - 262.0 - 20.0 * float(shown.size())
	for e: Dictionary in shown:
		var col := Color("#8fd4ff") if int(e.team) == 0 else Color("#ff9d96")
		var tag: String = "%s: " % e.name
		var font := ThemeDB.fallback_font
		_text(Vector2(12, y), tag, 14, col)
		_text(Vector2(12 + font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x, y), str(e.text), 14, Color.WHITE)
		y += 20.0

## A tiny signal meter with the ping in milliseconds, top right next to the pause button.
func _ping_indicator(w: float) -> void:
	var ms: int = game.ping_ms
	var online: bool = game.online
	var x := w - 162.0
	var label := "LOCAL"
	var col := Color("#7dff9b")
	var bars := 4
	if online and game.multiplayer.is_server():
		label = "HOST"
	elif online and ms >= 0:
		label = "%d ms" % ms
		bars = 4 if ms < 50 else (3 if ms < 90 else (2 if ms < 150 else 1))
		col = Color("#7dff9b") if ms < 90 else (Color("#ffd23f") if ms < 150 else Color("#ff6b5a"))
	elif online:
		label = "..."
		bars = 1
		col = Color("#ffd23f")
	for i in range(4):
		var bh := 4.0 + i * 3.0
		draw_rect(Rect2(x + i * 5.0, 22.0 - bh, 3.0, bh), col if i < bars else Color(1, 1, 1, 0.25))
	_text(Vector2(x + 24.0, 22.0), label, 11, col, 60.0, HORIZONTAL_ALIGNMENT_LEFT)

## One kill log row (small, centred under the timer): KILLER [weapon icon] skull VICTIM.
func _kill_row(e: Dictionary, w: float, y: float) -> float:
	var font := ThemeDB.fallback_font
	var kw := font.get_string_size(e.k, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var vw := font.get_string_size(e.v, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var icon_w := 52.0 if e.w >= 0 else font.get_string_size("[" + e.tag + "]", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 6.0
	var total := kw + icon_w + 30.0 + vw + 28.0
	var x := (w - total) * 0.5
	var fade := clampf(e.time / 0.6, 0.0, 1.0)
	draw_rect(Rect2(x, y, total, 24), Color(0.04, 0.06, 0.1, 0.62 * fade))
	draw_rect(Rect2(x, y, 3, 24), Color("#ffd23f") if e.mk else Color("#e8503a"))
	var kc := Color("#7dff9b") if e.mk else Color("#f2ead5")
	var vc := Color("#ff6b5a") if e.mv else Color("#f2ead5")
	kc.a = fade
	vc.a = fade
	var cx := x + 10.0
	_text(Vector2(cx, y + 18), e.k, 14, kc, kw + 4.0, HORIZONTAL_ALIGNMENT_LEFT)
	cx += kw + 8.0
	if e.w >= 0:
		var tex: Texture2D = Art.gun_texture(int(e.w))
		var th := 18.0
		var tw := minf(46.0, th * tex.get_width() / float(tex.get_height()))
		draw_texture_rect(tex, Rect2(cx, y + 3, tw, th), false, Color(1, 1, 1, fade))
		cx += 48.0
	else:
		_text(Vector2(cx, y + 17), "[" + e.tag + "]", 12, Color(1, 0.8, 0.4, fade), icon_w, HORIZONTAL_ALIGNMENT_LEFT)
		cx += icon_w
	_skull(Vector2(cx + 8, y + 12), Color(1, 1, 1, 0.9 * fade))
	cx += 22.0
	_text(Vector2(cx, y + 18), e.v, 14, vc, vw + 4.0, HORIZONTAL_ALIGNMENT_LEFT)
	return 27.0

func _skull(at: Vector2, color: Color) -> void:
	draw_circle(at + Vector2(0, -1), 7.0, color)
	draw_rect(Rect2(at + Vector2(-4, 4), Vector2(8, 5)), color)
	draw_circle(at + Vector2(-3, -1), 2.0, Color(0.05, 0.05, 0.08, color.a))
	draw_circle(at + Vector2(3, -1), 2.0, Color(0.05, 0.05, 0.08, color.a))
	draw_rect(Rect2(at + Vector2(-0.5, 2), Vector2(1, 2)), Color(0.05, 0.05, 0.08, color.a))

func _vignette(strength: float, color: Color) -> void:
	var w := size.x
	var h := size.y
	var edge := 130.0
	var solid := Color(color, strength)
	var clear := Color(color, 0.0)
	var outer := [Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]
	var inner := [Vector2(edge, edge), Vector2(w - edge, edge), Vector2(w - edge, h - edge), Vector2(edge, h - edge)]
	for i in range(4):
		var j := (i + 1) % 4
		draw_polygon(PackedVector2Array([outer[i], outer[j], inner[j], inner[i]]), PackedColorArray([solid, solid, clear, clear]))

func _draw() -> void:
	if not game.running:
		return
	var s = game.me()
	if s == null:
		return
	var w := size.x
	var h := size.y
	if quality > 0:
		_vignette(0.28 if quality < 3 else 0.4, Color.BLACK)
	if quality >= 3: # ULTRA: slow golden light shafts and drifting dust
		var tt: float = game.clock
		for i in range(4):
			var x0 := w * (0.1 + 0.25 * i) + sin(tt * 0.3 + i) * 40.0
			var a := 0.035 + 0.02 * sin(tt * 0.7 + i * 1.7)
			draw_colored_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x0 + 70, 0), Vector2(x0 + 340, h), Vector2(x0 + 150, h)]), Color(1.0, 0.92, 0.7, a))
		for i in range(26):
			var px := fposmod(i * 97.0 + tt * (8.0 + i % 5), w)
			var py := fposmod(i * 61.0 + tt * (14.0 + i % 7) + sin(tt + i) * 20.0, h)
			draw_circle(Vector2(px, py), 1.5 + (i % 3) * 0.6, Color(1, 1, 1, 0.22))
	if s.alive and s.hp < s.max_hp * 0.4:
		_vignette(0.35 + 0.2 * sin(game.clock * 7.0), Color("#d4241a"))
	_panel(Rect2(10, 8, 318, 160))
	_bar(Vector2(20, 18), 230, s.hp / s.max_hp, Color("#6fd63f") if s.hp > s.max_hp * 0.35 else Color("#f0503c"), "%d HP" % int(ceil(maxf(0.0, s.hp))))
	_bar(Vector2(20, 40), 190, s.fuel / 100.0, Color("#3fb8ee"), "JET")
	var weapon: Dictionary = Data.WEAPONS[s.weapon()]
	var other: String = Data.WEAPONS[s.slots[1 - s.slot]].name
	var ammo := "RELOADING" if s.reload > 0.0 else "%d / %d" % [s.mags[s.weapon()], game.mag_max(s, s.weapon())]
	draw_texture_rect(Art.skin_texture(s.weapon(), int(game.skin_of(s, s.weapon()).get("v", 0))) if not game.skin_of(s, s.weapon()).is_empty() else Art.gun_texture(s.weapon()), Rect2(216, 62, 100, 43), false)
	_text(Vector2(20, 86), "%s  %s" % [weapon.name, ammo], 21, Color("#ffe29a"))
	_text(Vector2(20, 108), "next: %s" % other, 14, Color("#d5dde4"))
	for type in range(Data.NADE_NAMES.size()):
		var at := Vector2(18 + type * 43, 150)
		if type == s.nade:
			draw_rect(Rect2(at + Vector2(-6, -17), Vector2(41, 27)), Color(1.0, 0.85, 0.3, 0.3))
		var faded := Color.WHITE if s.nade_count(type) > 0 else Color(1, 1, 1, 0.28)
		draw_texture_rect(Art.nade_texture(type), Rect2(at + Vector2(0, -14), Vector2(18, 21)), false, faded)
		_text(at + Vector2(21, 3), str(s.nade_count(type)), 14, faded)
	var effects: Array = []
	if s.in_bush and s.reveal <= 0.0:
		effects.append("HIDDEN IN GRASS")
	for item in [["WEBBED", s.web], ["SPIDER BITE", s.spider], ["INVISIBLE", s.vanish], ["GRASS", s.grass], ["BLUE FLAME", s.flame], ["HEAL RING", s.ring], ["SHOCKED - NO JET", s.shock]]:
		if item[1] > 0.0:
			effects.append("%s %.1fs" % item)
	_text(Vector2(14, 190), "   ".join(effects), 15, Color("#9fe8ff"))
	var hero: Dictionary = Data.HEROES[s.hero]
	_text(Vector2(20, 128), "%s: %s" % [game.power_label(s), "READY" if s.power_cd <= 0.0 else "%ds" % int(ceil(s.power_cd))], 14, hero.color)

	var head := ""
	if game.royale:
		var zone := "ZONE IN %ds" % int(ceil(game.zone_timer)) if game.zone_phase < 0 else ("SHRINKING %ds" % int(ceil(game.zone_timer)) if game.zone_shrinking else "NEXT SHRINK %ds" % int(ceil(game.zone_timer)))
		if game.zone_phase >= Data.ROYALE_PHASES.size():
			zone = "FINAL ZONE"
		head = "ALIVE %d    KILLS %d    %s" % [game.alive_count, s.kills, zone]
	elif game.mode == Data.SURVIVAL:
		if not game.story.is_empty():
			head = "%s    ENEMIES %d    LIVES %d    KILLS %d" % [str(game.story.get("label", "STORY")), game.enemies_left, maxi(0, game.lives), s.kills]
		else:
			head = "WAVE %d    ENEMIES %d    LIVES %d    KILLS %d" % [maxi(1, game.wave), game.enemies_left, maxi(0, game.lives), s.kills]
	else:
		var t := int(ceil(game.time_left))
		var score := "BLUE %d  -  %d RED" % [game.team_score[0], game.team_score[1]] if game.mode == Data.TEAM or game.mode == Data.CTF else "KILLS %d    DEATHS %d" % [s.kills, s.deaths]
		head = "%d:%02d    %s" % [t / 60, t % 60, score]
	var head_width := ThemeDB.fallback_font.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 40
	_panel(Rect2((w - head_width) * 0.5, 7, head_width, 32))
	_text(Vector2(0, 30), head, 20, Color.WHITE, w, HORIZONTAL_ALIGNMENT_CENTER)
	if game.mode == Data.CTF and game.flags.size() == 2:
		_ctf_hud(s, w, h)
	_ping_indicator(w)
	_chat_log(h)
	var fy := 52.0
	for i in range(game.feed.size()):
		var e: Dictionary = game.feed[i]
		if e.has("k"):
			fy += _kill_row(e, w, fy)
		else:
			_text(Vector2(0, fy + 16), e.text, 14, Color("#f2ead5"), w, HORIZONTAL_ALIGNMENT_CENTER)
			fy += 22.0
	if game.brute_id != 0 and game.soldiers.has(game.brute_id) and game.soldiers[game.brute_id].alive:
		var bb: Object = game.soldiers[game.brute_id]
		var bw := 380.0
		var bx := (w - bw) * 0.5
		var by := h * 0.15
		_panel(Rect2(bx - 10, by - 24, bw + 20, 46))
		_text(Vector2(0, by - 6), "RED BRUTE   %d / %d" % [int(ceil(bb.hp)), int(bb.max_hp)], 16, Color("#ff8a7a"), w, HORIZONTAL_ALIGNMENT_CENTER)
		draw_rect(Rect2(bx, by + 2, bw, 12), Color("#3a0e0e"))
		draw_rect(Rect2(bx, by + 2, bw * clampf(bb.hp / bb.max_hp, 0.0, 1.0), 12), Color("#ff4a3c"))
	if game.banner_time > 0.0:
		_text(Vector2(0, h * 0.24), game.banner, 30, Color("#ffd76a"), w, HORIZONTAL_ALIGNMENT_CENTER)
	if game.royale and s.aboard:
		_text(Vector2(0, h * 0.34), "PRESS JUMP WHEN YOU ARE OVER THE SPOT YOU WANT", 24, Color("#ffffff"), w, HORIZONTAL_ALIGNMENT_CENTER)
	elif game.royale and s.alive and not game.over and not game._in_zone(s.pos.x) and game.zone_phase >= 0:
		_vignette(0.3 + 0.1 * sin(game.clock * 6.0), Color("#2a5bff"))
		_text(Vector2(0, h * 0.34), "OUTSIDE THE SAFE ZONE  -%d HP/s  •  RUN %s" % [int(game._zone_dps()), "RIGHT" if s.pos.x < game.zone_l else "LEFT"], 24, Color("#9fc4ff"), w, HORIZONTAL_ALIGNMENT_CENTER)
	if game.royale and not s.alive and not game.over:
		var watched = game.soldiers.get(game.spectate)
		_text(Vector2(0, h * 0.45), "SPECTATING %s" % (watched.name.to_upper() if watched != null else ""), 30, Color("#ffd76a"), w, HORIZONTAL_ALIGNMENT_CENTER)
	elif not s.alive and not game.over:
		var msg := "RESPAWNING IN %d" % int(ceil(maxf(0.0, s.respawn))) if game.is_authority() else "RESPAWNING..."
		_text(Vector2(0, h * 0.45), msg, 34, Color("#ffb36d"), w, HORIZONTAL_ALIGNMENT_CENTER)
	_minimap(Vector2(w * 0.5 - 90, 44))

	var list := _buttons()
	for key in list:
		var c: Vector2 = list[key][0]
		var r: float = list[key][1]
		var enabled: bool = not (key == "grenade" and s.nade_count(s.nade) <= 0) and not (key == "power" and s.power_cd > 0.0) and not (key == "punch" and s.punch_cd > 0.0) and not (key == "icewall" and s.extras[3] <= 0)
		var alpha := 1.0 if key == "pause" else button_alpha
		draw_button(self, key, c, r, alpha, enabled, {"nade": s.nade, "count": s.nade_count(s.nade), "hero": hero, "power_label": game.power_label(s), "scope": game.scope, "take": _take_label(), "ice_count": s.extras[3], "emote_label": game.emote_label()})
	if use_touch:
		var all := _all_controls()
		draw_stick(self, all.move[0], _move, Color("#bfe4ff"), "MOVE / UP = JET", button_alpha)
		draw_stick(self, all.aim[0], _aim, Color("#ffd9a8"), "AIM / PUSH = FIRE", button_alpha)
	else:
		var m := get_viewport().get_mouse_position()
		for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(m + d * 6.0, m + d * 15.0, Art.INK, 5.0)
			draw_line(m + d * 7.0, m + d * 14.0, Color("#ffe14d"), 2.0)
	if not use_touch and game.swappable_pickup() >= 0:
		_text(Vector2(0, h - 60), "PRESS F TO " + ("TAKE THE SECOND PISTOL" if _take_label() == "DUAL" else "PICK UP"), 20, Color("#ffd76a"), w, HORIZONTAL_ALIGNMENT_CENTER)

static func _label_on(c: CanvasItem, p: Vector2, text: String, font_size: int, color: Color, width: float) -> void:
	var font := ThemeDB.fallback_font
	c.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, 4, Color(0, 0, 0, 0.75 * color.a))
	c.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, color)

## One round control. Also used by the HUD editor.
static func draw_button(c: CanvasItem, key: String, at: Vector2, r: float, alpha: float, enabled: bool, info: Dictionary) -> void:
	var nade: int = info.get("nade", 0)
	var hero: Dictionary = info.get("hero", Data.HEROES[0])
	if key == "scope" or key == "punch": # pale discs with a white rim
		var rim := Color(0.97, 0.98, 1.0, (0.9 if enabled else 0.45) * alpha)
		c.draw_circle(at, r, Color(0.42, 0.48, 0.52, 0.55 * alpha))
		c.draw_arc(at, r - 3.0, 0.0, TAU, 48, rim, 5.0, true)
		if key == "scope":
			c.draw_arc(at, r * 0.5, 0.0, TAU, 40, rim, 4.0, true)
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				c.draw_line(at + d * r * 0.4, at + d * r * 0.74, rim, 4.0, true)
			_label_on(c, at + Vector2(-r, 7), "%dx" % info.get("scope", 1), int(r * 0.45), Color(1, 1, 1, alpha), r * 2.0)
		else:
			c.draw_texture_rect(Art.fist_icon(), Rect2(at - Vector2(r, r) * 0.66, Vector2(r, r) * 1.32), false, rim)
		return
	var accent: Color = {"pause": Color("#cfd8e3"), "chat": Color("#8fd4ff"), "grenade": [Color("#8fc74a"), Color("#ff5648"), Color("#c58bff"), Color("#ffd34a"), Color("#f4f6fa"), Color("#b78cff"), Color("#7fd6ff")][nade], "type": Color("#e6e6f0"), "swap": Color("#ffc94a"), "reload": Color("#5ac8f0"), "power": hero.color, "take": Color("#ffe14d"), "jump": Color("#ffd23f"), "emote": Color("#ffb3f0"), "icewall": Color("#aee6ff")}[key]
	c.draw_circle(at, r, Color(0.06, 0.09, 0.13, 0.55 * alpha))
	c.draw_circle(at, r * 0.82, Color(accent, (0.28 if enabled else 0.08) * alpha))
	c.draw_arc(at, r, 0.0, TAU, 40, Color(accent, (0.9 if enabled else 0.3) * alpha), 4.0, true)
	var label: String = {"pause": "II", "chat": "CHAT", "grenade": "%s %d" % [Data.NADE_SHORT[nade], info.get("count", 3)], "type": "TYPE", "swap": "SWAP", "reload": "LOAD", "power": info.get("power_label", hero.ability), "take": info.get("take", "PICK UP"), "jump": "JUMP", "emote": info.get("emote_label", "EMOTE"), "icewall": "ICE %d" % info.get("ice_count", 2)}[key]
	_label_on(c, at + Vector2(-r, 6), label, 15 if label.length() <= 9 else (11 if label.length() <= 12 else 9), Color(1, 1, 1, (1.0 if enabled else 0.4) * alpha), r * 2.0)

static func draw_stick(c: CanvasItem, origin: Vector2, value: Vector2, color: Color, hint: String, alpha := 1.0) -> void:
	var is_aim := color == Color("#ffd9a8")
	var firing := is_aim and value.length() > 0.55
	var base := Color(0.85, 0.3, 0.3) if firing else (Color(0.55, 0.38, 0.3) if is_aim else Color(0.28, 0.42, 0.62))
	c.draw_circle(origin, STICK_RADIUS, Color(base, 0.42 * alpha))
	c.draw_arc(origin, STICK_RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.75 * alpha), 4.0, true)
	var thumb := origin + value * STICK_RADIUS * 0.75
	c.draw_circle(thumb, 32.0, Color(base.lightened(0.15), 0.55 * alpha))
	c.draw_arc(thumb, 32.0, 0.0, TAU, 32, Color(1, 1, 1, 0.9 * alpha), 3.0, true)
	if is_aim: # crosshair on the thumb
		c.draw_arc(thumb, 15.0, 0.0, TAU, 24, Color(1, 1, 1, 0.9 * alpha), 3.0, true)
		for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			c.draw_line(thumb + dir * 9.0, thumb + dir * 22.0, Color(1, 1, 1, 0.9 * alpha), 3.0, true)
	else: # arrows on the thumb
		for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			var tip: Vector2 = thumb + dir * 20.0
			c.draw_colored_polygon(PackedVector2Array([tip, tip - dir * 9.0 + dir.orthogonal() * 7.0, tip - dir * 9.0 - dir.orthogonal() * 7.0]), Color(1, 1, 1, 0.85 * alpha))
	_label_on(c, origin + Vector2(-100, STICK_RADIUS + 18), hint, 11, Color(1, 1, 1, 0.6 * alpha), 200.0)

func _minimap(at: Vector2) -> void:
	if game.royale:
		_royale_map(Vector2(size.x * 0.5 - 200.0, 44.0))
		return
	var k := minf(180.0 / game.world.x, 118.0 / game.world.y)
	at.x += (180.0 - game.world.x * k) * 0.5
	draw_rect(Rect2(at, game.world * k), Color(0.02, 0.04, 0.06, 0.55))
	for r: Rect2 in game.solids:
		draw_rect(Rect2(at + r.position * k, r.size * k), Color(0.8, 0.84, 0.86, 0.55))
	var mine = game.me()
	for s in game.soldiers.values():
		if s.alive and (not s.hidden() or not game.enemies(mine, s)):
			var color := Color.WHITE if s == mine else (Color("#ee6a55") if game.enemies(mine, s) else Color("#5cc8ff"))
			draw_circle(at + s.pos * k, 3.0, color)


## Battle royale map: the island's outline with the safe zone, danger zones and drops.
func _royale_map(at: Vector2) -> void:
	var width := 400.0
	var height := 74.0
	var k: float = width / game.world.x
	draw_rect(Rect2(at, Vector2(width, height)), Color(0.02, 0.07, 0.14, 0.7))
	draw_rect(Rect2(at + Vector2(0, height * 0.76), Vector2(width, height * 0.24)), Color(0.1, 0.4, 0.7, 0.6))
	var ground := PackedVector2Array()
	for i in range(0, game.terrain.size(), 8):
		ground.append(at + Vector2(i * 20.0 * k, clampf(game.terrain[i] / game.world.y, 0.0, 1.0) * height))
	if ground.size() > 1:
		draw_polyline(ground, Color("#7acb45"), 2.0)
	draw_rect(Rect2(at, Vector2(game.zone_l * k, height)), Color(0.2, 0.4, 1.0, 0.4))
	draw_rect(Rect2(at + Vector2(game.zone_r * k, 0), Vector2((game.world.x - game.zone_r) * k, height)), Color(0.2, 0.4, 1.0, 0.4))
	if game.zone_phase >= 0 and not game.zone_shrinking:
		draw_rect(Rect2(at + Vector2(game.zone_to.x * k, 0), Vector2((game.zone_to.y - game.zone_to.x) * k, height)), Color(1, 1, 1, 0.9), false, 1.5)
	for r in game.reds:
		draw_rect(Rect2(at + Vector2(r.x0 * k, 0), Vector2((r.x1 - r.x0) * k, height)), Color(1, 0.15, 0.1, 0.5))
	for d in game.drops:
		draw_circle(at + Vector2(d.x * k, 6.0), 4.0, Color("#ffd34a"))
	for p in game.pickups:
		if p.kind is int and p.kind in [Data.AWM, Data.LASER] and p.get("once", false) == true and p.pos.y < game.world.y:
			pass
	if game.plane_x < game.world.x:
		draw_rect(Rect2(at + Vector2(game.plane_x * k - 4.0, 4.0), Vector2(9, 4)), Color.WHITE)
	var mine = game.me()
	var focus = game._camera_target()
	if focus != null:
		draw_circle(at + Vector2(focus.pos.x * k, clampf(focus.pos.y / game.world.y, 0.0, 1.0) * height), 3.5, Color("#ffe14d"))

func _take_label() -> String:
	var i: int = game.swappable_pickup()
	if i >= 0 and game.pickups[i].kind is int and game.pickups[i].kind in Data.DUALABLE:
		return "DUAL"
	return "PICK UP"


## Capture the flag: the state of both flags, and arrows to flags that are off screen.
func _ctf_hud(s: Variant, w: float, h: float) -> void:
	var parts: Array[String] = []
	for t in range(2):
		var f: Dictionary = game.flags[t]
		var state := "HOME" if f.at_home else ("TAKEN" if f.carrier != 0 else "DROPPED")
		parts.append("%s FLAG: %s" % [["BLUE", "RED"][t], state])
	_text(Vector2(0, 62), "     ".join(parts), 15, Color("#ffe9a8"), w, HORIZONTAL_ALIGNMENT_CENTER)
	var foe: Dictionary = game.flags[1 - s.team]
	var own: Dictionary = game.flags[s.team]
	var carrying: bool = foe.carrier == s.id
	if carrying:
		_text(Vector2(0, 86), "YOU HAVE THE FLAG  •  RUN TO YOUR BASE" if own.at_home else "YOU HAVE THE FLAG  •  GET YOUR OWN FLAG BACK FIRST", 18, Color("#ffd76a"), w, HORIZONTAL_ALIGNMENT_CENTER)
	var spots: Array = []
	if carrying:
		spots.append([own.home if own.at_home else own.pos, Color("#3f8ff0") if s.team == 0 else Color("#e8493f")])
	else:
		spots.append([foe.pos, Color("#e8493f") if s.team == 0 else Color("#3f8ff0")])
		if not own.at_home:
			spots.append([own.pos, Color("#3f8ff0") if s.team == 0 else Color("#e8493f")])
	var cam: Camera2D = game.camera
	var zoom := cam.zoom.x
	var view := Vector2(w, h)
	var center := cam.get_screen_center_position()
	for spot in spots:
		var at: Vector2 = (spot[0] - center) * zoom + view * 0.5
		if Rect2(Vector2.ZERO, view).grow(-30.0).has_point(at):
			continue
		var dir := (at - view * 0.5).normalized()
		var edge := Vector2(clampf(at.x, 50.0, w - 50.0), clampf(at.y, 90.0, h - 50.0))
		draw_circle(edge, 20.0, Color(spot[1], 0.85))
		var tip := edge + dir * 14.0
		draw_colored_polygon(PackedVector2Array([tip + dir * 12.0, tip + dir.orthogonal() * 8.0, tip - dir.orthogonal() * 8.0]), Color.WHITE)
		_text(edge + Vector2(-20, 5), "F", 16, Color.WHITE, 40.0, HORIZONTAL_ALIGNMENT_CENTER)
