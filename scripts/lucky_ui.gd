extends RefCounted
## The LUCKY ROYALE screens: GOLD and DIAMOND spins, the spin animation and the missions.

const Data := preload("res://scripts/data.gd")
const Art := preload("res://scripts/art.gd")
const Lucky := preload("res://scripts/lucky.gd")
const Wardrobe := preload("res://scripts/wardrobe.gd")

const GOLD := Color("#ffd23f")
const ICE := Color("#4be3ff")

static func _accent(kind: String) -> Color:
	return GOLD if kind == "gold" else ICE

static func _prize_title(p: Dictionary) -> String:
	match str(p.kind):
		"coins": return "+%d\nCOINS" % int(p.amount)
		"gold": return "+%d GOLD\nVOUCHERS" % int(p.amount)
		"skin": return Lucky.skin_of(str(p.id)).name
		"bundle": return Data.BUNDLES[p.id].name
	return "?"

static func screen(app: Node, back: Callable, kind := "gold") -> void:
	var root: VBoxContainer = app._new_screen("lucky")
	app.back_action = back
	var cfg: Dictionary = Data.LUCKY[kind]
	var accent := _accent(kind)
	var top := app._row(root) as HBoxContainer
	app._label(top, "LUCKY ROYALE", 32, GOLD, false)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	app._label(top, "GOLD x%d   DIAMOND x%d" % [Lucky.vouchers(app, "gold"), Lucky.vouchers(app, "diamond")], 20, Color("#e8edf5"), false)
	app._button(top, "BACK", back, 46).size_flags_horizontal = Control.SIZE_SHRINK_END
	var tabs := app._row(root) as HBoxContainer
	app._button(tabs, "GOLD ROYALE", func(): screen(app, back, "gold"), 52, GOLD if kind == "gold" else Color("#3a5172"))
	app._button(tabs, "DIAMOND ROYALE", func(): screen(app, back, "diamond"), 52, ICE if kind == "diamond" else Color("#3a5172"))
	var body := app._row(root) as HBoxContainer
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# the showcase: the top prize with a glow
	var show := PanelContainer.new()
	show.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	show.size_flags_stretch_ratio = 1.2
	show.add_theme_stylebox_override("panel", app._style(Color("#0d1626"), accent))
	body.add_child(show)
	var showcase := Showcase.new()
	showcase.kind = kind
	showcase.look = app.profile.look
	showcase.hero = app.profile.hero
	showcase.size_flags_vertical = Control.SIZE_EXPAND_FILL
	show.add_child(showcase)
	# the details
	var side: VBoxContainer = app._column(body)
	side.size_flags_stretch_ratio = 1.0
	var title: Label = app._label(side, cfg.name, 28, accent)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var top_name: String = Data.BUNDLES[cfg.top.id].name if cfg.top.kind == "bundle" else Lucky.skin_of(str(cfg.top.id)).name
	var info: Label = app._label(side, "TOP PRIZE: %s\n%s" % [top_name, _top_desc(cfg)], 16, Color("#e8edf5"))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var rates: Label = app._label(side, "Chance of the top prize: %d%% every spin\nGUARANTEED within %d spins  -  %d spins to go" % [int(round(Data.LUCKY_RARE_CHANCE * 100.0)), Data.LUCKY_PITY, Lucky.spins_to_guarantee(app, kind)], 15, accent)
	rates.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var others := ""
	for p: Dictionary in cfg.prizes:
		others += ("  " if others != "" else "") + _prize_title(p).replace("\n", " ") + ","
	var more: Label = app._label(side, "Other prizes: " + others.trim_suffix(","), 14, Color("#9fb4d6"))
	more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var have := Lucky.vouchers(app, kind)
	var spin: Button = app._button(side, "SPIN  -  1 %s  (you have %d)" % [cfg.voucher, have] if have > 0 else "NEED A %s" % cfg.voucher, func():
		var r := Lucky.spin(app, kind)
		if r.has("error"):
			screen(app, back, kind)
			return
		_spin_animation(app, kind, r, func(): screen(app, back, kind))
	, 66, accent)
	spin.disabled = have < 1
	var spin10: Button = app._button(side, "10x SPIN  -  10 %ss  (you have %d)" % [cfg.voucher, have] if have >= 10 else "10x SPIN  -  NEED 10 VOUCHERS (have %d)" % have, func():
		var r10 := Lucky.spin10(app, kind)
		if r10.has("error"):
			screen(app, back, kind)
			return
		_ten_results(app, kind, r10, func(): screen(app, back, kind))
	, 54, accent.darkened(0.15))
	spin10.disabled = have < 10
	var ready := Lucky.missions_ready(app)
	app._button(side, "MISSIONS%s" % ("  (%d ready)" % ready if ready > 0 else ""), func(): missions(app, back, kind), 54, Color("#4cae6a") if ready > 0 else Color("#3a5172"))
	var how: Label = app._label(side, "Gold vouchers: 1 per Battle Royale match, or finish missions.\nDiamond vouchers: win a Battle Royale." , 13, Color("#9fb4d6"))
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

