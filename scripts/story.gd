extends RefCounted
## Story mode: a downloadable pack ("story_mode") holds the levels, cut scenes and music.
## This file only knows how to play them.

const Data := preload("res://scripts/data.gd")
const Art := preload("res://scripts/art.gd")
const Wardrobe := preload("res://scripts/wardrobe.gd")
const Packs := preload("res://scripts/packs.gd")

const PACK_ID := "story_mode"
const MUSIC := "res://packs/story_mode/endless_fortress.mp3"

static func installed() -> bool:
	return Packs.installed_version(PACK_ID) != "" and Packs.mounted.has(PACK_ID)

static func load_level(n: int) -> Dictionary:
	var path := "res://packs/%s/story%d.json" % [PACK_ID, n]
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}

static func music() -> AudioStream:
	if not FileAccess.file_exists(MUSIC):
		return null
	var s := AudioStreamMP3.new()
	s.data = FileAccess.get_file_as_bytes(MUSIC)
	s.loop = true
	return s

static func map_index(level: Dictionary) -> int:
	for i in range(Data.MAPS.size()):
		if Data.MAPS[i].name == str(level.get("map", "")):
			return i
	return -1

static func _hero_index(name: String) -> int:
	for i in range(Data.HEROES.size()):
		if Data.HEROES[i].name == name:
			return i
	return 0

## Everybody who can appear on screen: the player ("ME"), every hero by name, and the level's own cast.
static func build_cast(level: Dictionary, profile: Dictionary) -> Dictionary:
	var cast := {}
	for i in range(Data.HEROES.size()):
		var h: Dictionary = Data.HEROES[i]
		cast[h.name] = {"name": h.name, "hero": i, "tint": h.color, "look": Wardrobe.clean({})}
	var mine: Dictionary = Wardrobe.clean(profile.look)
	var tint: Color = Data.HEROES[profile.hero].color
	if mine.color > 0:
		tint = Wardrobe.COLORS[mine.color]
	cast["ME"] = {"name": str(profile.name).to_upper(), "hero": profile.hero, "tint": tint, "look": mine}
	for id in level.get("cast", {}):
		var c: Dictionary = level.cast[id]
		var look := Wardrobe.default_look()
		look.merge(c.get("look", {}), true)
		cast[id] = {"name": str(c.get("name", id)), "hero": _hero_index(str(c.get("hero", "TITAN"))), "tint": Color(str(c.get("tint", "#888888"))), "look": Wardrobe.clean(look)}
	return cast

