extends Control
## Animated lobby backgrounds. Each background is two stacked layers: the solid picture and an
## additive glow layer (aurora, halos, sparkles) that the bloom shader then lifts.

const Art := preload("res://scripts/art.gd")

var look := "winter"
var glow_layer := false
var time := 0.0

static func build(kind: String, bloom_quality: int) -> Control:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for glow in [false, true]:
		var layer := new()
		layer.look = kind
		layer.glow_layer = glow
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if glow:
			var m := CanvasItemMaterial.new()
			m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			layer.material = m
		holder.add_child(layer)
	if bloom_quality > 0:
		holder.add_child(preload("res://scripts/postfx.gd").make_rect(bloom_quality, kind == "frozen"))
	return holder

func _process(delta: float) -> void:
	time += delta
	queue_redraw()

func _draw() -> void:
	if look == "frozen":
		_frozen()
	elif look == "neon":
		_neon()
	else:
		_winter()

func _sky(top: Color, mid: Color, bottom: Color) -> void:
	var w := size.x
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, h * 0.55), Vector2(0, h * 0.55)]), PackedColorArray([top, top, mid, mid]))
	draw_polygon(PackedVector2Array([Vector2(0, h * 0.55), Vector2(w, h * 0.55), Vector2(w, h), Vector2(0, h)]), PackedColorArray([mid, mid, bottom, bottom]))

func _ridge(base: float, amp: float, seed_v: float, color: Color, cap: Color) -> void:
	var w := size.x
	var h := size.y
	var pts := PackedVector2Array([Vector2(0, h)])
	var tops := PackedVector2Array()
	for i in range(0, 33):
		var x := w * i / 32.0
		var y := base - absf(sin(i * 0.9 + seed_v)) * amp - absf(sin(i * 2.3 + seed_v * 1.7)) * amp * 0.35
		pts.append(Vector2(x, y))
		tops.append(Vector2(x, y))
	pts.append(Vector2(w, h))
	draw_colored_polygon(pts, color)
	if cap.a > 0.0:
		for i in range(tops.size() - 1):
			if tops[i].y < base - amp * 0.55:
				draw_line(tops[i], tops[i + 1], Color(cap, 0.55), 3.0)

func _pine(at: Vector2, s: float, color: Color, snow: Color) -> void:
	for k in range(4):
		var y := at.y - s * (0.35 + k * 0.3)
		var half := s * (0.5 - k * 0.1)
		draw_colored_polygon(PackedVector2Array([Vector2(at.x - half, y + s * 0.3), Vector2(at.x, y - s * 0.3), Vector2(at.x + half, y + s * 0.3)]), color)
		draw_colored_polygon(PackedVector2Array([Vector2(at.x - half * 0.55, y + s * 0.02), Vector2(at.x, y - s * 0.3), Vector2(at.x + half * 0.55, y + s * 0.02)]), snow)

