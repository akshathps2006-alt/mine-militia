extends Control
## Crate opening, Free Fire style: the crate parachutes down from the sky, lands, the camera
## pushes in, the lid bursts open, the prize rises out of the light and a CLAIM pop-up appears.

const GOLD := Color("#ffd23f")

var app: Node
var reward := {} # {title, sub, kind: "gun"|"coins"|"chute", coins, texture, rare}
var on_claim: Callable
var t := 0.0
var _popup: Control
var _landed := false
var _opened := false
var _stars: Array = []

const T_LAND := 1.9
const T_ZOOM := 2.2
const T_OPEN := 3.4
const T_INSIDE := 3.75
const T_POP := 5.0

static func play(app_: Node, reward_: Dictionary, on_claim_: Callable) -> void:
	var c: Control = load("res://scripts/crate_open.gd").new()
	c.app = app_
	c.reward = reward_
	c.on_claim = on_claim_
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	app_.ui.add_child(c)

func _ready() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in range(60):
		_stars.append(Vector3(r.randf(), r.randf() * 0.7, r.randf() * 6.0))
	var skip := Button.new()
	skip.text = "SKIP"
	skip.name = "Skip"
	skip.position = Vector2(20, 16)
	skip.custom_minimum_size = Vector2(110, 44)
	skip.pressed.connect(func():
		if t < T_POP - 0.2:
			t = T_POP - 0.2
	)
	add_child(skip)

func _process(delta: float) -> void:
	t += delta
	if not _landed and t >= T_LAND:
		_landed = true
		_sfx("boom", 0.7)
	if not _opened and t >= T_OPEN:
		_opened = true
		_sfx("pickup", 1.0)
	if _popup == null and t >= T_POP:
		_make_popup()
	queue_redraw()

func _sfx(k: String, v: float) -> void:
	if app != null and app.get("sfx") != null:
		app.sfx.play(k, v)

func _ease_out(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)