static func _top_desc(cfg: Dictionary) -> String:
	if cfg.top.kind == "bundle":
		return Data.BUNDLES[cfg.top.id].desc
	return Lucky.skin_of(str(cfg.top.id)).desc

static func missions(app: Node, back: Callable, kind: String) -> void:
	var root: VBoxContainer = app._new_screen("lucky_missions")
	app.back_action = screen.bind(app, back, kind)
	var top := app._row(root) as HBoxContainer
	app._label(top, "MISSIONS", 32, GOLD, false)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	app._label(top, "GOLD x%d" % Lucky.vouchers(app, "gold"), 22, GOLD, false)
	app._button(top, "BACK", func(): screen(app, back, kind), 46).size_flags_horizontal = Control.SIZE_SHRINK_END
	var note: Label = app._label(root, "Each mission pays 1 GOLD ROYALE VOUCHER and can be done again.", 15, Color("#9fb4d6"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for m: Dictionary in Data.MISSIONS:
		var prog := mini(Lucky.progress(app, m), int(m.need))
		var row := app._row(root) as HBoxContainer
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		app._label(col, "%s   %d / %d" % [m.name, prog, int(m.need)], 20, Color("#e8edf5"), false)
		var bar := ProgressBar.new()
		bar.max_value = float(m.need)
		bar.value = float(prog)
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 16)
		col.add_child(bar)
		var ok := Lucky.claimable(app, m)
		var claim: Button = app._button(row, "CLAIM  +1 GOLD" if ok else "IN PROGRESS", func():
			Lucky.claim(app, m.id)
			missions(app, back, kind)
		, 58, Color("#4cae6a") if ok else Color("#3a5172"))
		claim.size_flags_horizontal = Control.SIZE_SHRINK_END
		claim.custom_minimum_size = Vector2(220, 58)
		claim.disabled = not ok

## The roulette: tiles slide past the marker and slow down on the prize that was already decided.
static func _ten_results(app: Node, kind: String, r: Dictionary, done: Callable) -> void:
	var accent := _accent(kind)
	var veil := ColorRect.new()
	veil.color = Color(0.02, 0.03, 0.06, 0.96)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	app.ui.add_child(veil)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(620, 0)
	box.offset_left = -310
	box.offset_right = 310
	box.offset_top = -270
	box.offset_bottom = 270
	veil.add_child(box)
	var head: Label = app._label(box, "10x SPIN  -  %d TOP PRIZE%s!" % [r.tops, "" if r.tops == 1 else "S"] if r.tops > 0 else "10x SPIN RESULTS", 30, accent)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var body: Label = app._label(box, str(r.text), 17, Color("#e8f0ff"))
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	app._button(box, "AWESOME", func():
		veil.queue_free()
		done.call()
	, 60, accent)
	if r.tops > 0:
		buzz(app)

static func _spin_animation(app: Node, kind: String, result: Dictionary, done: Callable) -> void:
	var accent := _accent(kind)
	var cfg: Dictionary = Data.LUCKY[kind]
	var veil := ColorRect.new()
	veil.color = Color(0.02, 0.03, 0.06, 0.94)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	app.ui.add_child(veil)
	var head := Label.new()
	head.text = "SPINNING..."
	head.add_theme_font_size_override("font_size", 34)
	head.add_theme_color_override("font_color", accent)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	head.offset_left = -300
	head.offset_right = 300
	head.offset_top = 70
	veil.add_child(head)
	var strip := Control.new()
	strip.clip_contents = true
	strip.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	strip.offset_left = -480
	strip.offset_right = 480
	strip.offset_top = -95
	strip.offset_bottom = 95
	veil.add_child(strip)
	var target := 32
	var seq: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	for i in range(40):
		if i == target:
			seq.append(result.prize)
		elif rng.randf() < 0.14:
			seq.append(cfg.top)
		else:
			seq.append(Lucky.pick(cfg.prizes, rng.randf()))
	var tiles: Array[Control] = []
	for p: Dictionary in seq:
		var tile := Panel.new()
		tile.size = Vector2(150, 170)
		var is_top: bool = p.kind == "skin" or p.kind == "bundle"
		tile.add_theme_stylebox_override("panel", app._style(Color("#1b2a44") if not is_top else (Color("#3a3010") if kind == "gold" else Color("#0f3a4a")), accent if is_top else Color("#3a5172")))
		var lab := Label.new()
		lab.text = _prize_title(p)
		lab.add_theme_font_size_override("font_size", 20 if not is_top else 17)
		lab.add_theme_color_override("font_color", accent if is_top else Color("#e8edf5"))
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lab.offset_left = 6
		lab.offset_right = -6
		tile.add_child(lab)
		strip.add_child(tile)
		tiles.append(tile)
	var marker := ColorRect.new()
	marker.color = Color(accent, 0.9)
	marker.size = Vector2(5, 210)
	marker.position = Vector2(480 - 2.5, -10)
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(marker)
	var place := func(pos: float):
		for i in range(tiles.size()):
			tiles[i].position = Vector2(480.0 - 75.0 + (float(i) - pos) * 160.0, 10)
	place.call(0.0)
	var tween := app.create_tween()
	tween.tween_method(place, 0.0, float(target), 4.6).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	var shown := [false]
	var skip := Button.new()
	skip.text = "SKIP >>"
	skip.add_theme_font_size_override("font_size", 24)
	skip.custom_minimum_size = Vector2(200, 56)
	skip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	skip.offset_left = -100
	skip.offset_right = 100
	skip.offset_top = -120
	skip.offset_bottom = -64
	skip.focus_mode = Control.FOCUS_NONE
	skip.add_theme_stylebox_override("normal", app._style(Color("#172235"), accent))
	veil.add_child(skip)
	var reveal := func():
		if shown[0]:
			return
		shown[0] = true
		skip.queue_free()
		head.text = "YOU GOT"
		var res := Label.new()
		res.text = str(result.text)
		res.add_theme_font_size_override("font_size", 30 if result.top else 26)
		res.add_theme_color_override("font_color", accent if result.top else Color.WHITE)
		res.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		res.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		res.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		res.offset_left = -420
		res.offset_right = 420
		res.offset_top = 120
		res.offset_bottom = 180
		veil.add_child(res)
		var ok := Button.new()
		ok.text = "CLAIM"
		ok.add_theme_font_size_override("font_size", 28)
		ok.custom_minimum_size = Vector2(260, 64)
		ok.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		ok.offset_left = -130
		ok.offset_right = 130
		ok.offset_top = 200
		ok.offset_bottom = 264
		ok.focus_mode = Control.FOCUS_NONE
		ok.add_theme_stylebox_override("normal", app._style(Color("#172235"), accent))
		ok.pressed.connect(func():
			veil.queue_free()
			done.call()
		)
		veil.add_child(ok)
		if result.top:
			app.sfx.play("kill", 1.0)
			var party := Celebrate.new()
			party.accent = accent
			party.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			party.mouse_filter = Control.MOUSE_FILTER_IGNORE
			veil.add_child(party)
			veil.move_child(party, 0)
			buzz(app)
	tween.tween_callback(reveal)
	skip.pressed.connect(func():
		tween.kill()
		place.call(float(target))
		reveal.call()
	)

## A strong triple buzz for a rare prize (does nothing on a computer).
static func buzz(app: Node) -> void:
	Input.vibrate_handheld(350)
	for step: Array in [[0.5, 120], [0.75, 120], [1.0, 500]]:
		app.get_tree().create_timer(float(step[0])).timeout.connect(func(): Input.vibrate_handheld(int(step[1])))

## CONGRATULATIONS: rays, a pulsing banner, confetti and stars raining down.
class Celebrate extends Control:
	var accent := Color("#ffd23f")
	var _t := 0.0
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y * 0.38)
		var grow := minf(1.0, _t * 3.0)
		for i in range(14): # spinning light rays
			var a := _t * 0.5 + i * TAU / 14.0
			var p := PackedVector2Array([c, c + Vector2(cos(a - 0.09), sin(a - 0.09)) * size.length(), c + Vector2(cos(a + 0.09), sin(a + 0.09)) * size.length()])
			draw_colored_polygon(p, Color(accent, 0.07 * grow))
		var pulse := 1.0 + 0.08 * sin(_t * 6.0)
		var font := ThemeDB.fallback_font
		var fs := int(54.0 * pulse * minf(1.0, 0.4 + _t * 3.0))
		var txt := "CONGRATULATIONS!"
		draw_string(font, Vector2(0, 62 + fs * 0.0) + Vector2(3, 3), txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(0, 62), txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, accent.lightened(0.3 + 0.2 * sin(_t * 6.0)))
		var cols := [Color("#ff4f6d"), Color("#ffd23f"), Color("#4be3ff"), Color("#7dff6a"), Color("#c77dff"), Color.WHITE]
		for i in range(70):
			var seed_x := fposmod(float(i) * 97.3, 1.0)
			var spd := 120.0 + float(i % 7) * 35.0
			var y := fposmod(_t * spd + float(i) * 53.0, size.y + 40.0) - 20.0
			var x := seed_x * size.x + sin(_t * 2.0 + i) * 24.0
			var ang := _t * (3.0 + i % 5) + i
			var sz := 5.0 + float(i % 4) * 2.0
			var col: Color = cols[i % cols.size()]
			if i % 5 == 0:
				var star := PackedVector2Array()
				for k in range(10):
					var rr := sz * (1.0 if k % 2 == 0 else 0.45)
					star.append(Vector2(x, y) + Vector2(cos(ang + k * TAU / 10.0), sin(ang + k * TAU / 10.0)) * rr)
				draw_colored_polygon(star, col)
			else:
				var d := Vector2(cos(ang), sin(ang)) * sz
				draw_colored_polygon(PackedVector2Array([Vector2(x, y) + d, Vector2(x, y) + d.orthogonal() * 0.5, Vector2(x, y) - d, Vector2(x, y) - d.orthogonal() * 0.5]), col)