func _winter() -> void:
	var w := size.x
	var h := size.y
	var t := time
	if not glow_layer:
		_sky(Color("#050c24"), Color("#12386a"), Color("#2c6e94"))
		for i in range(70): # stars
			var sx := fposmod(i * 137.5, w)
			var sy := fposmod(i * 61.8, h * 0.5)
			var a := 0.35 + 0.5 * sin(t * (1.0 + (i % 5) * 0.4) + i)
			draw_circle(Vector2(sx, sy), 1.0 + (i % 3) * 0.5, Color(1, 1, 1, clampf(a, 0.05, 1.0)))
		draw_circle(Vector2(w * 0.8, h * 0.2), 40.0, Color("#eaf6ff"))
		draw_circle(Vector2(w * 0.8 + 12, h * 0.2 - 8), 36.0, Color("#cfe6f8"))
		_ridge(h * 0.62, 150.0, 0.5, Color("#3a5f88"), Color("#e8f6ff"))
		_ridge(h * 0.72, 105.0, 2.1, Color("#27466d"), Color("#cfe8fa"))
		for i in range(11):
			_pine(Vector2(w * (0.04 + i * 0.095) + sin(i * 3.1) * 20.0, h * 0.84 + (i % 3) * 8.0), 70.0 + (i % 4) * 18.0, Color("#0d2f3f"), Color("#e3f4ff"))
		_ridge(h * 0.92, 40.0, 4.0, Color("#dff1ff"), Color(0, 0, 0, 0))
		draw_rect(Rect2(0, h * 0.96, w, h * 0.04 + 1.0), Color("#f4fbff"))
		for i in range(7): # ice crystals on the ground
			var cx := w * (0.1 + i * 0.14)
			var cy := h * 0.95
			var ch := 34.0 + (i % 3) * 16.0
			draw_colored_polygon(PackedVector2Array([Vector2(cx - 10, cy), Vector2(cx, cy - ch), Vector2(cx + 10, cy)]), Color("#8fdcff"))
			draw_colored_polygon(PackedVector2Array([Vector2(cx + 6, cy), Vector2(cx + 20, cy - ch * 0.6), Vector2(cx + 26, cy)]), Color("#b8ecff"))
		return
	# additive glow layer
	draw_texture_rect(Art.puff(), Rect2(w * 0.8 - 190, h * 0.2 - 190, 380, 380), false, Color(0.55, 0.75, 1.0, 0.45 + 0.08 * sin(t * 0.8)))
	var cols := [Color(0.2, 1.0, 0.55), Color(0.25, 0.8, 1.0), Color(0.7, 0.4, 1.0)]
	for r in range(3):
		var step := 36.0
		var x := 0.0
		var prev := Vector2.ZERO
		var first := true
		while x <= w + step:
			var wave := sin(x * 0.006 + t * (0.35 + r * 0.12) + r * 2.0) * 45.0 + sin(x * 0.013 - t * 0.5 + r) * 20.0
			var y := h * (0.2 + r * 0.07) + wave
			var hh := 150.0 + 50.0 * sin(x * 0.01 + t * 0.4 + r)
			var a := (0.22 + 0.1 * sin(x * 0.008 + t * 0.6 + r * 1.3)) * (1.0 - r * 0.15)
			var col: Color = cols[r]
			if not first:
				draw_polygon(PackedVector2Array([prev, Vector2(x, y), Vector2(x, y + hh), Vector2(prev.x, prev.y + hh)]), PackedColorArray([Color(col, a), Color(col, a), Color(col, 0.0), Color(col, 0.0)]))
			prev = Vector2(x, y)
			first = false
			x += step
	for i in range(60): # glowing snowfall
		var depth := 0.4 + (i % 4) * 0.2
		var fx := fposmod(i * 73.0 + sin(t * 0.7 + i) * 28.0 + t * 8.0, w + 40.0) - 20.0
		var fy := fposmod(i * 41.0 + t * (28.0 + depth * 50.0), h + 20.0) - 10.0
		draw_texture_rect(Art.puff(), Rect2(fx - 6 * depth, fy - 6 * depth, 12 * depth, 12 * depth), false, Color(0.85, 0.95, 1.0, 0.75))
	for i in range(7): # ice crystal glow + glints
		var cx := w * (0.1 + i * 0.14) + 10.0
		var cy := h * 0.95 - 30.0
		var pulse := 0.5 + 0.5 * sin(t * 2.0 + i * 1.3)
		draw_texture_rect(Art.puff(), Rect2(cx - 50, cy - 50, 100, 100), false, Color(0.4, 0.85, 1.0, 0.2 + 0.25 * pulse))
		var g := 6.0 + 8.0 * pulse
		draw_line(Vector2(cx - g, cy - 10), Vector2(cx + g, cy - 10), Color(1, 1, 1, 0.8 * pulse), 2.0)
		draw_line(Vector2(cx, cy - 10 - g), Vector2(cx, cy - 10 + g), Color(1, 1, 1, 0.8 * pulse), 2.0)
	draw_texture_rect(Art.puff(), Rect2(-100, h * 0.88, w + 200, h * 0.3), false, Color(0.5, 0.85, 1.0, 0.18))