func _make_popup() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", app._style(Color("#0f1a2c"), GOLD))
	var rare: bool = reward.get("rare", false)
	if rare:
		panel.add_theme_stylebox_override("panel", app._style(Color("#2a1a05"), Color("#ff9d1f")))
	panel.custom_minimum_size = Vector2(520, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var head: Label = app._label(col, "CONGRATULATIONS!" if rare else "YOU GOT", 28, Color("#ff9d1f") if rare else GOLD, false)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var title: Label = app._label(col, str(reward.title), 26, Color("#ffffff"), false)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if str(reward.get("sub", "")) != "":
		var sub: Label = app._label(col, str(reward.sub), 16, Color("#bfe6fb"), false)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	app._button(col, "CLAIM", func():
		queue_free()
		on_claim.call()
	, 64, GOLD)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.offset_top = size.y * 0.6
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(panel)
	add_child(center)
	_popup = center
	var sk := get_node_or_null("Skip")
	if sk != null:
		sk.queue_free()

func _draw() -> void:
	var sz := size
	var s := minf(sz.x, sz.y) * 0.2
	var ground := sz.y * 0.8
	var cx := sz.x * 0.5
	# ---- sky
	var inside := t >= T_INSIDE
	if not inside:
		for i in range(12):
			var k := float(i) / 12.0
			draw_rect(Rect2(0, sz.y * k, sz.x, sz.y / 12.0 + 1), Color("#050a1c").lerp(Color("#27406e"), k))
		for st in _stars:
			draw_circle(Vector2(st.x * sz.x, st.y * sz.y), 1.5 + sin(t * 3.0 + st.z) * 0.7, Color(1, 1, 1, 0.8))
	# ---- camera push-in on the crate
	var zoom := 1.0
	if t > T_ZOOM:
		zoom = 1.0 + _ease_out((t - T_ZOOM) / 1.3) * 2.2
	var focus := Vector2(cx, ground - s * 0.35)
	if not inside:
		draw_set_transform_matrix(Transform2D(Vector2(zoom, 0), Vector2(0, zoom), focus - focus * zoom))
		# ground
		draw_rect(Rect2(-sz.x, ground, sz.x * 3.0, sz.y), Color("#dfe9f5"))
		draw_rect(Rect2(-sz.x, ground, sz.x * 3.0, 6), Color("#9fb6d4"))
		# the crate falls on its parachute
		var fall := _ease_out(t / T_LAND) if t < T_LAND else 1.0
		var shake := 0.0
		if t > T_ZOOM and t < T_OPEN:
			shake = sin(t * 60.0) * s * 0.03 * (t - T_ZOOM)
		var cy := lerpf(-s * 3.5, ground, fall)
		var pos := Vector2(cx + shake, cy)
		if t < T_LAND + 0.5:
			var cano := Vector2(cx + sin(t * 2.0) * 6.0, cy - s * 2.1)
			var fade := 1.0 if t < T_LAND else 1.0 - (t - T_LAND) / 0.5
			var dome := PackedVector2Array()
			for i in range(0, 21):
				var a := PI + PI * float(i) / 20.0
				dome.append(cano + Vector2(cos(a) * s * 1.1, sin(a) * s * 0.7))
			draw_colored_polygon(dome, Color(0.95, 0.35, 0.2, fade))
			draw_polyline(dome, Color(0.2, 0.1, 0.1, fade), 3.0)
			for k in [-1.0, 0.0, 1.0]:
				draw_line(cano + Vector2(k * s * 1.05, 0), pos + Vector2(k * s * 0.35, -s * 0.7), Color(1, 1, 1, fade * 0.8), 2.0)
		var open := clampf((t - T_OPEN) / 0.35, 0.0, 1.0)
		_draw_crate(pos, s, open)
		# dust ring on landing
		if t > T_LAND and t < T_LAND + 0.8:
			var d := (t - T_LAND) / 0.8
			draw_arc(Vector2(cx, ground), s * (0.6 + d * 1.6), PI, TAU, 24, Color(1, 1, 1, 1.0 - d), 5.0)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	else:
		_draw_inside(sz)
	# ---- white flash as the lid bursts
	if t > T_OPEN and t < T_INSIDE + 0.3:
		var f := 1.0 - absf(t - (T_OPEN + 0.2)) / 0.5
		draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 0.95, 0.8, clampf(f, 0.0, 1.0)))

func _draw_crate(pos: Vector2, s: float, open: float) -> void:
	var w := s
	var h := s * 0.7
	var body := Rect2(pos.x - w * 0.5, pos.y - h, w, h)
	if open > 0.0: # light pouring out of the opening box
		for i in range(5):
			var spread := (float(i) - 2.0) * 0.22
			var tip := pos + Vector2(sin(spread) * s * 4.0, -h - cos(spread) * s * 4.0)
			draw_colored_polygon(PackedVector2Array([pos + Vector2(-w * 0.4, -h), pos + Vector2(w * 0.4, -h), tip]), Color(1, 0.9, 0.5, 0.18 * open))
	draw_rect(body, Color("#4a3320"))
	draw_rect(body, Color("#140c06"), false, 4.0)
	draw_rect(Rect2(body.position.x, body.position.y + h * 0.4, w, h * 0.22), Color("#ff9d1f"))
	draw_rect(Rect2(pos.x - w * 0.06, body.position.y, w * 0.12, h), Color("#ffd23f"))
	# the lid swings up on its back edge
	var hinge := Vector2(pos.x - w * 0.5, pos.y - h)
	var ang := -open * deg_to_rad(115.0)
	var lid := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, -h * 0.28), Vector2(0, -h * 0.28)])
	for i in range(lid.size()):
		lid[i] = hinge + lid[i].rotated(ang)
	draw_colored_polygon(lid, Color("#6a4a2c"))
	draw_polyline(PackedVector2Array([lid[0], lid[1], lid[2], lid[3], lid[0]]), Color("#140c06"), 4.0)
	draw_line(lid[0].lerp(lid[3], 0.5), lid[1].lerp(lid[2], 0.5), Color("#ffd23f"), 4.0)

