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

static func music(level := {}) -> AudioStream:
	var path := MUSIC
	if level.has("music"): # a chapter can bring its own track
		var own := "res://packs/story_mode/" + str(level.music)
		if FileAccess.file_exists(own):
			path = own
	if not FileAccess.file_exists(path):
		return null
	var s := AudioStreamMP3.new()
	s.data = FileAccess.get_file_as_bytes(path)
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

	var _ov: Control
	var _dur := 4.0
	var _flashed := {}

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = false
		_ov = Overlay.new()
		_ov.cs = self
		get_parent().add_child.call_deferred(_ov)
		tree_exiting.connect(func() -> void:
			if is_instance_valid(_ov):
				_ov.queue_free())
		_next()

	func _end() -> void:
		if _ended:
			return
		_ended = true
		finished.emit()
		if is_instance_valid(_ov):
			_ov.queue_free()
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
		_dur = float(b.get("dur", _auto if _auto > 0.0 else 4.0))
		_fade = b.get("fade", false)
		_flash = 1.0 if b.get("fx", "") == "flash" else 0.0
		_shake = 1.0 if b.get("fx", "") in ["shake", "quake"] else 0.0
		_quake = b.get("fx", "") == "quake"
		_spot = str(b.get("spot", ""))
		_opts = b
		_flashed = {}
		_shown = 0.0
		_t = 0.0

	func _click() -> void:
		if _shown < _text.length():
			_shown = _text.length()
		elif _auto <= 0.0:
			_next()

	func _process(delta: float) -> void:
		_clock += delta
		_t += delta
		_shown = minf(_text.length(), _shown + delta * 40.0)
		_flash = maxf(0.0, _flash - delta * 1.5)
		_shake = 1.0 if _quake else maxf(0.0, _shake - delta * 1.1)
		for ft in _opts.get("flashes", []): # timed white flashes inside one beat
			if _t >= float(ft) and not _flashed.has(ft):
				_flashed[ft] = true
				_flash = 1.0
				_shake = maxf(_shake, 1.0)
		if _auto > 0.0 and _t >= _auto:
			_next()
		_camera()
		queue_redraw()
		if is_instance_valid(_ov):
			_ov.queue_redraw()

	# ---------------------------------------------------------------- camera and motion helpers
	func _ease(p: float, mode := "io") -> float:
		p = clampf(p, 0.0, 1.0)
		match mode:
			"in":
				return p * p
			"out":
				return 1.0 - (1.0 - p) * (1.0 - p)
			"lin":
				return p
		return p * p * (3.0 - 2.0 * p)

	func _pair(v: Variant, fallback: float) -> Vector2:
		if v is Array and v.size() >= 2:
			return Vector2(float(v[0]), float(v[1]))
		if v is float or v is int:
			return Vector2(float(v), float(v))
		return Vector2(fallback, fallback)

	## Moves the whole picture like a film camera: push-ins, pans and tilted angles.
	func _camera() -> void:
		var cam: Dictionary = _opts.get("cam", {})
		var w := size.x
		var h := size.y
		var p := _ease(_t / maxf(0.05, _dur), str(cam.get("ease", "io")))
		var z := _pair(cam.get("z", 1.0), 1.0)
		var fx := _pair(cam.get("fx", 0.5), 0.5)
		var fy := _pair(cam.get("fy", 0.5), 0.5)
		var r := _pair(cam.get("rot", 0.0), 0.0)
		var zoom := lerpf(z.x, z.y, p)
		if _shake > 0.0:
			zoom = maxf(zoom, 1.05)
		var rot := lerpf(r.x, r.y, p)
		if absf(rot) > 0.01:
			zoom = maxf(zoom, 1.0 + absf(rot) * 0.03)
		var half := 0.5 / zoom
		var focus := Vector2(clampf(lerpf(fx.x, fx.y, p), half, 1.0 - half), clampf(lerpf(fy.x, fy.y, p), half, 1.0 - half))
		var shake_off := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 9.0 * _shake if _shake > 0.0 else Vector2.ZERO
		pivot_offset = Vector2(focus.x * w, focus.y * h)
		scale = Vector2(zoom, zoom)
		rotation = deg_to_rad(rot)
		position = Vector2(w, h) * 0.5 - pivot_offset + shake_off

	## One animated number: `key` eases towards `key_to` over the beat (after `delay`).
	func _anim(c: Dictionary, key: String, base: float) -> float:
		if not c.has(key + "_to"):
			return base
		var d := maxf(0.05, float(c.get("dur", _dur)))
		var p := _ease((_t - float(c.get("delay", 0.0))) / d, str(c.get("ease", "io")))
		return lerpf(base, float(c[key + "_to"]), p)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var gy := h * float(_opts.get("ground", 0.66))
		_paint_bg(w, h, gy)
		var k := h / 235.0
		for c: Dictionary in _chars:
			if _t < float(c.get("show_at", 0.0)) or (c.has("hide_at") and _t >= float(c.hide_at)):
				continue
			var cid := str(c.get("id", ""))
			if c.has("swap_id") and _t >= float(c.get("swap_at", 1.0)):
				cid = str(c.swap_id)
			var morph := 0.0
			if c.has("morph_to"):
				morph = clampf((_t - float(c.get("morph_from", 0.0))) / maxf(0.1, float(c.get("morph_dur", 3.0))), 0.0, 1.0)
				if morph >= 0.65:
					cid = str(c.morph_to)
			var who: Dictionary = cast.get(cid, {})
			if who.is_empty():
				continue
			var speaking: bool = cid == _who and _shown < _text.length()
			var x := w * _anim(c, "x", float(c.get("x", 0.5)))
			var csc := _anim(c, "scale", float(c.get("scale", 1.0)))
			var kk: float = k * csc
			var faces_left: bool = c.get("flip", false)
			var dim := _spot != "" and cid != _spot
			var air: float = _anim(c, "air", float(c.get("air", 0.0))) * h
			var rot := deg_to_rad(_anim(c, "rot", float(c.get("rot", 0.0))))
			var moving: bool = c.has("x_to") and _t > float(c.get("delay", 0.0)) and _t < float(c.get("delay", 0.0)) + float(c.get("dur", _dur))
			if who.get("brute", false):
				var grow := 1.0
				if c.has("morph_to"):
					grow = lerpf(0.45, 1.0, _ease((morph - 0.65) / 0.35, "out"))
				var bs: float = kk * 0.6 * grow
				var o := Vector2(x, gy - 28.0 - air)
				var frozen: bool = c.get("frozen", false) or (c.has("frozen_at") and _t >= float(c.frozen_at))
				var ph := _clock * 7.0 if (c.get("walk", false) or moving) else 0.0
				Brute.draw(self, o, -1.0 if faces_left else 1.0, ph, 0.0, 1.0 if c.get("slam", false) else 0.0, c.get("rage", false), false, bs, _clock, frozen, false)
				draw_set_transform(Vector2.ZERO)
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
			var grow_s := 1.0
			var tint: Color = who.tint * (0.4 if dim else 1.0)
			if c.has("morph_to"): # the scientist swells, his skin flushes red
				grow_s = 1.0 + 0.55 * _ease(morph / 0.65, "in")
				tint = tint.lerp(Color("#d2231f"), _ease(morph / 0.65, "in") * 0.85)
				kk *= grow_s
			tint.a = 1.0
			var at := Vector2(x, gy - 30.0 * kk - (absf(sin(_clock * 9.0)) * 3.0 * kk if speaking else 0.0))
			if c.get("run", false) or moving:
				at.y -= absf(sin(_clock * 14.0)) * 3.0 * kk
			draw_texture_rect(Art.puff(), Rect2(Vector2(x, gy) + Vector2(-28 * kk, -3 * kk), Vector2(56 * kk, 9 * kk)), false, Color(0, 0, 0, 0.6 * clampf(1.0 - air / (h * 0.5), 0.0, 1.0)))
			var aim := Vector2(-1, -0.05) if faces_left else Vector2(1, -0.05)
			var look: Dictionary = Art.cat_look(who.look, who.hero)
			at.y -= air
			if c.has("chute") and _t >= float(c.chute) and not (c.has("chute_off") and _t >= float(c.chute_off)):
				_chute(at, kk, clampf((_t - float(c.chute)) / 0.6, 0.0, 1.0))
			Art.rot_extra = rot
			var running: bool = c.get("run", false) or moving
			Art.soldier(self, at, aim, tint, Color("#f2c94c"), int(c.get("weapon", -1)), look, _clock * 14.0 if running else 0.0, false, _clock, kk, 0.25 if running else 0.0, air > 4.0 and c.get("fall", false))
			Art.rot_extra = 0.0
			draw_set_transform(Vector2.ZERO)
			_prop(str(c.get("prop", "")), at, kk, -1.0 if faces_left else 1.0)
			if c.has("mask_rise"):
				_mask_rise(at, kk, _t, float(c.mask_rise))
			if c.has("pocket"):
				_pocket(at, kk, _t - float(c.pocket))
			if c.has("inject"):
				_inject(at, kk, _t - float(c.inject), -1.0 if faces_left else 1.0)
			if morph > 0.0 and morph < 0.65: # red light and veins crawl over his body
				var a := _ease(morph / 0.65, "in")
				draw_circle(at, 46.0 * kk * (1.0 + a * 0.5), Color(1.0, 0.1, 0.05, 0.16 * a))
				for q in range(10):
					var ang := q * 0.63 + _clock * 2.0
					draw_line(at + Vector2(cos(ang), sin(ang)) * 8.0 * kk, at + Vector2(cos(ang + 0.4), sin(ang + 0.4)) * (20.0 + 14.0 * a) * kk, Color(1.0, 0.2, 0.1, 0.7 * a), 2.0 * kk)
			if c.has("beam"): # Gaba's freezing power
				var from := at + Vector2(20.0 * kk * (-1.0 if faces_left else 1.0), 0.0)
				var to := Vector2(w * float(c.beam), gy - h * 0.3)
				var ba := 0.6 + 0.3 * sin(_clock * 20.0)
				var on := clampf((_t - float(c.get("beam_at", 0.0))) / 0.3, 0.0, 1.0)
				if on > 0.0 and not (c.has("beam_off") and _t >= float(c.beam_off)):
					var tip := from.lerp(to, on)
					draw_line(from, tip, Color("#7fe8ff", 0.35), 26.0 * kk)
					draw_line(from, tip, Color("#bff6ff", ba), 10.0 * kk)
					for q in range(12):
						var pp := from.lerp(tip, fposmod(q / 12.0 + _clock * 1.5, 1.0))
						draw_circle(pp + Vector2(randf_range(-8, 8), randf_range(-8, 8)) * kk, 3.0 * kk, Color.WHITE)
		if _opts.get("crowd", false):
			_paint_crowd(w, gy, k)
		if _opts.get("cover", false):
			_paint_cover(w, h, gy)
		_effects(w, h, gy)

	## Parachute canopy that snaps open over a soldier.
	func _chute(at: Vector2, k: float, open: float) -> void:
		var r := 46.0 * k * (0.2 + 0.8 * _ease(open, "out"))
		var top := at + Vector2(0, -64.0 * k * (0.5 + 0.5 * open))
		var pts := PackedVector2Array()
		for i in range(17):
			var a := PI + PI * i / 16.0
			pts.append(top + Vector2(cos(a) * r, sin(a) * r * 0.75))
		draw_colored_polygon(pts, Color("#7a8f4a"))
		for i in range(1, 4):
			var a2 := PI + PI * i / 4.0
			draw_line(top, top + Vector2(cos(a2) * r, sin(a2) * r * 0.75), Color("#4e5e2e"), 2.0 * k)
		draw_polyline(pts, Art.INK, 3.0 * k)
		draw_line(top + Vector2(-r, 0), at + Vector2(-5 * k, -8 * k), Color("#222"), 1.5 * k)
		draw_line(top + Vector2(r, 0), at + Vector2(5 * k, -8 * k), Color("#222"), 1.5 * k)

	## A balaclava rising up the body to cover the face.
	func _mask_rise(at: Vector2, k: float, t: float, t_end: float) -> void:
		var p := _ease((t - 0.3) / maxf(0.1, t_end - 0.3), "io")
		if t >= t_end:
			return
		var pos := at.lerp(at + Vector2(0, 0), 0.0) + Vector2(16 * k, 34 * k).lerp(Vector2(2 * k, -10 * k), p)
		draw_rect(Rect2(pos + Vector2(-13, -11) * k, Vector2(26, 22) * k), Color("#f2c94c"))
		draw_rect(Rect2(pos + Vector2(-13, -11) * k, Vector2(26, 22) * k), Art.INK, false, 2.0 * k)
		draw_rect(Rect2(pos + Vector2(-9, -3) * k, Vector2(7, 3) * k), Color("#1a1d24"))
		draw_rect(Rect2(pos + Vector2(2, -3) * k, Vector2(7, 3) * k), Color("#1a1d24"))

	## Three serum bottles travelling from the hand into the chest pocket.
	func _pocket(at: Vector2, k: float, t: float) -> void:
		var p := _ease(t / 1.6, "io")
		var hand := at + Vector2(22, 6) * k
		var pocket := at + Vector2(6, 6) * k
		for q in range(3):
			var vp := hand.lerp(pocket, clampf(p * 1.4 - q * 0.15, 0.0, 1.0)) + Vector2((q - 1) * 7.0 * k * (1.0 - p), -6 * k)
			if p >= 1.0 and q > 0:
				continue
			draw_rect(Rect2(vp + Vector2(-3, -12) * k, Vector2(6, 16) * k), Color("#5cff9a", 0.95))
			draw_rect(Rect2(vp + Vector2(-2, -16) * k, Vector2(4, 5) * k), Color("#d8d8d8"))
		if p >= 1.0:
			draw_circle(pocket, 9.0 * k * (1.0 + 0.3 * sin(_clock * 5.0)), Color(0.3, 1.0, 0.55, 0.25))

	## A syringe swinging to the neck and emptying.
	func _inject(at: Vector2, k: float, t: float, f: float) -> void:
		var p := _ease(t / 0.9, "in")
		var neck := at + Vector2(6 * f, -14) * k
		var from := at + Vector2(28 * f, 2) * k
		var tip := from.lerp(neck, p)
		draw_line(tip + Vector2(18 * f, -8) * k, tip, Color("#dfe9f5"), 5.0 * k)
		draw_line(tip, tip - Vector2(4 * f, -1) * k, Color("#999"), 2.0 * k)
		var plunger := clampf((t - 0.9) / 0.8, 0.0, 1.0)
		draw_line(tip + Vector2((18 - plunger * 9) * f, -8 + plunger * 4) * k, tip + Vector2(8 * f, -3) * k, Color("#ff3a2a"), 3.0 * k)
		if plunger > 0.0: # the serum glows as it goes in
			draw_circle(neck, (8.0 + 20.0 * plunger) * k, Color(0.3, 1.0, 0.5, 0.3 * (1.0 - plunger * 0.4)))

	## Particle bursts and shock rings listed in the beat.
	func _effects(w: float, h: float, gy: float) -> void:
		for bst: Dictionary in _opts.get("bursts", []):
			var age := _t - float(bst.get("t", 0.0))
			if age < 0.0 or age > 1.8:
				continue
			var o := Vector2(w * float(bst.get("x", 0.5)), h * float(bst.get("y", 0.6)))
			var col := Color(str(bst.get("color", "#d8c7a0")))
			var sp := float(bst.get("speed", 1.0)) * h
			for i in range(int(bst.get("n", 30))):
				var ang := i * 2.39996 + float(bst.get("spread", 0.0))
				var v := sp * (0.25 + fmod(i * 0.37, 1.0) * 0.8)
				var dir := Vector2(cos(ang), sin(ang) * float(bst.get("flat", 0.7)) - float(bst.get("up", 0.4)))
				var pos := o + dir * v * age + Vector2(0, 340.0 * age * age) * float(bst.get("grav", 1.0)) * h / 720.0
				col.a = clampf(1.0 - age / 1.8, 0.0, 1.0)
				var sz := (3.0 + (i % 4) * 2.5) * float(bst.get("size", 1.0)) * h / 720.0
				draw_rect(Rect2(pos - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), col)
		for rg: Dictionary in _opts.get("rings", []):
			var ag := _t - float(rg.get("t", 0.0))
			if ag < 0.0 or ag > 1.2:
				continue
			var rc := Color(str(rg.get("color", "#ffffff")))
			rc.a = 0.8 * (1.0 - ag / 1.2)
			draw_arc(Vector2(w * float(rg.get("x", 0.5)), h * float(rg.get("y", 0.66))), ag * w * 0.7, 0.0, TAU, 48, rc, 10.0 * (1.0 - ag / 1.2) + 2.0)

	## Letterbox, titles, subtitles and fades: drawn on a separate layer so the camera never moves them.
	func _draw_hud(o: Control) -> void:
		var w := o.size.x
		var h := o.size.y
		var bar := h * 0.1
		o.draw_rect(Rect2(0, 0, w, bar), Color.BLACK)
		o.draw_rect(Rect2(0, h - bar, w, bar), Color.BLACK)
		var font := ThemeDB.fallback_font
		if _title != "":
			var a := clampf(_t / 0.8, 0.0, 1.0)
			o.draw_string(font, Vector2(0, h * 0.46), _title, HORIZONTAL_ALIGNMENT_CENTER, w, int(h * 0.12), Color(1.0, 0.82, 0.25, a))
			o.draw_string(font, Vector2(0, h * 0.56), _sub, HORIZONTAL_ALIGNMENT_CENTER, w, int(h * 0.05), Color(0.9, 0.93, 1.0, a))
		if _text != "":
			var box := Rect2(w * 0.06, h * 0.71, w * 0.88, h * 0.19)
			o.draw_rect(box, Color(0.04, 0.06, 0.12, 0.88))
			o.draw_rect(box, Color("#ffd23f"), false, 3.0)
			var speaker: String = str(cast.get(_who, {}).get("name", _who)) if _who != "" else ""
			if speaker != "":
				o.draw_string(font, box.position + Vector2(18, 30), speaker, HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.036), Color("#ffd23f"))
			o.draw_multiline_string(font, box.position + Vector2(18, 64 if speaker != "" else 38), _text.substr(0, int(_shown)), HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 36, int(h * 0.036), 3, Color("#f2f6ff"))
			if _shown >= _text.length() and int(_clock * 2.0) % 2 == 0:
				o.draw_string(font, box.end - Vector2(48, 14), ">>", HORIZONTAL_ALIGNMENT_LEFT, -1, int(h * 0.035), Color("#ffd23f"))
		if _fade:
			o.draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, clampf(1.0 - _t / 0.7, 0.0, 1.0)))
		if _flash > 0.0:
			o.draw_rect(Rect2(0, 0, w, h), Color(1, 1, 1, _flash))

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

	## A close-up of a hand holding three glowing vials of super soldier serum.
	func _paint_plane_inside(w: float, h: float, gy: float) -> void:
		_grad(w, h, Color("#2a2f3a"), Color("#3c4352"))
		for i in range(6): # little round windows with clouds going past
			var wx := w * (0.08 + i * 0.13)
			draw_circle(Vector2(wx, h * 0.3), h * 0.08, Color("#8fc6ee"))
			var cx := fposmod(wx - _clock * 260.0 + i * 90.0, h * 0.16) - h * 0.08
			draw_texture_rect(Art.puff(), Rect2(wx - h * 0.08 + cx, h * 0.27, h * 0.14, h * 0.05), false, Color(1, 1, 1, 0.8))
			draw_circle(Vector2(wx, h * 0.3), h * 0.08, Art.INK, false, 4.0)
		for i in range(10): # ribs of the fuselage
			draw_rect(Rect2(w * i * 0.105, 0, 8, gy), Color("#1f242d"))
		draw_rect(Rect2(0, gy - h * 0.09, w * 0.78, h * 0.04), Color("#555e70")) # bench along the wall
		draw_rect(Rect2(0, gy - h * 0.09, w * 0.78, h * 0.04), Art.INK, false, 3.0)
		draw_rect(Rect2(0, gy, w, h - gy), Color("#1b1f27"))
		var pulse := 0.5 + 0.5 * sin(_clock * 6.0)
		if _opts.get("alert", false):
			draw_rect(Rect2(0, 0, w, h), Color(1, 0.1, 0.1, 0.12 * pulse))
			draw_circle(Vector2(w * 0.5, h * 0.08), 14.0, Color(1, 0.2, 0.15, 0.5 + 0.5 * pulse))
		if _opts.get("ramp", false): # the back ramp opens onto bright sky
			var open := _ease(_t / 1.2, "out")
			var rx := w * (1.0 - 0.2 * open)
			draw_rect(Rect2(rx, h * 0.14, w - rx + 4, gy - h * 0.14), Color("#bfe2ff"))
			for i in range(14): # wind streaks
				var yy := h * (0.16 + fposmod(i * 0.137, 0.5))
				var xx := fposmod(w - _clock * (900.0 + i * 70.0) + i * 211.0, w * 0.25)
				draw_rect(Rect2(w - xx, yy, 60 + i % 4 * 30, 3), Color(1, 1, 1, 0.8))
			draw_rect(Rect2(rx - 6, h * 0.14, 8, gy - h * 0.14), Art.INK)
			var green := int(_clock * 3.0) % 2 == 0
			draw_circle(Vector2(w * 0.74, h * 0.16), 12.0, Color("#3fe08a") if green else Color("#1d4a33"))

	## Freefall: clouds rush upward, wind streaks, the blossom city rising from below.
	func _paint_skydive(w: float, h: float) -> void:
		_grad(w, h, Color("#2b5aa8"), Color("#9ec8f0"))
		var rush := float(_opts.get("rush", 700.0))
		for i in range(9):
			var cy := h + 200.0 - fposmod(i * 190.0 + _t * rush + i * 40.0, h + 400.0)
			var cx := fposmod(i * 271.0, w)
			draw_texture_rect(Art.puff(), Rect2(cx - 200, cy, 420 + i % 3 * 90, 120), false, Color(1, 1, 1, 0.7))
		for i in range(26): # streaks
			var sx := fposmod(i * 97.0, w)
			var sy := h - fposmod(i * 133.0 + _t * rush * 2.2, h + 200.0)
			draw_rect(Rect2(sx, sy, 2, 70 + i % 5 * 30), Color(1, 1, 1, 0.5))
		var rise := float(_opts.get("ground", 0.0)) # 0 = not in sight, 1 = filling the lower third
		if rise > 0.0:
			var g := _ease(_t / maxf(0.5, _dur), "in") * rise
			var top := h * (1.1 - 0.4 * g)
			draw_rect(Rect2(0, top, w, h - top + 10), Color("#8b8290"))
			for i in range(16):
				var tx := w * (i + 0.5) / 16.0
				draw_circle(Vector2(tx, top + 6), h * (0.02 + 0.05 * g), Color("#f6a6c0"))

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

	## Where the hole sits on the plaza, so the ground cover matches it.
	func _hole_geo(w: float) -> Vector2:
		var broken: bool = _opts.get("hole_broken", false)
		return Vector2(w * 0.7, w * (0.2 if broken else 0.1))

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
			var geo := _hole_geo(w)
			var hx := geo.x
			var hw := geo.y
			draw_colored_polygon(PackedVector2Array([Vector2(hx - hw, gy), Vector2(hx + hw, gy), Vector2(hx + hw * 0.7, h), Vector2(hx - hw * 0.7, h)]), Color("#0a0810"))
			draw_polyline(PackedVector2Array([Vector2(hx - hw, gy), Vector2(hx - hw * 0.7, h)]), Art.INK, 4.0)
			draw_polyline(PackedVector2Array([Vector2(hx + hw, gy), Vector2(hx + hw * 0.7, h)]), Art.INK, 4.0)
			if _opts.get("hole_broken", false):
				for i in range(14):
					var dx := hx + sin(i * 2.3) * hw * 1.4
					var dy := gy - fposmod(_clock * 120.0 + i * 70.0, h * 0.3)
					draw_rect(Rect2(dx, dy, 10 + i % 3 * 6, 10 + i % 3 * 5), Color("#6e6672"))
				draw_texture_rect(Art.puff(), Rect2(hx - hw * 1.6, gy - h * 0.28, hw * 3.2, h * 0.3), false, Color("#cbbcc8", 0.55))
		if _opts.get("cracks", false): # the ground splits outward from the hole
			var geo2 := _hole_geo(w)
			var grow := _ease(_t / maxf(0.5, _dur), "in")
			for i in range(9):
				var dirx := -1.0 if i % 2 == 0 else 1.0
				var len := (0.05 + (i % 5) * 0.05) * w * grow
				var start := Vector2(geo2.x + dirx * geo2.y * 0.9, gy + 4)
				var pts := PackedVector2Array([start])
				for s in range(1, 5):
					pts.append(start + Vector2(dirx * len * s / 4.0, (s % 2) * 7.0 * (1 + i % 3) + s * 5.0))
				draw_polyline(pts, Art.INK, 3.0)
			var lift := sin(_t * 30.0) * 4.0 * grow # the ground trembles
			draw_rect(Rect2(geo2.x - geo2.y, gy - 6 - lift, geo2.y * 2.0, 8), Color("#a39aa8"))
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

	## Re-paints the ground beside the hole so whatever is "below" (the hulk rising) is hidden.
	func _paint_cover(w: float, h: float, gy: float) -> void:
		var geo := _hole_geo(w)
		draw_rect(Rect2(-200, gy, geo.x - geo.y + 200, h), Color("#8b8290"))
		draw_rect(Rect2(geo.x + geo.y, gy, w - geo.x - geo.y + 200, h), Color("#8b8290"))
		draw_rect(Rect2(-200, gy, geo.x - geo.y + 200, 6), Art.INK)
		draw_rect(Rect2(geo.x + geo.y, gy, w - geo.x - geo.y + 200, 6), Art.INK)

	func _paint_lab(w: float, h: float, gy: float) -> void:
		_grad(w, h, Color("#10151f"), Color("#1d2636"))
		var off := float(_opts.get("scroll", 0.0)) * _t * w
		for i in range(6):
			var tx := fposmod(w * (0.1 + i * 0.2) - off, w * 1.2) - w * 0.1
			var glow := 0.6 + 0.3 * sin(_clock * 2.0 + i)
			draw_rect(Rect2(tx - h * 0.07, h * 0.16, h * 0.14, gy - h * 0.16), Color(0.2, 1.0, 0.55, 0.2 * glow))
			draw_rect(Rect2(tx - h * 0.07, h * 0.16, h * 0.14, gy - h * 0.16), Color("#7fe8b8", 0.8), false, 4.0)
			draw_circle(Vector2(tx, gy - h * 0.28), h * 0.035, Color("#3d5b4a", 0.85))
			draw_rect(Rect2(tx - h * 0.03, gy - h * 0.25, h * 0.06, h * 0.16), Color("#3d5b4a", 0.85))
		draw_rect(Rect2(0, gy, w, h - gy), Color("#2b364b"))
		if _opts.has("table_x"): # the serum table
			var tx2 := w * float(_opts.table_x)
			draw_rect(Rect2(tx2 - w * 0.08, gy - h * 0.13, w * 0.16, h * 0.04), Color("#596680"))
			draw_rect(Rect2(tx2 - w * 0.07, gy - h * 0.09, 10, h * 0.09), Color("#3a465c"))
			draw_rect(Rect2(tx2 + w * 0.07 - 10, gy - h * 0.09, 10, h * 0.09), Color("#3a465c"))
			var left := 3
			for tk in _opts.get("take_at", []):
				if _t >= float(tk):
					left -= 1
			for q in range(left):
				var vx := tx2 + (q - 1) * w * 0.035
				draw_circle(Vector2(vx, gy - h * 0.2), h * 0.05, Color(0.3, 1.0, 0.55, 0.18 + 0.1 * sin(_clock * 4.0 + q)))
				draw_rect(Rect2(vx - 6, gy - h * 0.205, 12, h * 0.075), Color(0.3, 1.0, 0.55, 0.95))
				draw_rect(Rect2(vx - 4, gy - h * 0.225, 8, h * 0.025), Color("#c9ccd2"))
		if _opts.get("collapse", false): # the lab falls apart: sparks, dust, falling chunks
			for i in range(18):
				var dx := fposmod(i * 211.0 + _t * 40.0, w)
				var dy := fposmod(i * 97.0 + _t * (300.0 + i % 4 * 80.0), h)
				draw_rect(Rect2(dx, dy, 8 + i % 3 * 6, 8 + i % 4 * 5), Color("#5a6478"))
			for i in range(8):
				var sx := fposmod(i * 317.0 + _clock * 200.0, w)
				draw_circle(Vector2(sx, h * 0.12 + (i % 3) * 20.0), 3.0 + sin(_clock * 30.0 + i) * 2.0, Color("#ffd86a"))
		if _opts.get("alert", false):
			draw_rect(Rect2(0, 0, w, h), Color(1, 0.1, 0.1, 0.1 + 0.08 * sin(_clock * 6.0)))

	## A vertical shaft with a ladder, rubble and light coming from far above.
	func _paint_shaft(w: float, h: float) -> void:
		_grad(w, h, Color("#3a3340"), Color("#0e0b12"))
		for i in range(12):
			var yy := fposmod(i * h * 0.12, h)
			draw_rect(Rect2(0, yy, w * 0.3, h * 0.05), Color("#4b4254"))
			draw_rect(Rect2(w * 0.7, yy + h * 0.04, w * 0.3, h * 0.05), Color("#4b4254"))
		var lit := float(_opts.get("light", 0.3))
		draw_rect(Rect2(w * 0.4, 0, w * 0.2, h * 0.3), Color(1.0, 0.95, 0.85, 0.35 * lit)) # daylight from the hole
		draw_rect(Rect2(w * 0.3, 0, w * 0.4, h * 0.16), Color(1.0, 0.95, 0.85, 0.5 * lit))
		draw_rect(Rect2(w * 0.47, 0, 8, h), Color("#6e6f7a")) # ladder rails
		draw_rect(Rect2(w * 0.53, 0, 8, h), Color("#6e6f7a"))
		for i in range(24):
			draw_rect(Rect2(w * 0.47, i * h * 0.05, w * 0.06 + 8, 6), Color("#8a8b98"))
		for i in range(12): # falling rocks
			var rx := w * (0.3 + fposmod(i * 0.173, 0.4))
			var ry := fposmod(i * 131.0 + _clock * (400.0 + i * 40.0), h)
			draw_rect(Rect2(rx, ry, 10 + i % 3 * 6, 10 + i % 3 * 6), Color("#6e6672"))

	## Extreme close-up: two eyes opening and turning red.
	func _paint_eyes(w: float, h: float) -> void:
		draw_rect(Rect2(0, 0, w, h), Color.BLACK)
		var p := _ease(_t / maxf(0.5, _dur), "io")
		var beat := 0.5 + 0.5 * sin(_clock * 9.0) # heartbeat
		var open := _ease(_t / 0.8, "out")
		var col := Color("#6b4a2a").lerp(Color("#ff2a1c"), p)
		for side in [-1.0, 1.0]:
			var c := Vector2(w * 0.5 + side * w * 0.17, h * 0.45)
			draw_circle(c, h * 0.3 * (0.6 + 0.4 * p) * (1.0 + 0.05 * beat), Color(1.0, 0.1, 0.05, 0.15 * p))
			var rx := w * 0.13
			var ry := h * 0.17 * open
			var pts := PackedVector2Array()
			for i in range(25):
				var a := TAU * i / 24.0
				pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
			draw_colored_polygon(pts, Color("#f2e6e0").lerp(Color("#ffd0c8"), p))
			draw_circle(c, minf(ry, rx * 0.6) * (0.8 + 0.2 * beat), col)
			draw_circle(c, minf(ry, rx * 0.6) * 0.38 * (1.0 - 0.3 * p), Color.BLACK)
			draw_circle(c + Vector2(-8, -8), 8.0, Color(1, 1, 1, 0.8))
			draw_polyline(pts + PackedVector2Array([pts[0]]), Art.INK, 5.0)
			for v in range(9): # red veins crawl in from the edges
				var va := PI * (0.1 + v * 0.1) * (1.0 if side < 0 else -1.0) + (PI if side > 0 else 0.0)
				var root := c + Vector2(cos(va), sin(va) * 0.6) * rx * 1.05
				var tip := root + Vector2(cos(va), sin(va) * 0.6) * w * 0.05 * p
				draw_line(root, tip, Color(0.9, 0.05, 0.05, 0.8 * p), 3.0)

	## Close-up of a hand with three vials; with `pick` the vials are lifted into the fist.
	func _paint_serum(w: float, h: float) -> void:
		_grad(w, h, Color("#05070d"), Color("#0f1a22"))
		var pulse := 0.6 + 0.3 * sin(_clock * 2.5)
		draw_circle(Vector2(w * 0.5, h * 0.42), h * 0.4, Color(0.2, 1.0, 0.5, 0.1 * pulse))
		var pick: bool = _opts.get("pick", false)
		var hand := _ease((_t - 0.2) / 1.2, "out") if pick else 1.0
		var curl := _ease((_t - 2.6) / 1.0, "io") if pick else 1.0
		if pick: # the rack the vials stand in
			draw_rect(Rect2(w * 0.33, h * 0.8, w * 0.34, h * 0.05), Color("#3a465c"))
		for q in range(3):
			var vx := w * (0.4 + q * 0.1)
			var lift := _ease((_t - (1.2 + q * 0.4)) / 0.7, "out") if pick else 1.0
			var vy := lerpf(h * 0.52, h * 0.3 - (q % 2) * h * 0.03, lift)
			draw_rect(Rect2(vx - h * 0.035, vy, h * 0.07, h * 0.3), Color(0.3, 1.0, 0.55, 0.85))
			draw_rect(Rect2(vx - h * 0.035, vy, h * 0.07, h * 0.3), Art.INK, false, 4.0)
			draw_rect(Rect2(vx - h * 0.03, vy - h * 0.06, h * 0.06, h * 0.07), Color("#c9ccd2"))
			draw_rect(Rect2(vx - h * 0.02, vy + h * 0.04, h * 0.012, h * 0.18), Color(1, 1, 1, 0.5))
		var skin := Color("#e8b48a")
		var base := h * (1.0 - 0.44 * hand) + h * 0.0
		draw_rect(Rect2(w * 0.32, base, w * 0.36, h * 0.44), skin) # the palm
		draw_rect(Rect2(w * 0.32, base, w * 0.36, h * 0.44), Art.INK, false, 4.0)
		for q in range(4): # fingers curl round the vials
			var fx := w * (0.33 + q * 0.085)
			var fy := base - h * 0.06 * (1.0 - curl)
			draw_rect(Rect2(fx, fy - h * 0.06 * curl, w * 0.08, h * 0.16), skin)
			draw_rect(Rect2(fx, fy - h * 0.06 * curl, w * 0.08, h * 0.16), Art.INK, false, 3.0)
		draw_rect(Rect2(w * 0.2, base + h * 0.14, w * 0.14, h * 0.07), skin) # thumb
		draw_rect(Rect2(w * 0.2, base + h * 0.14, w * 0.14, h * 0.07), Art.INK, false, 3.0)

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
			"skydive":
				_paint_skydive(w, h)
			"shaft":
				_paint_shaft(w, h)
			"eyes":
				_paint_eyes(w, h)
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


## The letterbox, subtitles and the SKIP button, drawn above the (moving) camera picture.
class Overlay extends Control:
	var cs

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
		skip.pressed.connect(func() -> void:
			if is_instance_valid(cs):
				cs._end())
		add_child(skip)

	func _draw() -> void:
		if is_instance_valid(cs):
			cs._draw_hud(self)

	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed) or (e is InputEventKey and e.pressed and e.keycode in [KEY_SPACE, KEY_ENTER]):
			accept_event()
			if is_instance_valid(cs):
				cs._click()