## The big picture on the left: the Neon Desert Eagle or the Arctic Blue soldier, glowing.
class Showcase extends Control:
	var kind := "gold"
	var look: Dictionary = {}
	var hero := 0
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var Art := preload("res://scripts/art.gd")
		var Data := preload("res://scripts/data.gd")
		var Wardrobe := preload("res://scripts/wardrobe.gd")
		var c := size * 0.5
		var pulse := 0.5 + 0.5 * sin(_t * 2.4)
		var col := Color("#8dff3a") if kind == "gold" else Color("#4be3ff")
		for i in range(5):
			draw_circle(c, size.y * (0.46 - i * 0.07), Color(col, 0.05 + 0.03 * i + 0.04 * pulse))
		if kind == "gold":
			var tex := Art.skin_texture(Data.DEAGLE, 3)
			var w := minf(size.x * 0.8, 420.0)
			draw_texture_rect(tex, Rect2(c.x - w * 0.5, c.y - w * 0.28, w, w * 0.56), false)
			draw_string(ThemeDB.fallback_font, Vector2(0, size.y - 22), "NEON DESERT EAGLE", HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, Color("#b6ff3a"))
		else:
			var l: Dictionary = look.duplicate()
			l.bundle = 1
			l = Wardrobe.clean(l)
			var look_c: Dictionary = Art.cat_look(l, hero)
			var tint: Color = Data.HEROES[hero].color
			Art.soldier(self, Vector2(c.x, c.y + size.y * 0.12), Vector2.RIGHT, tint, tint.lightened(0.3), -1, look_c, 0.0, false, _t, size.y / 200.0)
			draw_string(ThemeDB.fallback_font, Vector2(0, size.y - 22), "ARCTIC BLUE BUNDLE", HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, Color("#4be3ff"))
