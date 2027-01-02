extends RefCounted
## Story mode: a downloadable pack ("story_mode") holds the levels, cut scenes and music.
## This file only knows how to play them.

const Data := preload("res://scripts/data.gd")
const Art := preload("res://scripts/art.gd")
const Wardrobe := preload("res://scripts/wardrobe.gd")
const Packs := preload("res://scripts/packs.gd")
const Brute := preload("res://scripts/brute.gd")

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
		cast[id] = {"name": str(c.get("name", id)), "hero": _hero_index(str(c.get("hero", "TITAN"))), "tint": Color(str(c.get("tint", "#888888"))), "look": Wardrobe.clean(look), "robot": bool(c.get("robot", false)), "leader": bool(c.get("leader", false)), "brute": bool(c.get("brute", false))}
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
	var _quake := false
	var _spot := ""
	var _opts := {}
	var _shake_off := Vector2.ZERO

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
		_shake = 1.0 if b.get("fx", "") in ["shake", "quake"] else 0.0
		_quake = b.get("fx", "") == "quake"
		_spot = str(b.get("spot", ""))
		_opts = b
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
		_shake = 1.0 if _quake else maxf(0.0, _shake - delta * 1.1)
		if _auto > 0.0 and _t >= _auto:
			_next()
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var gy := h * float(_opts.get("ground", 0.66))
		_shake_off = Vector2.ZERO
		if _shake > 0.0:
			_shake_off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 10.0 * _shake
			draw_set_transform(_shake_off)
		_paint_bg(w, h, gy)
		var k := h / 235.0
		for c: Dictionary in _chars:
			var who: Dictionary = cast.get(str(c.get("id", "")), {})
			if who.is_empty():
				continue
			var speaking: bool = str(c.id) == _who and _shown < _text.length()
			var x := w * float(c.get("x", 0.5))
			var kk: float = k * float(c.get("scale", 1.0))
			var faces_left: bool = c.get("flip", false)
			var dim := _spot != "" and str(c.id) != _spot
			var air: float = float(c.get("air", 0.0)) * h
			if who.get("brute", false):
				var bs: float = kk * 0.8
				var o := Vector2(x, gy - 28.0 - air)
				Brute.draw(self, o, -1.0 if faces_left else 1.0, _clock * 6.0 if c.get("walk", false) else 0.0, 0.0, 1.0 if c.get("slam", false) else 0.0, c.get("rage", false), false, bs, _clock, c.get("frozen", false), false)
				draw_set_transform(_shake_off)
				continue
			if who.get("robot", false):
				var ry := gy - 52.0 * kk * 2.0 + (sin(_clock * 3.0) * 6.0 if not c.get("down", false) else 0.0) - (0.0 if c.get("down", false) else 40.0)
				Art.robot(self, Vector2(x, ry), kk * 2.0, _clock, not faces_left, 0.0, not c.get("down", false), c.get("burnt", false))
				continue
			if who.get("leader", false):
				var bob := absf(sin(_clock * 9.0)) * 3.0 * kk if speaking else 0.0
				draw_texture_rect(Art.puff(), Rect2(Vector2(x - 34 * kk, gy - 4 * kk), Vector2(68 * kk, 9 * kk)), false, Color(0, 0, 0, 0.6))
				Art.leader(self, Vector2(x, gy - 42.0 * kk * 1.15 - bob), kk * 1.15, _clock, not faces_left, str(c.get("prop", "bag")) != "none")
				continue
			var at := Vector2(x, gy - 30.0 * kk - (absf(sin(_clock * 9.0)) * 3.0 * kk if speaking else 0.0))
			draw_texture_rect(Art.puff(), Rect2(at + Vector2(-28 * kk, 27 * kk), Vector2(56 * kk, 9 * kk)), false, Color(0, 0, 0, 0.6))
			var aim := Vector2(-1, -0.05) if faces_left else Vector2(1, -0.05)
			var look: Dictionary = Art.cat_look(who.look, who.hero)
			var tint: Color = who.tint * (0.4 if dim else 1.0)
			tint.a = 1.0
			at.y -= air
			Art.soldier(self, at, aim, tint, Color("#f2c94c"), int(c.get("weapon", -1)), look, 0.0, false, _clock, kk)
			_prop(str(c.get("prop", "")), at, kk, -1.0 if faces_left else 1.0)
			if c.has("beam"): # Gaba's freezing power
				var from := at + Vector2(20.0 * kk * (-1.0 if faces_left else 1.0), 0.0)
				var to := Vector2(w * float(c.beam), gy - h * 0.3)
				var a := 0.6 + 0.3 * sin(_clock * 20.0)
				draw_line(from, to, Color("#7fe8ff", 0.35), 26.0 * kk)
				draw_line(from, to, Color("#bff6ff", a), 10.0 * kk)
				for q in range(12):
					var p := from.lerp(to, fposmod(q / 12.0 + _clock * 1.5, 1.0))
					draw_circle(p + Vector2(randf_range(-8, 8), randf_range(-8, 8)) * kk, 3.0 * kk, Color.WHITE)
		if _opts.get("crowd", false):
			_paint_crowd(w, gy, k)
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
			var speaker: String = str(cast.get(_who, {}).get("name", _who)) if _who != "" else ""
			if speaker != "":
				draw_string(font, box.position + Vector2(18, 30), speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.036), Color("#ffd23f"))
			draw_multiline_string(font, box.position + Vector2(18, 64 if speaker != "" else 38), _text.substr(0, int(_shown)), HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 36, int(h * 0.036), 3, Color("#f2f6ff"))
			if _shown >= _text.length() and int(_clock * 2.0) % 2 == 0:
				draw_string(font, box.end - Vector2(48, 14), ">>", HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.035), Color("#ffd23f"))
		if _fade:
			draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, clampf(1.0 - _t / 0.7, 0.0, 1.0)))
		if _flash > 0.0:
			draw_rect(Rect2(0, 0, w, h), Color(1, 1, 1, _flash))

	func _prop(kind: String, at: Vector2, k: float, f: float) -> void:
		var hand := at + Vector2(20.0 * k * f, 10.0 * k)
		match kind:
			"bag":
				draw_circle(hand + Vector2(8, 10) * k * Vector2(f, 1), 11.0 * k, Color("#3f9a3c"))
				draw_circle(hand + Vector2(8, 10) * k * Vector2(f, 1), 11.0 * k, Art.INK, false, 2.0)
				draw_string(ThemeDB.fallback_font, hand + Vector2(2 * f, 14) * k, "$", HORIZONTAL_ALIGNMENT_CENTER, 20.0 * k, int(12.0 * k), Color("#e8ffd0"))
			"muscle":
				draw_circle(hand + Vector2(10 * f, -4) * k, 11.0 * k, Color("#8a5a3a"))
				draw_circle(hand + Vector2(10 * f, -4) * k, 11.0 * k, Art.INK, false, 2.0)
			"mic":
				draw_line(hand, hand + Vector2(8 * f, -16) * k, Color("#222"), 3.0 * k)
				draw_circle(hand + Vector2(8 * f, -18) * k, 4.0 * k, Color("#999"))
			"bottle":
				draw_rect(Rect2(hand + Vector2(4 * f - 3, -22) * k, Vector2(6, 26) * k), Color("#3f9a3c"))
				draw_rect(Rect2(hand + Vector2(4 * f - 2, -30) * k, Vector2(4, 10) * k), Color("#2a6a2a"))
			"bottle_down":
				draw_rect(Rect2(hand + Vector2(2 * f - 3, 0) * k, Vector2(7, 24) * k), Color("#3f9a3c"))
				draw_rect(Rect2(hand + Vector2(2 * f - 2, 22) * k, Vector2(5, 8) * k), Color("#2a6a2a"))
			"signal":
				draw_rect(Rect2(hand + Vector2(0 if f > 0 else -22, -4) * k, Vector2(22, 8) * k), Color("#d94a3a"))
				draw_rect(Rect2(hand + Vector2(0 if f > 0 else -22, -4) * k, Vector2(22, 8) * k), Art.INK, false, 2.0)
			"vials":
				for q in range(3):
					var vp := hand + Vector2((q - 1) * 9.0 * f, -6 - q % 2 * 4) * k
					draw_rect(Rect2(vp + Vector2(-3, -12) * k, Vector2(6, 16) * k), Color("#5cff9a", 0.9))
					draw_rect(Rect2(vp + Vector2(-2, -16) * k, Vector2(4, 5) * k), Color("#d8d8d8"))
			"syringe":
				draw_line(hand, hand + Vector2(18 * f, -10) * k, Color("#dfe9f5"), 5.0 * k)
				draw_line(hand + Vector2(18 * f, -10) * k, hand + Vector2(26 * f, -13) * k, Color("#999"), 2.0 * k)
				draw_line(hand + Vector2(2 * f, -1) * k, hand + Vector2(12 * f, -6) * k, Color("#ff3a2a"), 3.0 * k)
			"match":
				draw_line(hand, hand + Vector2(10 * f, -14) * k, Color("#c79a3c"), 2.0 * k)
				draw_circle(hand + Vector2(10 * f, -16) * k, (3.0 + sin(_clock * 20.0)) * k, Color("#ffb347"))

	## The gang coming down a long, separate road: a wide road running to the horizon, packed with marchers and bottle flags.
	func _paint_march(w: float, h: float, gy: float) -> void:
		_grad(w, h, Color("#e0a36a"), Color("#f4cf9a"))
		var vx := w * 0.5
		var vy := h * 0.34
		draw_rect(Rect2(0, vy - 2, w, h), Color("#c9b08a")) # dry ground either side
		draw_colored_polygon(PackedVector2Array([Vector2(vx - 22, vy), Vector2(vx + 22, vy), Vector2(w * 1.15, h), Vector2(-w * 0.15, h)]), Color("#6b6358")) # the road
		draw_polyline(PackedVector2Array([Vector2(vx - 22, vy), Vector2(-w * 0.15, h)]), Art.INK, 4.0)
		draw_polyline(PackedVector2Array([Vector2(vx + 22, vy), Vector2(w * 1.15, h)]), Art.INK, 4.0)
		for i in range(8): # dashes in the middle of the road
			var p := fposmod(i * 0.125 + _clock * 0.1, 1.0)
			var y := vy + (h - vy) * p * p
			draw_rect(Rect2(vx - 3 - p * 14, y, 6 + p * 28, 4 + p * 26), Color("#e8dcc0"))
		draw_rect(Rect2(0, vy - 26, w, 40), Color("#f0a860", 0.55)) # dust over the far end
		var order: Array = []
		for i in range(150):
			order.append([fposmod(i * 0.0173 + _clock * 0.045, 1.0), i])
		order.sort()
		for e in order:
			var p: float = e[0]
			var i: int = e[1]
			var depth := p * p
			var y := vy + (h - vy) * depth
			var lane := (fposmod(i * 0.6180339, 1.0) - 0.5) * 1.7
			var x := vx + lane * (22.0 + (w * 1.3 - 44.0) * depth * 0.5)
			var m := 0.05 + depth * 1.1
			var sway := sin(_clock * 6.0 + i) * 1.5 * m
			var cat := i % 3 != 0
			var body := Color("#2a2420")
			draw_circle(Vector2(x, y - 34 * m), 6.0 * m, Color("#f3ead8") if not cat else Color("#d98a4a"))
			draw_circle(Vector2(x, y - 34 * m), 6.0 * m, body, false, maxf(1.0, 1.4 * m))
			if cat:
				draw_colored_polygon(PackedVector2Array([Vector2(x - 6 * m, y - 37 * m), Vector2(x - 5 * m, y - 47 * m), Vector2(x - 1 * m, y - 39 * m)]), Color("#d98a4a"))
				draw_colored_polygon(PackedVector2Array([Vector2(x + 6 * m, y - 37 * m), Vector2(x + 5 * m, y - 47 * m), Vector2(x + 1 * m, y - 39 * m)]), Color("#d98a4a"))
			var lw := maxf(1.0, 2.0 * m)
			draw_line(Vector2(x, y - 28 * m), Vector2(x, y - 10 * m), body, lw)
			draw_line(Vector2(x, y - 10 * m), Vector2(x - 5 * m + sway, y), body, lw)
			draw_line(Vector2(x, y - 10 * m), Vector2(x + 5 * m - sway, y), body, lw)
			draw_line(Vector2(x, y - 24 * m), Vector2(x - 8 * m, y - 32 * m), body, lw)
			draw_line(Vector2(x, y - 24 * m), Vector2(x + 8 * m, y - 32 * m), body, lw)
			if i % 25 == 0: # bottle flags
				draw_line(Vector2(x + 8 * m, y - 30 * m), Vector2(x + 8 * m, y - 84 * m), Color("#4a3320"), maxf(1.0, 2.0 * m))
				draw_rect(Rect2(x + 8 * m, y - 84 * m, 34 * m, 22 * m), Color("#f0a860"))
				draw_rect(Rect2(x + 8 * m, y - 84 * m, 34 * m, 22 * m), body, false, maxf(1.0, 1.5 * m))
				draw_rect(Rect2(x + 20 * m, y - 80 * m, 9 * m, 14 * m), Color("#3f9a3c"))

	## The last frame of the chapter, framed like the drawing: the whole bank behind, hand-drawn flames, a small Ava in front.
	func _paint_bank_wide(w: float, h: float) -> void:
		_grad(w, h, Color("#2a1a2c"), Color("#e08a4a"))
		draw_rect(Rect2(w * 0.17, h * 0.17, w * 0.74, h * 0.12), Color("#1b5fa8")) # sign band
		draw_rect(Rect2(w * 0.17, h * 0.17, w * 0.74, h * 0.12), Art.INK, false, 4.0)
		draw_string(ThemeDB.fallback_font, Vector2(w * 0.23, h * 0.275), "SBI  —", HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.11), Color("#f4f0e4"))
		draw_rect(Rect2(w * 0.17, h * 0.29, w * 0.74, h * 0.37), Color("#e3e6ec")) # the long bank front
		draw_rect(Rect2(w * 0.17, h * 0.29, w * 0.74, h * 0.37), Art.INK, false, 4.0)
		draw_rect(Rect2(w * 0.17, h * 0.29, w * 0.1, h * 0.25), Color("#c4c9d4"))
		draw_rect(Rect2(w * 0.82, h * 0.29, w * 0.05, h * 0.37), Color("#c4c9d4"))
		draw_rect(Rect2(0, h * 0.66, w, h * 0.34), Color("#3a2a2a")) # road in front
		# flames, as drawn: tall spike left, dome in the middle, small ones right, and big ones in front
		var mounds := [[0.11, 0.7, 0.1, 0.34], [0.19, 0.66, 0.07, 0.2], [0.44, 0.66, 0.2, 0.26], [0.74, 0.66, 0.07, 0.2], [0.84, 0.68, 0.1, 0.3], [0.06, 0.96, 0.14, 0.2], [0.62, 0.96, 0.09, 0.22], [0.88, 0.97, 0.3, 0.1], [0.2, 0.97, 0.14, 0.07]]
		for i in range(mounds.size()):
			_mound(Vector2(w * mounds[i][0], h * mounds[i][1]), w * mounds[i][2], h * mounds[i][3], i)

	func _mound(base: Vector2, width: float, height: float, seed_i: int) -> void:
		var pts := PackedVector2Array([Vector2(base.x - width, base.y)])
		for j in range(1, 12):
			var t := j / 12.0
			var arch := sin(t * PI)
			var jag := 0.82 + 0.18 * sin(j * 2.7 + seed_i + _clock * 7.0)
			pts.append(Vector2(base.x - width + t * width * 2.0, base.y - height * pow(arch, 1.2) * jag))
		pts.append(Vector2(base.x + width, base.y))
		draw_colored_polygon(pts, Color("#f08a2a", 0.88))
		var inner := PackedVector2Array()
		for p in pts:
			inner.append(Vector2(base.x + (p.x - base.x) * 0.55, base.y + (p.y - base.y) * 0.6))
		draw_colored_polygon(inner, Color("#ffd24a", 0.9))
		draw_polyline(pts, Art.INK, 2.5)

	func _paint_crowd(w: float, gy: float, k: float) -> void:
		var ava: Dictionary = cast.get("AVA", {})
		if ava.is_empty():
			return
		var look: Dictionary = Art.cat_look(ava.look, ava.hero)
		for i in range(16):
			var x := w * (0.02 + i * 0.062) + fposmod(sin(i * 3.7), 1.0) * 14.0
			var kk := k * (0.62 if i % 2 == 0 else 0.5)
			var y := gy - 30.0 * kk + (3.0 if i % 2 == 0 else -10.0) - absf(sin(_clock * 5.0 + i)) * 4.0
			Art.soldier(self, Vector2(x, y), Vector2(1, -0.05), ava.tint * 0.85, Color("#f2c94c"), -1, look, 0.0, false, _clock, kk)
			if i % 3 == 0: # bottle flags
				draw_line(Vector2(x + 14 * kk, y), Vector2(x + 14 * kk, y - 78 * kk), Color("#6b4a2a"), 2.0)
				draw_rect(Rect2(x + 14 * kk, y - 78 * kk, 26 * kk, 18 * kk), Color("#1f6a2f"))
				draw_rect(Rect2(x + 22 * kk, y - 76 * kk, 6 * kk, 14 * kk), Color("#9be07a"))
		if _opts.get("bottles", false): # a rain of bottles
			for i in range(14):
				var bt := fposmod(_clock * 0.9 + i * 0.13, 1.0)
				var bx := w * 0.35 + i * w * 0.035 + bt * w * 0.12
				var by := gy - h_of() * 0.5 - sin(bt * PI) * 160.0 + bt * 220.0
				draw_rect(Rect2(bx, by, 9, 24), Color("#3f9a3c"))
				draw_rect(Rect2(bx + 2, by - 7, 5, 8), Color("#2a6a2a"))

	func h_of() -> float:
		return size.y

	func _stick(at: Vector2, k: float, arms_up: bool) -> void:
		draw_circle(at + Vector2(0, -34 * k), 6.0 * k, Color("#f3ead8"))
		draw_circle(at + Vector2(0, -34 * k), 6.0 * k, Art.INK, false, 2.0)
		draw_line(at + Vector2(0, -28 * k), at + Vector2(0, -10 * k), Art.INK, 2.5)
		draw_line(at + Vector2(0, -10 * k), at + Vector2(-6 * k, 0), Art.INK, 2.5)
		draw_line(at + Vector2(0, -10 * k), at + Vector2(6 * k, 0), Art.INK, 2.5)
		draw_line(at + Vector2(0, -24 * k), at + Vector2(-9 * k, -34 * k if arms_up else -12 * k), Art.INK, 2.5)
		draw_line(at + Vector2(0, -24 * k), at + Vector2(9 * k, -34 * k if arms_up else -12 * k), Art.INK, 2.5)

	func _paint_bank(w: float, h: float, gy: float, inside: bool) -> void:
		_grad(w, h, Color("#3a5d8c"), Color("#c98a5a")) if not inside else _grad(w, h, Color("#cfd8e6"), Color("#9aa7bd"))
		var font := ThemeDB.fallback_font
		if not inside:
			draw_rect(Rect2(w * 0.12, h * 0.16, w * 0.8, h * 0.16), Color("#1b5fa8")) # SBI sign band
			draw_rect(Rect2(w * 0.12, h * 0.16, w * 0.8, h * 0.16), Art.INK, false, 4.0)
			draw_rect(Rect2(w * 0.12, h * 0.08, w * 0.3, h * 0.08), Color("#174d88"))
			draw_string(font, Vector2(w * 0.2, h * 0.3), "SBI", HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.15), Color.WHITE)
			draw_circle(Vector2(w * 0.16, h * 0.24), h * 0.05, Color("#1b9be0"))
			draw_rect(Rect2(w * 0.12, h * 0.32, w * 0.8, gy - h * 0.32), Color("#cfd8e6"))
			draw_rect(Rect2(w * 0.12, h * 0.32, w * 0.8, gy - h * 0.32), Art.INK, false, 4.0)
			draw_rect(Rect2(w * 0.5, h * 0.4, w * 0.16, gy - h * 0.4), Color("#232a3a")) # door
			draw_rect(Rect2(w * 0.2, h * 0.4, w * 0.2, h * 0.14), Color("#7fc4ee"))
			draw_rect(Rect2(w * 0.72, h * 0.4, w * 0.16, h * 0.14), Color("#7fc4ee"))
		else:
			for i in range(8):
				draw_rect(Rect2(w * (0.04 + i * 0.12), 0, 6, gy), Color("#b3bfd2"))
			draw_rect(Rect2(w * 0.7, h * 0.18, w * 0.2, gy - h * 0.18), Color("#5a6575"))
			draw_circle(Vector2(w * 0.8, h * 0.42), h * 0.09, Color("#8c97a8"))
			draw_circle(Vector2(w * 0.8, h * 0.42), h * 0.09, Art.INK, false, 3.0)
			for i in range(3):
				_stick(Vector2(w * (0.6 + i * 0.07), gy), h / 150.0, true)
		draw_rect(Rect2(0, gy, w, h - gy), Color("#2c2f3a") if not inside else Color("#8a95a8"))
		if _opts.get("cars", false):
			for cx in [0.04, 0.28]:
				var cw := w * 0.2
				var car := Rect2(w * cx, gy - h * 0.1, cw, h * 0.1)
				draw_rect(Rect2(car.position + Vector2(cw * 0.22, -h * 0.07), Vector2(cw * 0.5, h * 0.07)), Color("#dfe9f5"))
				draw_rect(car, Color("#6aa9dc"))
				draw_rect(car, Art.INK, false, 3.0)
				draw_string(font, car.position + Vector2(cw * 0.2, h * 0.07), "POLICE", HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.04), Color.WHITE)
				var on := int(_clock * 4.0) % 2 == 0
				draw_rect(Rect2(car.position + Vector2(cw * 0.34, -h * 0.085), Vector2(cw * 0.1, h * 0.018)), Color("#ff2a2a") if on else Color("#5a1010"))
				draw_rect(Rect2(car.position + Vector2(cw * 0.48, -h * 0.085), Vector2(cw * 0.1, h * 0.018)), Color("#2a6aff") if not on else Color("#102050"))
		if _opts.get("runners", false):
			for i in range(7):
				var rx := fposmod(w * 0.5 - _clock * (150.0 + i * 25.0) + i * 140.0, w * 0.9) + w * 0.05
				_stick(Vector2(rx, gy + (i % 3) * 8.0), h / 170.0, i % 2 == 0)
		if _opts.get("fire", false):
			draw_rect(Rect2(0, 0, w, h), Color(1.0, 0.45, 0.1, 0.16 + 0.04 * sin(_clock * 5.0)))
			for i in range(26):
				var bx := w * (0.05 + i * 0.037)
				var bh := h * (0.14 + 0.07 * absf(sin(_clock * 3.0 + i * 2.1))) * (1.0 if i % 4 != 0 else 1.6)
				var pts := PackedVector2Array()
				for j in range(9):
					pts.append(Vector2(bx - 34 + j * 8.5, gy - bh * (0.5 + 0.5 * sin(j * 1.9 + i)) * (1.0 - absf(j - 4) / 5.0)))
				pts.append(Vector2(bx + 34, gy))
				pts.append(Vector2(bx - 34, gy))
				draw_colored_polygon(pts, Color("#f08a2a", 0.75))
				draw_polyline(pts, Art.INK, 2.0)
			for i in range(18):
				var fx := w * (0.3 + i * 0.03)
				var fh := h * (0.06 + 0.05 * absf(sin(_clock * 6.0 + i * 1.7)))
				draw_colored_polygon(PackedVector2Array([Vector2(fx - 18, gy), Vector2(fx, gy - fh), Vector2(fx + 18, gy)]), Color("#ff7a1a", 0.85))
				draw_colored_polygon(PackedVector2Array([Vector2(fx - 9, gy), Vector2(fx, gy - fh * 0.6), Vector2(fx + 9, gy)]), Color("#ffd24a", 0.9))

	func _paint_plane_inside(w: float, h: float, gy: float) -> void:
		_grad(w, h, Color("#2a2f3a"), Color("#3c4352"))
		for i in range(6): # little round windows with clouds going past
			var wx := w * (0.08 + i * 0.16)
			draw_circle(Vector2(wx, h * 0.3), h * 0.08, Color("#8fc6ee"))
			var cx := fposmod(wx - _clock * 260.0 + i * 90.0, h * 0.16) - h * 0.08
			draw_texture_rect(Art.puff(), Rect2(wx - h * 0.08 + cx, h * 0.27, h * 0.14, h * 0.05), false, Color(1, 1, 1, 0.8))
			draw_circle(Vector2(wx, h * 0.3), h * 0.08, Art.INK, false, 4.0)
		for i in range(10): # ribs of the fuselage
			draw_rect(Rect2(w * i * 0.105, 0, 8, gy), Color("#1f242d"))
		draw_rect(Rect2(0, gy - h * 0.09, w, h * 0.04), Color("#555e70")) # bench along the wall
		draw_rect(Rect2(0, gy - h * 0.09, w, h * 0.04), Art.INK, false, 3.0)
		draw_rect(Rect2(0, gy, w, h - gy), Color("#1b1f27"))
		var pulse := 0.5 + 0.5 * sin(_clock * 6.0)
		if _opts.get("alert", false):
			draw_rect(Rect2(0, 0, w, h), Color(1, 0.1, 0.1, 0.12 * pulse))
			draw_circle(Vector2(w * 0.5, h * 0.08), 14.0, Color(1, 0.2, 0.15, 0.5 + 0.5 * pulse))
		if _opts.get("jump_light", false):
			draw_rect(Rect2(w * 0.86, h * 0.2, w * 0.1, gy - h * 0.2), Color("#e8f4ff", 0.85)) # open ramp, bright sky

	func _paint_plane_fly(w: float, h: float) -> void:
		_grad(w, h, Color("#3a6fb0"), Color("#f6c9a8"))
		for i in range(7):
			var cx := fposmod(i * 330.0 - _clock * (60.0 + i * 12.0), w + 500.0) - 250.0
			draw_texture_rect(Art.puff(), Rect2(cx, h * 0.12 + (i % 4) * h * 0.18, 420, 110), false, Color(1, 1, 1, 0.55))
		var px := w * 0.2 + fposmod(_t * w * 0.06, w * 0.7) # the plane crossing the sky
		var py := h * 0.4 + sin(_clock * 1.3) * 6.0
		var hull := PackedVector2Array([Vector2(px - 190, py), Vector2(px - 120, py - 34), Vector2(px + 120, py - 34), Vector2(px + 220, py - 6), Vector2(px + 120, py + 26), Vector2(px - 120, py + 26)])
		draw_colored_polygon(hull, Color("#4a5a43"))
		draw_polyline(hull + PackedVector2Array([hull[0]]), Art.INK, 4.0)
		draw_colored_polygon(PackedVector2Array([Vector2(px - 190, py), Vector2(px - 250, py - 70), Vector2(px - 200, py - 70), Vector2(px - 130, py - 30)]), Color("#3a4a35"))
		draw_colored_polygon(PackedVector2Array([Vector2(px - 30, py + 6), Vector2(px + 40, py + 6), Vector2(px - 40, py + 90), Vector2(px - 90, py + 90)]), Color("#3a4a35"))
		draw_circle(Vector2(px + 180, py - 12), 9.0, Color("#bfe6ff"))
		draw_rect(Rect2(px - 240, py - 6, 60, 8), Color(1, 1, 1, 0.5)) # trail
		draw_rect(Rect2(px - 330, py - 4, 90, 5), Color(1, 1, 1, 0.3))
		draw_rect(Rect2(0, h * 0.86, w, h * 0.14), Color("#d98aa8", 0.5)) # blossoms far below

	func _paint_plaza(w: float, h: float, gy: float) -> void:
		_grad(w, h, Color("#f8c9d8"), Color("#fff0e6"))
		for i in range(5): # far towers
			var tx := w * (0.08 + i * 0.22)
			draw_rect(Rect2(tx, h * 0.18 + (i % 2) * h * 0.08, w * 0.07, gy - h * 0.2), Color("#c79ab0"))
		for i in range(9): # blossom trees
			var bx := w * (0.04 + i * 0.12)
			draw_rect(Rect2(bx - 5, gy - h * 0.2, 10, h * 0.2), Color("#5a3a3a"))
			for q in range(5):
				draw_circle(Vector2(bx + (q - 2) * h * 0.04, gy - h * 0.22 - (q % 2) * h * 0.03), h * 0.06, Color("#f6a6c0", 0.95))
		draw_rect(Rect2(0, gy, w, h - gy), Color("#8b8290"))
		draw_rect(Rect2(0, gy, w, 6), Art.INK)
		if _opts.get("hole", false) or _opts.get("hole_broken", false):
			var hx := w * 0.7
			var hw := w * (0.2 if _opts.get("hole_broken", false) else 0.1)
			draw_colored_polygon(PackedVector2Array([Vector2(hx - hw, gy), Vector2(hx + hw, gy), Vector2(hx + hw * 0.7, gy + h * 0.14), Vector2(hx - hw * 0.7, gy + h * 0.14)]), Color("#0a0810"))
			draw_polyline(PackedVector2Array([Vector2(hx - hw, gy), Vector2(hx - hw * 0.7, gy + h * 0.14), Vector2(hx + hw * 0.7, gy + h * 0.14), Vector2(hx + hw, gy)]), Art.INK, 4.0)
			if _opts.get("hole_broken", false):
				for i in range(14):
					var dx := hx + sin(i * 2.3) * hw * 1.4
					var dy := gy - fposmod(_clock * 120.0 + i * 70.0, h * 0.3)
					draw_rect(Rect2(dx, dy, 10 + i % 3 * 6, 10 + i % 3 * 5), Color("#6e6672"))
				draw_texture_rect(Art.puff(), Rect2(hx - hw * 1.6, gy - h * 0.28, hw * 3.2, h * 0.3), false, Color("#cbbcc8", 0.55))
		if _opts.get("truck", false):
			var tx := w * 0.62
			draw_rect(Rect2(tx, gy - h * 0.2, w * 0.3, h * 0.17), Color("#56624a"))
			draw_rect(Rect2(tx, gy - h * 0.2, w * 0.3, h * 0.17), Art.INK, false, 4.0)
			draw_rect(Rect2(tx + w * 0.3, gy - h * 0.15, w * 0.08, h * 0.12), Color("#4a5540"))
			draw_circle(Vector2(tx + w * 0.06, gy - h * 0.02), h * 0.04, Art.INK)
			draw_circle(Vector2(tx + w * 0.25, gy - h * 0.02), h * 0.04, Art.INK)
			draw_string(ThemeDB.fallback_font, Vector2(tx + w * 0.06, gy - h * 0.09), "CONTAINMENT", HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.05), Color("#e8f0ff"))
		for i in range(40): # falling blossom petals
			var ex := fposmod(i * 131.0 + sin(_clock * 0.7 + i) * 60.0, w)
			var ey := fposmod(i * 89.0 + _clock * (40.0 + i % 5 * 14.0), h)
			draw_circle(Vector2(ex, ey), 3.0 + i % 3, Color("#ffc2d6", 0.9))

	func _paint_lab(w: float, h: float, gy: float) -> void:
		_grad(w, h, Color("#10151f"), Color("#1d2636"))
		for i in range(5):
			var tx := w * (0.1 + i * 0.2)
			var glow := 0.6 + 0.3 * sin(_clock * 2.0 + i)
			draw_rect(Rect2(tx - h * 0.07, h * 0.16, h * 0.14, gy - h * 0.16), Color(0.2, 1.0, 0.55, 0.2 * glow))
			draw_rect(Rect2(tx - h * 0.07, h * 0.16, h * 0.14, gy - h * 0.16), Color("#7fe8b8", 0.8), false, 4.0)
			draw_circle(Vector2(tx, gy - h * 0.28), h * 0.035, Color("#3d5b4a", 0.85))
			draw_rect(Rect2(tx - h * 0.03, gy - h * 0.25, h * 0.06, h * 0.16), Color("#3d5b4a", 0.85))
		draw_rect(Rect2(0, gy, w, h - gy), Color("#2b364b"))
		if _opts.get("alert", false):
			draw_rect(Rect2(0, 0, w, h), Color(1, 0.1, 0.1, 0.1 + 0.08 * sin(_clock * 6.0)))

	## A close-up of a hand holding three glowing vials of super soldier serum.
	func _paint_serum(w: float, h: float) -> void:
		_grad(w, h, Color("#05070d"), Color("#0f1a22"))
		var pulse := 0.6 + 0.3 * sin(_clock * 2.5)
		draw_circle(Vector2(w * 0.5, h * 0.42), h * 0.4, Color(0.2, 1.0, 0.5, 0.1 * pulse))
		for q in range(3):
			var vx := w * (0.4 + q * 0.1)
			var vy := h * 0.3 - (q % 2) * h * 0.03
			draw_rect(Rect2(vx - h * 0.035, vy, h * 0.07, h * 0.3), Color(0.3, 1.0, 0.55, 0.85))
			draw_rect(Rect2(vx - h * 0.035, vy, h * 0.07, h * 0.3), Art.INK, false, 4.0)
			draw_rect(Rect2(vx - h * 0.03, vy - h * 0.06, h * 0.06, h * 0.07), Color("#c9ccd2"))
			draw_rect(Rect2(vx - h * 0.02, vy + h * 0.04, h * 0.012, h * 0.18), Color(1, 1, 1, 0.5))
		var skin := Color("#e8b48a")
		draw_rect(Rect2(w * 0.32, h * 0.56, w * 0.36, h * 0.44), skin) # the palm
		draw_rect(Rect2(w * 0.32, h * 0.56, w * 0.36, h * 0.44), Art.INK, false, 4.0)
		for q in range(4): # fingers curled round the vials
			var fx := w * (0.33 + q * 0.085)
			draw_rect(Rect2(fx, h * 0.5, w * 0.08, h * 0.16), skin)
			draw_rect(Rect2(fx, h * 0.5, w * 0.08, h * 0.16), Art.INK, false, 3.0)
		draw_rect(Rect2(w * 0.2, h * 0.7, w * 0.14, h * 0.07), skin) # thumb
		draw_rect(Rect2(w * 0.2, h * 0.7, w * 0.14, h * 0.07), Art.INK, false, 3.0)

	func _grad(w: float, h: float, top: Color, bottom: Color) -> void:
		draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h), Vector2(0, h)]), PackedColorArray([top, top, bottom, bottom]))

	func _paint_bg(w: float, h: float, gy: float) -> void:
		match _bg:
			"black":
				draw_rect(Rect2(0, 0, w, h), Color.BLACK)
			"alarm":
				draw_rect(Rect2(0, 0, w, h), Color("#12060a"))
				var pulse := 0.5 + 0.5 * sin(_clock * 9.0)
				draw_rect(Rect2(0, 0, w, h), Color(1, 0.1, 0.1, 0.18 * pulse))
				draw_rect(Rect2(w * 0.4, h * 0.22, w * 0.1, h * 0.2), Color("#2a6aff"))
				draw_rect(Rect2(w * 0.5, h * 0.22, w * 0.1, h * 0.2), Color("#ff2a2a"))
				draw_rect(Rect2(w * 0.4, h * 0.22, w * 0.2, h * 0.2), Art.INK, false, 4.0)
				draw_circle(Vector2(w * 0.5, h * 0.32), h * (0.26 + 0.05 * pulse), Color(1, 0.3, 0.3, 0.07))
			"bank":
				_paint_bank(w, h, gy, false)
			"bank_inside":
				_paint_bank(w, h, gy, true)
			"sky", "sky_symbol":
				_grad(w, h, Color("#0b1030"), Color("#d2623a"))
				for i in range(40):
					draw_circle(Vector2(fposmod(i * 193.7, w), fposmod(i * 71.3, gy * 0.6)), 1.2, Color(1, 1, 1, 0.6))
				var burst := clampf(_t / 1.2, 0.0, 1.0)
				if _bg == "sky":
					var up := Vector2(w * 0.5, gy - (gy * 0.8) * burst)
					draw_line(Vector2(w * 0.5, gy), up, Color("#ffd27a"), 4.0)
					draw_circle(up, 8.0 + burst * 10.0, Color("#fff0b0"))
				else:
					draw_circle(Vector2(w * 0.5, h * 0.34), h * 0.3, Color(1.0, 0.9, 0.5, 0.18))
					draw_circle(Vector2(w * 0.46, h * 0.34), h * 0.12, Color("#f5b04a")) # cat face
					var ear := h * 0.06
					draw_colored_polygon(PackedVector2Array([Vector2(w * 0.46 - h * 0.11, h * 0.28), Vector2(w * 0.46 - h * 0.1, h * 0.14), Vector2(w * 0.46 - h * 0.02, h * 0.23)]), Color("#f5b04a"))
					draw_colored_polygon(PackedVector2Array([Vector2(w * 0.46 + h * 0.11, h * 0.28), Vector2(w * 0.46 + h * 0.1, h * 0.14), Vector2(w * 0.46 + h * 0.02, h * 0.23)]), Color("#f5b04a"))
					draw_rect(Rect2(w * 0.46 - h * 0.09, h * 0.31, h * 0.18, h * 0.04), Color("#9b4fd0"))
					draw_rect(Rect2(w * 0.58, h * 0.24, h * 0.07, h * 0.2), Color("#3f9a3c")) # bottle
					draw_rect(Rect2(w * 0.58 + h * 0.02, h * 0.17, h * 0.03, h * 0.08), Color("#2a6a2a"))
				draw_rect(Rect2(0, gy, w, h - gy), Color("#1d1624"))
			"plane_inside":
				_paint_plane_inside(w, h, gy)
			"plane_fly":
				_paint_plane_fly(w, h)
			"plaza":
				_paint_plaza(w, h, gy)
			"lab":
				_paint_lab(w, h, gy)
			"serum":
				_paint_serum(w, h)
			"street":
				_paint_bank(w, h, gy, false)
			"march":
				_paint_march(w, h, gy)
			"bank_wide":
				_paint_bank_wide(w, h)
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
