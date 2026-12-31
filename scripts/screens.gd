extends RefCounted
## The settings, HUD editor and avatar wardrobe screens. Each function takes the
## app shell (main.gd) and a Callable that returns to wherever it was opened.

const Data := preload("res://scripts/data.gd")
const Art := preload("res://scripts/art.gd")
const Hud := preload("res://scripts/hud.gd")
const Wardrobe := preload("res://scripts/wardrobe.gd")

const GOLD := Color("#c79a3c")
const GRAPHICS := ["LOW", "MEDIUM", "HIGH", "ULTRA"]

# ---------------------------------------------------------------- settings

static func settings(app: Node, back: Callable) -> void:
	var root: VBoxContainer = app._new_screen("settings", app.game.running)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	app._label(root, "SETTINGS", 34, Color("#ffd23f"))
	var profile: Dictionary = app.profile
	var sound := app._row(root) as HBoxContainer
	_toggle(app, sound, "MUSIC", "music")
	_toggle(app, sound, "FX SOUNDS", "fx")
	_toggle(app, sound, "KILL SOUND", "kill_sound")
	var video := app._row(root) as HBoxContainer
	var graphics: Button = app._button(video, "GRAPHICS: " + GRAPHICS[profile.graphics], func(): pass, 60)
	graphics.pressed.connect(func():
		profile.graphics = (profile.graphics + 1) % 4
		graphics.text = "GRAPHICS: " + GRAPHICS[profile.graphics]
		app._save_profile()
		app.apply_settings()
	)
	var bloom: Button = app._button(video, "BLOOM: " + ("ON" if profile.bloom else "OFF"), func(): pass, 60)
	bloom.pressed.connect(func():
		profile.bloom = not profile.bloom
		bloom.text = "BLOOM: " + ("ON" if profile.bloom else "OFF")
		app._save_profile()
		app.apply_settings()
	)
	var fps: Button = app._button(video, "FPS LIMIT: %d" % app.FPS_STEPS[profile.fps], func(): pass, 60)
	fps.pressed.connect(func():
		profile.fps = (profile.fps + 1) % app.FPS_STEPS.size()
		fps.text = "FPS LIMIT: %d" % app.FPS_STEPS[profile.fps]
		app._save_profile()
		app.apply_settings()
	)
	var hud_row := app._row(root) as HBoxContainer
	app._button(hud_row, "CUSTOM HUD", func(): hud_editor(app, settings.bind(app, back)), 60, GOLD)
	_toggle(app, hud_row, "ICE WALL BUTTON", "ice_button")
	var note: Label = app._label(root, "FPS limit is a ceiling. A phone that cannot reach it runs as fast as it can. Lower graphics also help weak phones.", 13)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_slider(app, root, "TOUCH AIM SENSITIVITY", "sensitivity", 0.6, 2.0)
	app._button(root, "BACK", back, 56)
	app.back_action = back

static func _toggle(app: Node, parent: Node, title: String, key: String) -> void:
	var text := func(): return "%s: %s" % [title, "ON" if app.profile[key] else "OFF"]
	var button: Button = app._button(parent, text.call(), func(): pass, 60)
	button.pressed.connect(func():
		app.profile[key] = not app.profile[key]
		button.text = text.call()
		app._save_profile()
		app.sfx.enabled = app.profile.fx
		app.sfx.music_enabled = app.profile.music
		app.apply_settings()
		if key == "kill_sound" and app.profile.kill_sound:
			app.sfx.play("kill", 1.0) # a sample so you hear what it is
	)

static func _slider(app: Node, parent: Node, title: String, key: String, low: float, high: float, changed := Callable()) -> void:
	var label: Label = app._label(parent, "%s  %.1fx" % [title, app.profile[key]], 15)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.1
	slider.value = app.profile[key]
	slider.custom_minimum_size = Vector2(0, 34)
	slider.value_changed.connect(func(v: float):
		app.profile[key] = v
		label.text = "%s  %.1fx" % [title, v]
		app._save_profile()
		app.apply_settings()
		if changed.is_valid():
			changed.call()
	)
	parent.add_child(slider)

# ---------------------------------------------------------------- vault