func _neon() -> void:
	var w := size.x
	var h := size.y
	var t := time
	if not glow_layer:
		_sky(Color("#07030f"), Color("#1a0b33"), Color("#2a0f4a"))
		draw_rect(Rect2(0, h * 0.78, w, h * 0.22), Color("#0b0618"))
		return
	var horizon := h * 0.78
	for i in range(14): # perspective grid
		var x := w * 0.5 + (i - 6.5) * w * 0.16
		draw_line(Vector2(w * 0.5 + (i - 6.5) * 20.0, horizon), Vector2(x, h), Color(0.9, 0.2, 1.0, 0.55), 2.0)
	for j in range(8):
		var f := fposmod(float(j) / 8.0 + t * 0.08, 1.0)
		var y := horizon + f * f * (h - horizon)
		draw_line(Vector2(0, y), Vector2(w, y), Color(0.2, 0.9, 1.0, 0.5), 2.0)
	draw_texture_rect(Art.puff(), Rect2(w * 0.5 - 260, horizon - 260, 520, 520), false, Color(1.0, 0.25, 0.8, 0.35 + 0.1 * sin(t)))
	for k in range(2): # twin portals
		var px := w * (0.18 if k == 0 else 0.82)
		var col := Color(0.2, 0.6, 1.0) if k == 0 else Color(1.0, 0.2, 0.8)
		draw_texture_rect(Art.puff(), Rect2(px - 90, h * 0.5 - 130, 180, 260), false, Color(col, 0.5 + 0.15 * sin(t * 2.0 + k)))
		draw_arc(Vector2(px, h * 0.5), 70.0, 0, TAU, 40, Color(col, 0.95), 4.0)

# ---------------------------------------------------------------- Frozen Falls (the picture, brought to life)

const FROZEN_IMG := "res://assets/lobby_frozen.jpg"
var _pic: Texture2D

func _cover() -> Dictionary:
	if _pic == null:
		_pic = load(FROZEN_IMG)
	var zoom := 1.06 + 0.02 * sin(time * 0.12)
	var k := maxf(size.x / 1672.0, size.y / 941.0) * zoom
	var pan := Vector2(sin(time * 0.09) * 14.0, cos(time * 0.07) * 6.0)
	return {"k": k, "pan": pan}

func _at(u: float, v: float) -> Vector2:
	var c := _cover()
	return size * 0.5 + Vector2((u - 0.5) * 1672.0, (v - 0.5) * 941.0) * float(c.k) + (c.pan as Vector2)

func _glow(u: float, v: float, r: float, col: Color) -> void:
	var k: float = _cover().k
	var p := _at(u, v)
	draw_texture_rect(Art.puff(), Rect2(p - Vector2(r, r) * k, Vector2(r, r) * 2.0 * k), false, col)