## A full-screen, tap-to-continue cut scene.
class Cutscene extends Control:
	signal finished
	var beats: Array = []
	var cast: Dictionary = {}
	var me_name := "SOLDIER"
	var _i := -1
	var _t := 0.0
	var _shown := 0.0
	var _text := ""
	var _who := ""
	var _bg := "night"
	var _chars: Array = []
	var _title := ""
	var _sub := ""
	var _auto := 0.0
	var _fade := false
	var _flash := 0.0
	var _shake := 0.0
	var _clock := 0.0
	var _ended := false

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var skip := Button.new()
		skip.text = "SKIP  >>"
		skip.focus_mode = Control.FOCUS_NONE
		skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		skip.offset_left = -150
		skip.offset_top = 40
		skip.offset_right = -20
		skip.offset_bottom = 90
		skip.pressed.connect(_end)
		add_child(skip)
		_next()

	func _end() -> void:
		if _ended:
			return
		_ended = true
		finished.emit()
		queue_free()

	func _next() -> void:
		_i += 1
		if _i >= beats.size():
			_end()
			return
		var b: Dictionary = beats[_i]
		_text = str(b.get("text", "")).replace("{me}", me_name.capitalize())
		_who = str(b.get("who", ""))
		_bg = str(b.get("bg", _bg))
		_chars = b.get("chars", [])
		_title = str(b.get("title", ""))
		_sub = str(b.get("sub", ""))
		_auto = float(b.get("auto", 0.0))
		_fade = b.get("fade", false)
		_flash = 1.0 if b.get("fx", "") == "flash" else 0.0
		_shake = 1.0 if b.get("fx", "") == "shake" else 0.0
		_shown = 0.0
		_t = 0.0

	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed) or (e is InputEventKey and e.pressed and e.keycode in [KEY_SPACE, KEY_ENTER]):
			accept_event()
			if _shown < _text.length():
				_shown = _text.length()
			else:
				_next()

	func _process(delta: float) -> void:
		_clock += delta
		_t += delta
		_shown = minf(_text.length(), _shown + delta * 40.0)
		_flash = maxf(0.0, _flash - delta * 1.5)
		_shake = maxf(0.0, _shake - delta * 1.1)
		if _auto > 0.0 and _t >= _auto:
			_next()
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var gy := h * 0.66
		if _shake > 0.0:
			draw_set_transform(Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 10.0 * _shake)
		_paint_bg(w, h, gy)
		var k := h / 235.0
		for c: Dictionary in _chars:
			var who: Dictionary = cast.get(str(c.get("id", "")), {})
			if who.is_empty():
				continue
			var speaking: bool = str(c.id) == _who and _shown < _text.length()
			var at := Vector2(w * float(c.get("x", 0.5)), gy - 30.0 * k - (absf(sin(_clock * 9.0)) * 3.0 * k if speaking else 0.0))
			draw_texture_rect(Art.puff(), Rect2(at + Vector2(-28 * k, 27 * k), Vector2(56 * k, 9 * k)), false, Color(0, 0, 0, 0.6))
			var aim := Vector2(-1, -0.05) if c.get("flip", false) else Vector2(1, -0.05)
			var look: Dictionary = Art.cat_look(who.look, who.hero)
			Art.soldier(self, at, aim, who.tint, Color("#f2c94c"), int(c.get("weapon", -1)), look, 0.0, false, _clock, k)
		draw_set_transform(Vector2.ZERO)
		var bar := h * 0.1
		draw_rect(Rect2(0, 0, w, bar), Color.BLACK)
		draw_rect(Rect2(0, h - bar, w, bar), Color.BLACK)
		var font := ThemeDB.fallback_font
		if _title != "":
			var a := clampf(_t / 0.8, 0.0, 1.0)
			draw_string(font, Vector2(0, h * 0.46), _title, HORIZONTAL_ALIGNMENT_CENTER, w, int(h * 0.12), Color(1.0, 0.82, 0.25, a))
			draw_string(font, Vector2(0, h * 0.56), _sub, HORIZONTAL_ALIGNMENT_CENTER, w, int(h * 0.05), Color(0.9, 0.93, 1.0, a))
		if _text != "":
			var box := Rect2(w * 0.06, h * 0.71, w * 0.88, h * 0.19)
			draw_rect(box, Color(0.04, 0.06, 0.12, 0.88))
			draw_rect(box, Color("#ffd23f"), false, 3.0)
			var speaker: String = str(cast.get(_who, {}).get("name", "")) if _who != "" else ""
			if speaker != "":
				draw_string(font, box.position + Vector2(18, 30), speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.036), Color("#ffd23f"))
			draw_multiline_string(font, box.position + Vector2(18, 64 if speaker != "" else 38), _text.substr(0, int(_shown)), HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 36, int(h * 0.036), 3, Color("#f2f6ff"))
			if _shown >= _text.length() and int(_clock * 2.0) % 2 == 0:
				draw_string(font, box.end - Vector2(48, 14), ">>", HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.035), Color("#ffd23f"))
		if _fade:
			draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, clampf(1.0 - _t / 0.7, 0.0, 1.0)))
		if _flash > 0.0:
			draw_rect(Rect2(0, 0, w, h), Color(1, 1, 1, _flash))

	func _grad(w: float, h: float, top: Color, bottom: Color) -> void:
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]), PackedColorArray([top, top, bottom, bottom]))

	func _paint_bg(w: float, h: float, gy: float) -> void:
		match _bg:
			"black":
				draw_rect(Rect2(0, 0, w, h), Color.BLACK)
			"ship":
				_grad(w, h, Color("#141b2d"), Color("#2b3550"))
				for x in range(0, int(w), 140):
					draw_rect(Rect2(x, h * 0.1, 8, gy - h * 0.1), Color("#0e1422"))
				draw_rect(Rect2(w * 0.1, h * 0.18, w * 0.8, h * 0.22), Color("#07101f"))
				for i in range(6): # clouds streaming past the window
					var x := fposmod(i * 260.0 - _clock * 300.0, w * 0.8 + 200.0) + w * 0.1 - 100.0
					draw_texture_rect(Art.puff(), Rect2(x, h * 0.22 + (i % 3) * 22, 170, 54), false, Color(0.7, 0.8, 1.0, 0.35))
				draw_rect(Rect2(0, gy, w, h - gy), Color("#1b2236"))
				draw_rect(Rect2(0, 0, w, h), Color(0.9, 0.1, 0.1, 0.06 + 0.06 * sin(_clock * 4.0)))
			"gate", "gate_broken":
				_grad(w, h, Color("#2a0f2e"), Color("#d2623a"))
				draw_texture_rect(Art.puff(), Rect2(w * 0.55, h * 0.1, 460, 300), false, Color("#ffb070", 0.45))
				draw_rect(Rect2(0, h * 0.25, w * 0.34, gy - h * 0.25), Color("#241c33")) # left tower
				draw_rect(Rect2(w * 0.66, h * 0.25, w * 0.34, gy - h * 0.25), Color("#241c33"))
				for r in range(5):
					for q in range(3):
						draw_rect(Rect2(w * 0.02 + q * w * 0.1, h * 0.3 + r * h * 0.09, w * 0.04, h * 0.05), Color("#ffb347", 0.5 + 0.2 * sin(_clock * 2.0 + r)))
						draw_rect(Rect2(w * 0.68 + q * w * 0.1, h * 0.3 + r * h * 0.09, w * 0.04, h * 0.05), Color("#ffb347", 0.5 + 0.2 * sin(_clock * 2.3 + q)))
				draw_rect(Rect2(w * 0.34, h * 0.12, w * 0.32, gy - h * 0.12), Color("#171226")) # the gate
				var open := _bg == "gate_broken"
				draw_rect(Rect2(w * 0.4, h * 0.3, w * 0.2, gy - h * 0.3), Color("#ffd27a") if open else Color("#0d0a18"))
				if not open:
					draw_rect(Rect2(w * 0.499, h * 0.3, w * 0.002, gy - h * 0.3), Color("#3fd7ff", 0.5 + 0.4 * sin(_clock * 5.0)))
				draw_rect(Rect2(0, gy, w, h - gy), Color("#1d1624"))
				for i in range(28): # embers
					var ex := fposmod(i * 97.0 + sin(_clock + i) * 30.0, w)
					var ey := fposmod(gy - i * 40.0 - _clock * (30.0 + i % 5 * 12.0), gy)
					draw_circle(Vector2(ex, ey), 2.0 + i % 3, Color("#ffb347", 0.7))
			_:
				_grad(w, h, Color("#070b22"), Color("#352a63"))
				for i in range(70):
					var sx := fposmod(i * 193.7, w)
					var sy := fposmod(i * 71.3, gy * 0.8)
					draw_circle(Vector2(sx, sy), 1.0 + (i % 3) * 0.5, Color(1, 1, 1, 0.5 + 0.5 * sin(_clock * 2.0 + i)))
				draw_circle(Vector2(w * 0.8, h * 0.2), h * 0.07, Color("#f3efe0"))
				for i in range(4):
					var x := fposmod(i * 420.0 + _clock * 12.0, w + 400.0) - 200.0
					draw_texture_rect(Art.puff(), Rect2(x, h * 0.55 + i * 18, 380, 90), false, Color(0.5, 0.45, 0.8, 0.28))
				# the floating fortress, tier on tier
				var cx := w * 0.4
				var bob := sin(_clock * 0.8) * 6.0
				for tier in range(6):
					var tw := w * (0.08 + tier * 0.035)
					var ty := h * 0.14 + tier * h * 0.075 + bob
					draw_rect(Rect2(cx - tw * 0.5, ty, tw, h * 0.07), Color("#1a1530"))
					for wi in range(3):
						draw_rect(Rect2(cx - tw * 0.3 + wi * tw * 0.3, ty + h * 0.02, tw * 0.07, h * 0.03), Color("#ffb347", 0.55 + 0.3 * sin(_clock * 3.0 + tier * 2 + wi)))
				draw_rect(Rect2(cx - 4, h * 0.05 + bob, 8, h * 0.1), Color("#3fd7ff", 0.8)) # the Core's beam
				draw_rect(Rect2(0, gy, w, h - gy), Color("#0d0a1c"))