func _draw_inside(sz: Vector2) -> void:
	var mid := Vector2(sz.x * 0.5, sz.y * 0.34)
	var k := t - T_INSIDE
	draw_rect(Rect2(Vector2.ZERO, sz), Color("#1a0f05"))
	draw_circle(mid, sz.y * 0.9, Color(1.0, 0.8, 0.3, 0.12))
	# crate walls closing in around the view
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(sz.x * 0.22, sz.y * 0.1), Vector2(sz.x * 0.2, sz.y * 0.95), Vector2(0, sz.y)]), Color("#3a2614"))
	draw_colored_polygon(PackedVector2Array([Vector2(sz.x, 0), Vector2(sz.x * 0.78, sz.y * 0.1), Vector2(sz.x * 0.8, sz.y * 0.95), Vector2(sz.x, sz.y)]), Color("#3a2614"))
	# the opening above, full of light, with turning rays
	for i in range(14):
		var a := float(i) / 14.0 * TAU + t * 0.5
		var p1 := mid + Vector2(cos(a), sin(a)) * sz.length()
		var p2 := mid + Vector2(cos(a + 0.12), sin(a + 0.12)) * sz.length()
		draw_colored_polygon(PackedVector2Array([mid, p1, p2]), Color(1, 0.85, 0.4, 0.14 if reward.get("rare", false) else 0.09))
	var rise := _ease_out(k / 1.0)
	var rp := mid + Vector2(0, (1.0 - rise) * sz.y * 0.35)
	var sc := (0.6 + rise * 0.4) * minf(sz.x, sz.y) / 360.0
	draw_circle(rp, 110.0 * sc, Color(1, 0.9, 0.5, 0.25 + 0.1 * sin(t * 6.0)))
	match str(reward.get("kind", "coins")):
		"gun":
			var tex: Texture2D = reward.get("texture")
			if tex != null:
				draw_set_transform_matrix(Transform2D(Vector2(sc, 0), Vector2(0, sc), rp))
				draw_texture_rect(tex, Rect2(-200, -87, 400, 174), false)
				draw_set_transform_matrix(Transform2D.IDENTITY)
		"chute":
			var dome := PackedVector2Array()
			for i in range(0, 21):
				var a := PI + PI * float(i) / 20.0
				dome.append(rp + Vector2(cos(a) * 110 * sc, sin(a) * 80 * sc + 30 * sc))
			draw_colored_polygon(dome, Color("#ff7a3a"))
			draw_polyline(dome, Color("#1a1d24"), 4.0)
			draw_line(rp + Vector2(-110 * sc, 30 * sc), rp + Vector2(0, 100 * sc), Color.WHITE, 2.0)
			draw_line(rp + Vector2(110 * sc, 30 * sc), rp + Vector2(0, 100 * sc), Color.WHITE, 2.0)
		_:
			var n := clampi(int(ceil(float(reward.get("coins", 5)) / 8.0)), 1, 9)
			for i in range(n):
				var o := Vector2((float(i % 3) - 1.0) * 70 * sc, -float(i / 3) * 26 * sc + 30 * sc)
				draw_circle(rp + o, 42 * sc, Color("#a8741a"))
				draw_circle(rp + o, 36 * sc, GOLD)
				draw_arc(rp + o, 26 * sc, 0.0, TAU, 24, Color("#c18a1f"), 3.0)
			draw_string(ThemeDB.fallback_font, rp + Vector2(-60 * sc, 110 * sc), "+%d" % int(reward.get("coins", 0)), HORIZONTAL_ALIGNMENT_CENTER, 120 * sc, int(48 * sc), Color("#fff2a8"))
	# sparkles
	for i in range(24):
		var a2 := float(i) * 2.399 + t * 0.7
		var r2 := fposmod(t * 90.0 + i * 37.0, sz.y * 0.5)
		draw_circle(mid + Vector2(cos(a2), sin(a2)) * r2, 2.5, Color(1, 0.95, 0.7, 0.8))