func _frozen() -> void:
	var t := time
	var w := size.x
	var h := size.y
	if not glow_layer:
		var c := _cover()
		var k: float = c.k
		var ds := Vector2(1672.0, 941.0) * k
		draw_texture_rect(_pic, Rect2(size * 0.5 - ds * 0.5 + (c.pan as Vector2), ds), false)
		# drifting cold cloud banks high in the sky
		for i in range(4):
			var cx := fposmod(i * 520.0 + t * (9.0 + i * 3.0), w + 700.0) - 350.0
			draw_texture_rect(Art.puff(), Rect2(cx - 280, h * (0.03 + i * 0.045) - 50, 560, 150), false, Color(0.75, 0.86, 1.0, 0.13))
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h * 0.25), Vector2(0, h * 0.25)]), PackedColorArray([Color(0, 0.03, 0.1, 0.5), Color(0, 0.03, 0.1, 0.5), Color(0, 0.03, 0.1, 0.0), Color(0, 0.03, 0.1, 0.0)]))
		# darken the top and bottom a little so titles and buttons read well
		draw_polygon(PackedVector2Array([Vector2(0, h * 0.7), Vector2(w, h * 0.7), Vector2(w, h), Vector2(0, h)]), PackedColorArray([Color(0, 0.03, 0.1, 0.0), Color(0, 0.03, 0.1, 0.0), Color(0, 0.03, 0.1, 0.5), Color(0, 0.03, 0.1, 0.5)]))
		# snowfall: three depths, gusting wind
		var gust := sin(t * 0.35) * 40.0 + sin(t * 0.9) * 14.0 + 30.0
		for i in range(150):
			var depth := 0.35 + float(i % 5) * 0.2 # 0.35 far .. 1.15 near
			var speed := 24.0 + depth * 70.0
			var fx := fposmod(i * 53.7 + sin(t * (0.6 + depth * 0.3) + i) * 22.0 * depth + gust * depth * t * 0.0 + t * gust * 0.35 * depth, w + 80.0) - 40.0
			var fy := fposmod(i * 37.3 + t * speed, h + 40.0) - 20.0
			var r := 1.6 + depth * 2.4
			var a := 0.35 + depth * 0.4
			if i % 17 == 0: # big blurry foreground flakes
				r = 9.0 + (i % 4) * 3.0
				a = 0.22
				fy = fposmod(i * 29.0 + t * 120.0, h + 80.0) - 40.0
			draw_texture_rect(Art.puff(), Rect2(fx - r, fy - r, r * 2.0, r * 2.0), false, Color(0.95, 0.98, 1.0, a))
		return
	# ---- additive glow layer
	# the frozen waterfall: shimmering streaks sliding down and a breathing glow
	var pulse := 0.5 + 0.5 * sin(t * 1.3)
	_glow(0.67, 0.42, 330.0, Color(0.2, 0.55, 1.0, 0.10 + 0.07 * pulse))
	for i in range(26):
		var u := 0.54 + float(i) / 26.0 * 0.26 + sin(i * 3.7) * 0.006
		var seg := fposmod(t * (0.16 + (i % 5) * 0.05) + i * 0.137, 1.0)
		var v0 := 0.27 + seg * 0.44
		var a := 0.5 * sin(seg * PI)
		draw_line(_at(u, v0), _at(u + 0.0015, v0 + 0.08), Color(0.55, 0.88, 1.0, a * 0.6), 3.0)
	# mist rolling at the foot of the falls
	for i in range(7):
		var mx := 0.52 + fposmod(i * 0.07 + t * 0.012, 0.3)
		_glow(mx, 0.70 - sin(t * 0.5 + i) * 0.012, 150.0 + (i % 3) * 40.0, Color(0.6, 0.85, 1.0, 0.13 + 0.05 * sin(t * 0.8 + i * 2.0)))
	# low fog across the courtyard
	for i in range(6):
		var fx := fposmod(i * 0.23 + t * 0.008, 1.3) - 0.15
		_glow(fx, 0.79 + (i % 2) * 0.05, 260.0, Color(0.55, 0.75, 1.0, 0.07))
	# the tower's red beacon blinks, windows and lamps flicker warm
	var blink := 1.0 if fposmod(t, 1.6) < 0.35 else 0.12
	_glow(0.909, 0.112, 44.0, Color(1.0, 0.1, 0.05, 0.75 * blink))
	_glow(0.909, 0.112, 9.0, Color(1.0, 0.6, 0.5, blink))
	for win in [Vector2(0.17, 0.52), Vector2(0.125, 0.5), Vector2(0.925, 0.245), Vector2(0.96, 0.24), Vector2(0.15, 0.1)]:
		var fl := 0.8 + 0.2 * sin(t * 7.0 + win.x * 40.0) * sin(t * 2.3 + win.y * 20.0)
		_glow(win.x, win.y, 70.0, Color(1.0, 0.7, 0.3, 0.22 * fl))
	_glow(0.062, 0.36, 90.0, Color(1.0, 0.75, 0.35, 0.28 + 0.06 * sin(t * 3.0)))
	_glow(0.93, 0.35, 70.0, Color(1.0, 0.7, 0.3, 0.2 + 0.05 * sin(t * 2.6)))
	for lamp in [Vector2(0.585, 0.493), Vector2(0.62, 0.487), Vector2(0.738, 0.487)]: # bridge lights
		_glow(lamp.x, lamp.y, 26.0, Color(1.0, 0.7, 0.25, 0.4 + 0.25 * sin(t * 2.0 + lamp.x * 30.0)))
	# glints on the ice
	for i in range(14):
		var phase := fposmod(t * 0.45 + i * 0.311, 1.0)
		var a := sin(phase * PI)
		var gp := _at(0.50 + fposmod(i * 0.137, 0.32) , 0.28 + fposmod(i * 0.211, 0.4))
		var g := 5.0 + 11.0 * a
		draw_line(gp - Vector2(g, 0), gp + Vector2(g, 0), Color(1, 1, 1, 0.85 * a), 2.0)
		draw_line(gp - Vector2(0, g), gp + Vector2(0, g), Color(1, 1, 1, 0.85 * a), 2.0)
		draw_texture_rect(Art.puff(), Rect2(gp - Vector2(14, 14), Vector2(28, 28)), false, Color(0.7, 0.9, 1.0, 0.5 * a))
	# the air itself glitters
	for i in range(40):
		var sx := fposmod(i * 91.0 + sin(t * 0.4 + i) * 30.0, w)
		var sy := fposmod(i * 57.0 - t * (8.0 + i % 4 * 4.0), h)
		var tw := 0.5 + 0.5 * sin(t * 3.0 + i * 1.9)
		draw_circle(Vector2(sx, sy), 1.2, Color(0.8, 0.95, 1.0, 0.6 * tw))