## A small canvas that draws the classic parachute for the vault.
class ChutePreview extends Control:
	var tint := Color.WHITE
	var style := 0
	func _process(_delta: float) -> void:
		queue_redraw() # the winter chute's snow moves
	func _draw() -> void:
		var c := size * 0.5
		Art.chute(self, c + Vector2(0, -26), c + Vector2(0, 40), tint, style)
		Art.soldier(self, c + Vector2(0, 52), Vector2(1, 0), tint, Color("#f2c94c"), -1, Wardrobe.default_look(), 0.0, false, 0.0, 1.0)

## The vault: lobby music and the parachute for battle royale.
static func vault(app: Node, back: Callable, tab := 0) -> void:
	var root: VBoxContainer = app._new_screen("vault")
	var profile: Dictionary = app.profile
	app._label(root, "VAULT", 34, Color("#ffd23f"))
	var tabs := app._row(root) as HBoxContainer
	for i in range(5):
		app._button(tabs, ["MUSIC", "PARACHUTE", "EMOTE", "BACKGROUND", "BUNDLE"][i], func(): vault(app, back, i), 52, GOLD if i == tab else Color("#3a5172"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	if tab == 0:
		app._label(list, "LOBBY MUSIC - tap one to play it and use it in the lobby", 15, Color("#e8eefb"))
		for t: Dictionary in Data.LOBBY_TRACKS:
			var chosen: bool = profile.lobby_music == t.key
			var row := app._row(list) as HBoxContainer
			var card: Button = app._button(row, "%s%s\n%s" % [t.name, "   [IN USE]" if chosen else "", t.desc], func():
				profile.lobby_music = t.key
				app._save_profile()
				app.sfx.lobby_choice = t.key
				app.sfx.play_music("menu")
				vault(app, back, 0)
			, 74, Color("#4cae6a") if chosen else Color("#3a5172"))
			card.add_theme_font_size_override("font_size", 18)
		var note: Label = app._label(list, "More tracks will be added here later. Music can be switched off in SETTINGS.", 13)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	elif tab == 4:
		app._label(list, "BUNDLES  -  a full outfit worn over any character. Win them in LUCKY ROYALE.", 15, Color("#e8eefb"))
		var any_bundle := false
		for bid: String in Data.BUNDLES:
			if not profile.owned_bundles.has(bid):
				continue
			any_bundle = true
			var wearing: bool = profile.bundle_on == bid
			var brow := app._row(list) as HBoxContainer
			var model: Control = app.Portrait.new()
			model.custom_minimum_size = Vector2(150, 170)
			model.accent = Data.BUNDLES[bid].accent
			model.hero = profile.hero
			var bl: Dictionary = profile.look.duplicate()
			bl.bundle = int(Data.BUNDLES[bid].code)
			model.look = Wardrobe.clean(bl)
			model.k = 1.7
			model.weapon = -1
			model.mouse_filter = Control.MOUSE_FILTER_IGNORE
			brow.add_child(model)
			var bcard: Button = app._button(brow, "%s%s\n%s\n%s" % [Data.BUNDLES[bid].name, "   [WORN]" if wearing else "", Data.BUNDLES[bid].desc, "Tap to take it off" if wearing else "Tap to wear it"], func():
				profile.bundle_on = "" if wearing else bid
				app._save_profile()
				vault(app, back, 4)
			, 170, Color("#4cae6a") if wearing else Color("#37d6ff"))
			bcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bcard.add_theme_font_size_override("font_size", 17)
		if not any_bundle:
			var none: Label = app._label(list, "No bundles yet. Spin the DIAMOND ROYALE in LUCKY ROYALE, or collect the daily login gifts (gift box, top right).", 16, Color("#9fb4d6"))
			none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	elif tab == 3:
		app._label(list, "LOBBY BACKGROUND - tap one to use it", 15, Color("#e8eefb"))
		var kinds := [["frozen", "FROZEN FALLS", "Your frozen waterfall base with falling snow, mist, shimmering ice and blinking lights. The new default."], ["winter", "WINTER LAND", "Glowing aurora, falling snow and ice crystals with bloom."], ["classic", "CLASSIC SUNSET", "The original mountains and sunset lobby."], ["neon", "NEON ARENA", "Synthwave grid and twin portals, from the Solo Leveling arena."]]
		for kd: Array in kinds:
			var on: bool = profile.lobby_bg == kd[0]
			var brow := app._row(list) as HBoxContainer
			var prev := Control.new()
			prev.custom_minimum_size = Vector2(190, 110)
			prev.clip_contents = true
			prev.add_child(app.LobbyArt.build(kd[0], 0) if kd[0] != "classic" else app.MenuArt.new())
			prev.get_child(0).set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			brow.add_child(prev)
			var bcard: Button = app._button(brow, "%s%s\n%s" % [kd[1], "   [IN USE]" if on else "", kd[2]], func():
				profile.lobby_bg = kd[0]
				app._save_profile()
				vault(app, back, 3)
			, 110, Color("#4cae6a") if on else Color("#3a5172"))
			bcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bcard.add_theme_font_size_override("font_size", 17)
		app._label(list, "Bloom and colour grading can be switched off in SETTINGS.", 13)
	elif tab == 2:
		app._label(list, "EMOTE  -  press the EMOTE button in a match to show it above your head", 15, Color("#e8eefb"))
		var none_on: bool = profile.emote == ""
		var none_row := app._row(list) as HBoxContainer
		var none_card: Button = app._button(none_row, "NO EMOTE%s\nNothing is shown. Everyone starts like this." % ("   [IN USE]" if none_on else ""), func():
			profile.emote = ""
			app._save_profile()
			app.apply_settings()
			vault(app, back, 2)
		, 90, Color("#4cae6a") if none_on else Color("#3a5172"))
		none_card.add_theme_font_size_override("font_size", 18)
		for e: Dictionary in Data.EMOTES:
			var owned: bool = profile.owned_emotes.has(e.id)
			var chosen: bool = profile.emote == e.id and owned
			var erow := app._row(list) as HBoxContainer
			var epre := EmotePreview.new()
			epre.custom_minimum_size = Vector2(130, 110)
			epre.text = e.text
			epre.kind = e.id
			epre.locked = not owned
			erow.add_child(epre)
			var title := "%s%s" % [e.name, "   [IN USE]" if chosen else ""]
			var ecard: Button = app._button(erow, "%s\n%s" % [title, e.desc if owned else ("LOCKED  -  buy it in the STORE for %d coins" % int(e.price)) if e.has("price") else "LOCKED  -  win it in EVENTS (get 25 kills in SURVIVAL)"], func():
				if owned:
					profile.emote = e.id
					app._save_profile()
					app.apply_settings()
					vault(app, back, 2)
				elif e.has("price"):
					app.Store.screen(app, vault.bind(app, back, 2), 7, 0, "")
				else:
					app.show_events(vault.bind(app, back, 2))
			, 0, Color("#4cae6a") if chosen else (Color("#3a5172") if owned else Color("#2a3140")))
			ecard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ecard.custom_minimum_size = Vector2(0, 110)
			ecard.add_theme_font_size_override("font_size", 17)
		app._label(list, "More emotes will be added here later.", 13)
	else:
		app._label(list, "BATTLE ROYALE PARACHUTE", 15, Color("#e8eefb"))
		for i in range(Data.CHUTES.size()):
			var chosen: bool = profile.chute == i
			var have: bool = profile.owned_chutes.has(i)
			var row := app._row(list) as HBoxContainer
			var preview := ChutePreview.new()
			preview.custom_minimum_size = Vector2(130, 130)
			preview.tint = Data.HEROES[profile.hero].color
			preview.style = i
			row.add_child(preview)
			var card: Button = app._button(row, "%s%s\n%s" % [Data.CHUTES[i].name, "   [IN USE]" if chosen else "", Data.CHUTES[i].desc if have else "LOCKED  -  %d coins in the STORE" % Data.CHUTES[i].price], func():
				if not have:
					app.Store.screen.call(app, vault.bind(app, back, 1), 2)
					return
				profile.chute = i
				app._save_profile()
				app.apply_settings()
				vault(app, back, 1)
			, 0, Color("#4cae6a") if chosen else (Color("#3a5172") if have else Color("#2a3140")))
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.custom_minimum_size = Vector2(0, 130)
		app._label(list, "Buy more parachutes in the STORE.", 13)
	app._scroll_friendly(list)
	app._button(root, "BACK", back, 56)
	app.back_action = back

# ---------------------------------------------------------------- custom HUD

## A full-screen picture of the controls that can be dragged around.
class HudCanvas extends Control:
	var app: Node
	var held := ""

	func controls() -> Dictionary:
		return Hud.custom_layout(size, app.profile.hud, app.profile.hud_scale)

	func _draw() -> void:
		var list := controls()
		for key in list:
			var at: Vector2 = list[key][0]
			var r: float = list[key][1]
			if key == "move":
				Hud.draw_stick(self, at, Vector2.ZERO, Color("#bfe4ff"), "MOVE STICK", app.profile.hud_alpha)
			elif key == "aim":
				Hud.draw_stick(self, at, Vector2.ZERO, Color("#ffd9a8"), "AIM STICK", app.profile.hud_alpha)
			else:
				Hud.draw_button(self, key, at, r, app.profile.hud_alpha, true, {"hero": Data.HEROES[app.profile.hero]})
			if key == held:
				draw_arc(at, r + 9.0, 0.0, TAU, 40, Color("#ffe14d"), 3.0, true)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			held = ""
			if event.pressed:
				var list := controls()
				var best := INF
				for key in list:
					var dist: float = event.position.distance_to(list[key][0])
					if dist < list[key][1] + 12.0 and dist < best:
						best = dist
						held = key
			else:
				app._save_profile()
			queue_redraw()
		elif event is InputEventMouseMotion and held != "":
			var margin := Vector2(36, 36)
			app.profile.hud[held] = event.position.clamp(margin, size - margin) / size
			queue_redraw()

static func hud_editor(app: Node, back: Callable) -> void:
	var root: VBoxContainer = app._new_screen("hud", true)
	var canvas := HudCanvas.new()
	canvas.app = app
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.screen.add_child(canvas)
	app.screen.move_child(canvas, 0)
	app.screen.color = Color(0.04, 0.07, 0.11, 0.97)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.get_parent().mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := VBoxContainer.new()
	panel.custom_minimum_size = Vector2(460, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(panel)
	app._label(panel, "CUSTOM HUD  •  drag any control", 20, Color("#ffd23f"))
	_slider(app, panel, "BUTTON SIZE", "hud_scale", 0.7, 1.5, canvas.queue_redraw)
	_slider(app, panel, "BUTTON OPACITY", "hud_alpha", 0.3, 1.0, canvas.queue_redraw)
	var row := app._row(panel) as HBoxContainer
	app._button(row, "RESET", func():
		app.profile.hud = {}
		app.profile.hud_scale = 1.0
		app.profile.hud_alpha = 1.0
		app._save_profile()
		app.apply_settings()
		hud_editor(app, back)
	, 52, Color("#a8484a"))
	var done := func():
		app._save_profile()
		app.apply_settings()
		back.call()
	app._button(row, "DONE", done, 52, GOLD)
	app.back_action = done

# ---------------------------------------------------------------- wardrobe

static func wardrobe(app: Node, back: Callable, category := 0) -> void:
	var root: VBoxContainer = app._new_screen("avatar")
	var profile: Dictionary = app.profile
	var key: String = Wardrobe.CATEGORIES[category][0]
	var head_only: bool = Wardrobe.CATEGORIES[category][2] == "head"
	var accent: Color = Data.HEROES[profile.hero].color
	var body := app._row(root) as HBoxContainer
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var tabs := VBoxContainer.new()
	tabs.custom_minimum_size = Vector2(190, 0)
	tabs.add_theme_constant_override("separation", 4)
	body.add_child(tabs)
	for i in range(Wardrobe.CATEGORIES.size()):
		var tab: Button = app._button(tabs, Wardrobe.CATEGORIES[i][1], func(): wardrobe(app, back, i), 0, GOLD if i == category else Color("#3a5172"))
		tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tab.add_theme_font_size_override("font_size", 15)
		_compact(tab)

	var preview := VBoxContainer.new()
	preview.custom_minimum_size = Vector2(250, 0)
	body.add_child(preview)
	var model: Control = app.Portrait.new()
	model.size_flags_vertical = Control.SIZE_EXPAND_FILL
	model.accent = accent
	model.hero = profile.hero
	model.look = app.my_look()
	model.k = 3.6
	model.weapon = -1
	preview.add_child(model)
	app._button(preview, "RANDOM", func():
		profile.look = Wardrobe.random_look()
		app._save_profile()
		wardrobe(app, back, category)
	, 48)
	app._button(preview, "DONE", back, 56, GOLD)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	var names: Array = Wardrobe.NAMES[key]
	for i in range(names.size()):
		if Wardrobe.is_bundle_piece(key, i):
			continue # bundle pieces are worn from the VAULT, not picked here
		var chosen: bool = profile.look[key] == i
		var card: Button = app._button(grid, "", func():
			profile.look = profile.look.duplicate()
			profile.look[key] = i
			app._save_profile()
			wardrobe(app, back, category)
		, 0, Color("#ffd23f") if chosen else Color("#3a5172"))
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card.clip_contents = true
		_compact(card)
		var thumb: Control = app.Portrait.new()
		thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		thumb.offset_bottom = -22
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.clip_contents = true
		thumb.accent = accent
		var trial: Dictionary = profile.look.duplicate()
		trial[key] = i
		if key == "outfit": # a long beard would hide the dress
			trial.beard = 0
			trial.mask = 0
		thumb.look = trial
		thumb.head_only = head_only
		thumb.k = 2.0 if head_only else 1.55
		thumb.weapon = -1
		if key == "outfit": # close up on the chest
			thumb.k = 2.7
			thumb.focus = -2.0
		elif key == "shoes":
			thumb.k = 2.7
			thumb.focus = 17.0
		card.add_child(thumb)
		var label := Label.new()
		label.text = names[i]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", Color("#ffd23f") if chosen else Color("#dbe4f2"))
		label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		label.offset_top = -24
		label.offset_bottom = -6
		card.add_child(label)
	# Keep every card the same size even in short categories.
	for i in range(maxi(0, 16 - names.size())):
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		grid.add_child(gap)
	app.back_action = back

## Tighter padding so many buttons fit on a phone screen.
static func _compact(button: Button) -> void:
	for state in ["normal", "hover", "pressed"]:
		var box: StyleBoxFlat = button.get_theme_stylebox(state).duplicate()
		box.set_content_margin_all(2)
		box.border_width_bottom = 4
		box.shadow_size = 0
		button.add_theme_stylebox_override(state, box)


## A small animated hand-wave with its speech bubble, for the vault.
class EmotePreview extends Control:
	var kind := "wave"
	var text := "HAI!"
	var locked := false
	func _process(_delta: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var t := Time.get_ticks_msec() * 0.001
		var c := size * 0.5
		var a := 0.35 if locked else 1.0
		var font := ThemeDB.fallback_font
		draw_rect(Rect2(c + Vector2(-40, -42), Vector2(80, 34)), Color(1, 1, 1, 0.95 * a))
		draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -8), c + Vector2(8, -8), c + Vector2(0, 4)]), Color(1, 1, 1, 0.95 * a))
		if kind == "dance":
			Art.dancer(self, c + Vector2(0, -22), t, a, 1.1)
			return
		draw_string(font, c + Vector2(-40, -17), text, HORIZONTAL_ALIGNMENT_CENTER, 80, 22, Color(0.1, 0.1, 0.15, a))
		var wrist := c + Vector2(0, 40)
		var ang := -0.1 if locked else sin(t * 9.0) * 0.5
		var skin := Color(0.95, 0.76, 0.55, a)
		for i in range(4):
			var d := Vector2.UP.rotated(ang + (i - 1.5) * 0.28) * 24.0
			draw_line(wrist, wrist + d, Color(0.1, 0.1, 0.15, a), 8.0)
			draw_line(wrist, wrist + d, skin, 5.5)
		draw_line(wrist, wrist + Vector2.UP.rotated(ang - 1.0) * 15.0, Color(0.1, 0.1, 0.15, a), 8.0)
		draw_line(wrist, wrist + Vector2.UP.rotated(ang - 1.0) * 15.0, skin, 5.5)
		draw_circle(wrist, 12.0, Color(0.1, 0.1, 0.15, a))
		draw_circle(wrist, 10.0, skin)
		if locked:
			draw_string(font, c + Vector2(-60, 62), "LOCKED", HORIZONTAL_ALIGNMENT_CENTER, 120, 14, Color(1, 1, 1, 0.8))
