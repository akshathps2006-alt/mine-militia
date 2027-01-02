extends Node2D
## Everything behind the soldiers: sky, parallax layers, weather and terrain.
## Static layers are drawn once per match and only moved afterwards.

const Data := preload("res://scripts/data.gd")
const Art := preload("res://scripts/art.gd")
const Royale := preload("res://scripts/royale.gd")
const INK := Color("#14161c")
const DEPTHS := [0.08, 0.2, 0.42]

const THEMES := [
	{"far": Color("#52647a"), "mid": Color("#3a4a5e"), "near": Color("#2a3646"), "rock": Color("#5a6472"), "top": Color("#f2c230"), "cloud": Color(0.75, 0.82, 0.92, 0.35), "mote": Color(0.85, 0.9, 1.0, 0.35), "fall": 8.0},
	{"far": Color("#7fa6a0"), "mid": Color("#4f7f5c"), "near": Color("#2f5a3c"), "rock": Color("#8a5a36"), "top": Color("#6cbb3c"), "cloud": Color(1, 1, 1, 0.8), "mote": Color(0.55, 0.8, 0.25, 0.85), "fall": 38.0},
	{"far": Color("#8d5f78"), "mid": Color("#60415f"), "near": Color("#3d2c45"), "rock": Color("#8b8070"), "top": Color("#7d9a4a"), "cloud": Color(1.0, 0.72, 0.62, 0.45), "mote": Color(1.0, 0.62, 0.25, 0.85), "fall": -30.0},
	{"far": Color("#7f9cc4"), "mid": Color("#557aa6"), "near": Color("#2f5078"), "rock": Color("#5f86ad"), "top": Color("#f4faff"), "cloud": Color(0.85, 0.93, 1.0, 0.4), "mote": Color(1, 1, 1, 0.9), "fall": 60.0},
	{"far": Color("#33244f"), "mid": Color("#241a3c"), "near": Color("#160f28"), "rock": Color("#55536e"), "top": Color("#d9a441"), "cloud": Color(0.62, 0.42, 0.75, 0.22), "mote": Color(0.9, 0.85, 1.0, 0.35), "fall": -260.0},
	{"far": Color("#142a66"), "mid": Color("#0e2050"), "near": Color("#0a1840"), "rock": Color("#8a93a8"), "top": Color("#7fd23c"), "cloud": Color(0.6, 0.7, 1.0, 0.2), "mote": Color(0.7, 0.85, 1.0, 0.6), "fall": 0.0},
	{"far": Color("#7ea3c9"), "mid": Color("#6a9fa8"), "near": Color("#4a8a64"), "rock": Color("#7a5a3c"), "top": Color("#59b536"), "cloud": Color(1, 1, 1, 0.9), "mote": Color(1.0, 0.97, 0.7, 0.55), "fall": 12.0},
	{"far": Color("#86b4c8"), "mid": Color("#5f9a7e"), "near": Color("#3d7a52"), "rock": Color("#7a6a52"), "top": Color("#6fbf3f"), "cloud": Color(1, 1, 1, 0.85), "mote": Color(1.0, 0.95, 0.6, 0.6), "fall": 18.0},
	{"far": Color("#9fb3c8"), "mid": Color("#7c8ea6"), "near": Color("#5b6b82"), "rock": Color("#6a6e78"), "top": Color("#8f9399"), "cloud": Color(1, 1, 1, 0.85), "mote": Color(1.0, 0.95, 0.8, 0.4), "fall": 10.0},
	{"far": Color("#0a1440"), "mid": Color("#060c2a"), "near": Color("#030618"), "rock": Color("#0b1233"), "top": Color("#3fb6ff"), "cloud": Color(0.2, 0.45, 1.0, 0.12), "mote": Color(0.4, 0.75, 1.0, 0.8), "fall": -30.0},
	{"far": Color("#1d3f86"), "mid": Color("#15306a"), "near": Color("#0e2352"), "rock": Color("#6d89b3"), "top": Color("#f2f9ff"), "cloud": Color(0.55, 0.8, 1.0, 0.16), "mote": Color(1, 1, 1, 0.95), "fall": 46.0},
	{"far": Color("#b9b7d6"), "mid": Color("#9f9cc0"), "near": Color("#7f7ba3"), "rock": Color("#8a8597"), "top": Color("#eadfea"), "cloud": Color(1.0, 0.92, 0.95, 0.55), "mote": Color(1.0, 0.8, 0.88, 0.5), "fall": 38.0},
]
const CHERRY_THEME := 11 # CHERRY PLAZA, the downloaded blossom map
const FROST_THEME := 10 # FROST CAMP, the downloaded frozen mine map
const KEEP := 4 # SKYFALL KEEP, the bottomless fortress
const VALE := 6 # EMERALD FALLS, the green valley with waterfalls
const ISLE := 7 # SUNSPIRE ISLE, the battle royale island
const NYC := 8 # NEW YORK, the big city battle royale map
const SPACE := 5 # SPACE STATION, painted backdrop

var map_index := 0
var quality := 2
var world := Vector2(2600, 1400)
var camera: Camera2D
var _sky: Node2D
var _clouds: Node2D
var _layers: Array[Node2D] = []
var _blocks: Node2D
var _motes: Node2D
var _mote_list: Array = []
var _grain: Texture2D
var _clock := 0.0
var _blades: Array[Node2D] = [] # windmill sails, turned every frame

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func build(index: int, cam: Camera2D) -> void:
	map_index = index
	world = Data.MAPS[index].size
	camera = cam
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_layers.clear()
	_blades.clear()
	_grain = _make_grain()
	_sky = _node(_draw_sky)
	_clouds = _node(_draw_clouds)
	_clouds.visible = quality > 0
	if map_index == SPACE:
		for i in range(3):
			_layers.append(_node(_draw_space_layer.bind(i)))
		_blocks = Node2D.new()
		add_child(_blocks)
		for d in _space_decor():
			var piece := Node2D.new()
			piece.draw.connect(_draw_space_decor.bind(piece, d))
			_blocks.add_child(piece)
		var space_solids: Array = Data.MAPS[map_index].solids
		for k in range(space_solids.size()):
			var plate := Node2D.new()
			plate.draw.connect(_draw_space_plate.bind(plate, space_solids[k], k))
			_blocks.add_child(plate)
		_mirror_blocks(func(wrap: Node2D):
			for d in _space_decor():
				var dc := Node2D.new()
				dc.draw.connect(_draw_space_decor.bind(dc, d))
				wrap.add_child(dc)
			for k in range(space_solids.size()):
				var pl := Node2D.new()
				pl.draw.connect(_draw_space_plate.bind(pl, space_solids[k], k))
				wrap.add_child(pl)
		, false)
		_clouds.visible = false
		_motes = _node(_draw_motes)
		_mote_list.clear()
		for i in range([0, 14, 30, 60][quality]):
			_mote_list.append(Vector3(randf() * 2400.0, randf() * 1200.0, randf()))
		return
	for i in range(3):
		if map_index == KEEP:
			# Many small canvas items can be skipped when off screen; one huge one cannot.
			var holder := Node2D.new()
			add_child(holder)
			var period: float = world.y * DEPTHS[i]
			for k in range(-int(ceil(1400.0 / period)) - 1, int(ceil(1400.0 / period)) + 2):
				var tile := Node2D.new()
				tile.draw.connect(_draw_keep_layer.bind(tile, i, k))
				holder.add_child(tile)
			_layers.append(holder)
		elif map_index == ISLE or map_index == NYC:
			# Sliced into many small canvas items so the ones off screen are skipped.
			var holder := Node2D.new()
			add_child(holder)
			var lo: float = -2300.0
			var hi: float = world.x * DEPTHS[i] + 2300.0
			while lo < hi:
				var tile := Node2D.new()
				tile.draw.connect(_draw_isle_layer.bind(tile, i, lo, lo + 700.0))
				holder.add_child(tile)
				lo += 700.0
			_layers.append(holder)
		else:
			_layers.append(_node(_draw_layer.bind(i)))
	_blocks = Node2D.new()
	add_child(_blocks)
	_blocks.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	if map_index == ISLE or map_index == NYC:
		_build_isle()
		_motes = _node(_draw_motes)
		_mote_list.clear()
		for i in range([0, 18, 36, 70][quality]):
			_mote_list.append(Vector3(randf() * 2400.0, randf() * 1200.0, randf()))
		return
	var solids: Array = Data.MAPS[map_index].solids
	var shared := RandomNumberGenerator.new()
	shared.seed = 900 + map_index
	for r: Rect2 in solids:
		var piece := Node2D.new()
		piece.draw.connect(_draw_block.bind(piece, r, solids, shared))
		_blocks.add_child(piece)
	_mirror_blocks(func(wrap: Node2D):
		for r: Rect2 in solids:
			var copy := Node2D.new()
			copy.draw.connect(_draw_block.bind(copy, r, solids, shared))
			wrap.add_child(copy)
	, true)
	if map_index == VALE:
		_build_vale()
	if Data.MAPS[map_index].get("bank", false):
		_build_bank()
	if Data.MAPS[map_index].get("solo", false):
		_build_solo()
	if Data.MAPS[map_index].get("frost", false):
		_build_frost()
	if Data.MAPS[map_index].get("cherry", false):
		_build_cherry()
	if Data.MAPS[map_index].get("lab", false):
		_build_lab()
	_motes = _node(_draw_motes)
	_mote_list.clear()
	for i in range([0, 22, 46, 90][quality]):
		_mote_list.append(Vector3(randf() * 2400.0, randf() * 1200.0, randf()))

## Past the map end the map seems to carry on: its platforms are repeated as a mirror image,
## a little darker. They are only scenery; nobody can enter them.
func _mirror_blocks(fill: Callable, vertical: bool) -> void:
	var specs: Array = [[Vector2(-1, 1), Vector2(0, 0)], [Vector2(-1, 1), Vector2(2.0 * world.x, 0)]]
	if vertical and not Data.MAPS[map_index].get("fall", false):
		specs.append([Vector2(1, -1), Vector2(0, 0)])
		specs.append([Vector2(1, -1), Vector2(0, 2.0 * world.y)])
	for spec: Array in specs:
		var wrap := Node2D.new()
		wrap.scale = spec[0]
		wrap.position = spec[1]
		wrap.modulate = Color(0.66, 0.72, 0.86)
		wrap.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		add_child(wrap)
		fill.call(wrap)

func _node(painter: Callable) -> Node2D:
	var n := Node2D.new()
	n.draw.connect(painter.bind(n))
	add_child(n)
	return n

func _process(delta: float) -> void:
	if camera == null or not is_visible_in_tree() or _sky == null:
		return
	_clock += delta
	var centre := camera.get_screen_center_position()
	_sky.position = centre
	_sky.scale = Vector2.ONE / camera.zoom
	for i in range(3):
		_layers[i].position = centre * (1.0 - DEPTHS[i])
	_clouds.position = centre * 0.95 + Vector2(fposmod(_clock * 9.0, 700.0), 0)
	_motes.position = centre
	_motes.queue_redraw()
	if _bank_lights != null and is_instance_valid(_bank_lights):
		_bank_lights.queue_redraw()
	if _frost_front != null and is_instance_valid(_frost_front):
		_frost_front.queue_redraw()
		if Engine.get_process_frames() % 2 == 0:
			_frost_back.queue_redraw()
	if _cherry_front != null and is_instance_valid(_cherry_front):
		_cherry_front.queue_redraw()
	if _lab_back != null and is_instance_valid(_lab_back) and Engine.get_process_frames() % 2 == 0:
		_lab_back.queue_redraw()
	if _solo_front != null and is_instance_valid(_solo_front):
		_solo_front.queue_redraw()
	if _solo_back != null and is_instance_valid(_solo_back):
		_solo_back.queue_redraw()
	for blade in _blades:
		if is_instance_valid(blade):
			blade.rotation = _clock * 0.5

func _draw_sky(n: Node2D) -> void:
	var sky: Array = Data.MAPS[map_index].sky
	var half := get_viewport_rect().size * 0.5 + Vector2(60, 60)
	if map_index == SPACE:
		n.draw_polygon(PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]), PackedColorArray([sky[0], sky[0], sky[1], sky[1]]))
		var star_rng := RandomNumberGenerator.new()
		star_rng.seed = 77
		for k in range(170):
			var at := Vector2(star_rng.randf_range(-half.x, half.x), star_rng.randf_range(-half.y, half.y))
			n.draw_circle(at, star_rng.randf_range(0.7, 2.1), Color(0.85, 0.92, 1.0, star_rng.randf_range(0.35, 1.0)))
		return
	var mid: Color = sky[0].lerp(sky[1], 0.55)
	n.draw_polygon(PackedVector2Array([-half, Vector2(half.x, -half.y), Vector2(half.x, 40), Vector2(-half.x, 40)]), PackedColorArray([sky[0], sky[0], mid, mid]))
	n.draw_polygon(PackedVector2Array([Vector2(-half.x, 40), Vector2(half.x, 40), half, Vector2(-half.x, half.y)]), PackedColorArray([mid, mid, sky[1], sky[1]]))
	var sun := Vector2(half.x * 0.45, -half.y * 0.45)
	var glow: Color = [Color("#cfe4ff"), Color("#fff0b0"), Color("#ffc18a"), Color("#dff4ff"), Color("#c9a6ff"), Color("#9fd0ff"), Color("#fff4c0"), Color("#fffbd0"), Color("#fff1c8"), Color("#6fc6ff"), Color("#bfe6ff"), Color("#ffe0ea")][_theme()]
	n.draw_texture_rect(Art.puff(), Rect2(sun - Vector2(190, 190), Vector2(380, 380)), false, Color(glow, 0.55))
	n.draw_circle(sun, 46.0, glow.lightened(0.4))
	if map_index == 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in range(70):
			n.draw_circle(Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, 0)), rng.randf_range(0.7, 1.8), Color(1, 1, 1, rng.randf_range(0.25, 0.8)))
		n.draw_circle(sun + Vector2(16, -10), 40.0, sky[0].lerp(sky[1], 0.2))
	if Data.MAPS[map_index].get("frost", false):
		_frost_sky(n, half)
	if map_index == 3: # aurora ribbons
		for band in range(3):
			var color: Color = [Color("#5cffb0"), Color("#57d6ff"), Color("#b58cff")][band]
			for i in range(40):
				var x := -half.x + i * half.x / 19.5
				var y := -half.y * 0.72 + band * 52.0 + sin(i * 0.33 + band * 2.0) * 46.0
				n.draw_texture_rect(Art.puff(), Rect2(x - 45, y - 40, 90, 150), false, Color(color, 0.11))

func _draw_clouds(n: Node2D) -> void:
	var color: Color = THEMES[_theme()].cloud
	var rng := RandomNumberGenerator.new()
	rng.seed = 21 + map_index
	for i in range(-4, 5):
		var at := Vector2(i * 700.0 + rng.randf_range(-120, 120), rng.randf_range(-360, -130))
		var k := rng.randf_range(0.7, 1.3)
		for blob in [Vector3(0, 0, 90), Vector3(70, -26, 110), Vector3(150, 0, 85), Vector3(75, 8, 120), Vector3(-45, 12, 60), Vector3(200, 14, 55)]:
			n.draw_texture_rect(Art.puff(), Rect2(at + Vector2(blob.x, blob.y) * k - Vector2.ONE * blob.z * k, Vector2.ONE * blob.z * 2.0 * k), false, color)

func _poly(n: Node2D, points: Array, color: Color) -> void:
	n.draw_colored_polygon(PackedVector2Array(points), color)

func _draw_isle_layer(n: Node2D, i: int, lo: float, hi: float) -> void:
	var theme: Dictionary = THEMES[_theme()]
	var color: Color = [theme.far, theme.mid, theme.near][i]
	var d: float = DEPTHS[i]
	var base: float = 700.0 * d + [90.0, 200.0, 310.0][i]
	n.draw_rect(Rect2(lo, base, hi - lo + 2.0, 1900.0 if i == 2 else 1000.0), color)
	var step: float = [300.0, 110.0, 110.0][i]
	var rng := RandomNumberGenerator.new()
	for k in range(int(floor(lo / step)) - 1, int(ceil(hi / step)) + 1):
		var x := k * step
		if x < lo or x >= hi:
			continue
		rng.seed = 9100 + i * 100003 + k * 7919
		if map_index == NYC: # a hazy skyline
			var bw := step * rng.randf_range(0.7, 1.0)
			var bh := rng.randf_range(130, 430) * (1.0 + i * 0.12)
			n.draw_rect(Rect2(x, base - bh, bw, bh + 2.0), color)
			n.draw_rect(Rect2(x, base - bh, bw, 6.0), color.lightened(0.12))
			if rng.randf() < 0.3:
				n.draw_rect(Rect2(x + bw * 0.45, base - bh - 50.0, 5.0, 50.0), color.darkened(0.1))
			if i > 0:
				for wx in range(int(bw / 24.0)):
					for wy in range(int(bh / 34.0)):
						if rng.randf() < 0.22:
							n.draw_rect(Rect2(x + 8 + wx * 24, base - bh + 14 + wy * 34, 8, 12), Color("#ffe9a8", 0.25 + i * 0.1))
		elif i == 0: # mountains with lit faces
			var h := rng.randf_range(200, 390)
			var w := rng.randf_range(240, 380)
			var peak := Vector2(x + rng.randf_range(-40, 40), base - h)
			_poly(n, [Vector2(x - w, base + 2), peak, Vector2(x + w, base + 2)], color)
			_poly(n, [peak, peak.lerp(Vector2(x + w, base), 0.55), Vector2(peak.x + 30, base)], color.lightened(0.09))
			_poly(n, [peak, peak.lerp(Vector2(x - w, base), 0.2), peak + Vector2(-8, h * 0.14), peak + Vector2(14, h * 0.2), peak.lerp(Vector2(x + w, base), 0.2)], color.lightened(0.45))
		else: # jungle canopy and palms
			var r := rng.randf_range(46, 82)
			for blob in range(3):
				var at := Vector2(x + rng.randf_range(-45, 45), base - rng.randf_range(0, 50))
				n.draw_circle(at, r * rng.randf_range(0.6, 1.0), color)
				n.draw_circle(at + Vector2(-9, -11), r * 0.4, color.lightened(0.07))
			if rng.randf() < 0.45 and map_index != VALE:
				var top := Vector2(x + rng.randf_range(-20, 20), base - rng.randf_range(160, 250))
				n.draw_polyline(PackedVector2Array([Vector2(x, base), Vector2(x - 14, (base + top.y) * 0.5), top]), color.darkened(0.12), 13.0, true)
				for leaf in range(7):
					var a := -PI + leaf * PI / 6.0
					var tip := top + Vector2(cos(a) * 92.0, sin(a) * 48.0 + 34.0)
					_poly(n, [top, top.lerp(tip, 0.5) + Vector2(0, -26), tip, top.lerp(tip, 0.5) + Vector2(0, -4)], color.lightened(0.04 * (leaf % 2)))

func _draw_layer(n: Node2D, i: int) -> void:
	var theme: Dictionary = THEMES[_theme()]
	var color: Color = [theme.far, theme.mid, theme.near][i]
	var d: float = DEPTHS[i]
	var base: float = 700.0 * d + [90.0, 200.0, 310.0][i]
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + map_index * 10 + i
	var x := -2300.0
	var end := world.x * d + 2300.0
	n.draw_rect(Rect2(x, base, end - x + 400.0, 1900), color)
	while x < end:
		if i == 0: # mountains with lit faces
			var h := rng.randf_range(200, 390)
			var w := rng.randf_range(240, 380)
			var peak := Vector2(x + rng.randf_range(-40, 40), base - h)
			_poly(n, [Vector2(x - w, base + 2), peak, Vector2(x + w, base + 2)], color)
			_poly(n, [peak, peak.lerp(Vector2(x + w, base), 0.55), Vector2(peak.x + 30, base)], color.lightened(0.09))
			if map_index == 1 or map_index == 3 or map_index == ISLE or map_index == VALE:
				_poly(n, [peak, peak.lerp(Vector2(x - w, base), 0.2), peak + Vector2(-8, h * 0.14), peak + Vector2(14, h * 0.2), peak.lerp(Vector2(x + w, base), 0.2)], color.lightened(0.45))
			x += w * 1.05
		elif map_index == 0: # industrial skyline
			var w := rng.randf_range(90, 170)
			var h := rng.randf_range(80, 260) * (1.0 + i * 0.1)
			n.draw_rect(Rect2(x, base - h, w, h + 2), color)
			n.draw_rect(Rect2(x, base - h, w, 7), color.lightened(0.12))
			for wx in range(int(w / 28.0)):
				for wy in range(int(h / 36.0)):
					if rng.randf() < 0.3:
						n.draw_rect(Rect2(x + 12 + wx * 28, base - h + 18 + wy * 36, 9, 13), Color("#ffd779", 0.35 + i * 0.12))
			if rng.randf() < 0.35: # smoke stack with beacon
				n.draw_rect(Rect2(x + w * 0.4, base - h - 90, 20, 90), color.darkened(0.1))
				n.draw_circle(Vector2(x + w * 0.4 + 10, base - h - 94), 5, Color("#ff5f4d"))
			x += w + rng.randf_range(4, 60)
		elif map_index == 1 or map_index == ISLE or map_index == VALE: # jungle canopy and palms (hills only in the valley)
			var r := rng.randf_range(46, 82)
			for blob in range(4):
				var at := Vector2(x + rng.randf_range(-45, 45), base - rng.randf_range(0, 50))
				n.draw_circle(at, r * rng.randf_range(0.6, 1.0), color)
				n.draw_circle(at + Vector2(-9, -11), r * 0.4, color.lightened(0.07))
			if rng.randf() < 0.45 and map_index != VALE:
				var top := Vector2(x + rng.randf_range(-20, 20), base - rng.randf_range(160, 250))
				n.draw_polyline(PackedVector2Array([Vector2(x, base), Vector2(x - 14, (base + top.y) * 0.5), top]), color.darkened(0.12), 13.0, true)
				for leaf in range(7):
					var a := -PI + leaf * PI / 6.0
					var tip := top + Vector2(cos(a) * 92.0, sin(a) * 48.0 + 34.0)
					_poly(n, [top, top.lerp(tip, 0.5) + Vector2(0, -26), tip, top.lerp(tip, 0.5) + Vector2(0, -4)], color.lightened(0.04 * (leaf % 2)))
			x += rng.randf_range(80, 140)
		elif map_index == 3: # snowy pine forest
			var h := rng.randf_range(90, 190)
			for tier in range(3):
				var y := base - h * (0.12 + tier * 0.27)
				var w := h * (0.34 - tier * 0.07)
				_poly(n, [Vector2(x - w, y), Vector2(x, y - h * 0.38), Vector2(x + w, y)], color.darkened(0.04 * (tier % 2)))
				_poly(n, [Vector2(x - w * 0.42, y - h * 0.22), Vector2(x, y - h * 0.38), Vector2(x + w * 0.42, y - h * 0.22), Vector2(x, y - h * 0.26)], color.lightened(0.45))
			n.draw_circle(Vector2(x + 30, base + 20), rng.randf_range(30, 55), color.lightened(0.12 * (2 - i)))
			x += rng.randf_range(60, 130)
		else: # temple ruins
			var h := rng.randf_range(90, 250)
			var w := rng.randf_range(26, 44)
			_poly(n, [Vector2(x, base), Vector2(x + 3, base - h), Vector2(x + w * 0.4, base - h + 14), Vector2(x + w * 0.7, base - h - 9), Vector2(x + w, base - h + 6), Vector2(x + w + 3, base)], color)
			n.draw_rect(Rect2(x + w * 0.62, base - h + 12, 5, h - 12), color.lightened(0.1))
			if rng.randf() < 0.4:
				n.draw_arc(Vector2(x + w + 55, base - h * 0.6), 58.0, PI, TAU, 20, color, 20.0, true)
			n.draw_circle(Vector2(x + rng.randf_range(40, 100), base + 6), rng.randf_range(24, 52), color)
			x += rng.randf_range(120, 230)

## The fortress has no ground. Each layer repeats every `period` pixels so that
## falling out of the bottom and back in at the top is seamless.
func _draw_keep_layer(n: Node2D, i: int, k: int) -> void:
	var color: Color = [THEMES[KEEP].far, THEMES[KEEP].mid, THEMES[KEEP].near][i]
	var start := -2300.0
	var end: float = world.x * DEPTHS[i] + 2300.0
	var period: float = world.y * DEPTHS[i]
	var top := k * period
	var height := period
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + i
	var x := start
	while x < end:
		if i == 0: # distant towers with lit slit windows
			var w := rng.randf_range(70, 150)
			n.draw_rect(Rect2(x, top, w, height), color)
			n.draw_rect(Rect2(x, top, 6, height), color.lightened(0.1))
			var lit := rng.randf_range(0, period)
			for _once in range(1):
				var y := k * period + lit
				for column in range(int(w / 44.0)):
					var at := Vector2(x + 22 + column * 44, y)
					n.draw_rect(Rect2(at + Vector2(-5, 0), Vector2(10, 22)), Color("#ffca6e", 0.4))
					n.draw_circle(at, 5.0, Color("#ffca6e", 0.4))
			x += w + rng.randf_range(90, 220)
		elif i == 1: # stone bridges on pointed arches
			var w := rng.randf_range(260, 420)
			var offset := rng.randf_range(0, period)
			for _once in range(1):
				var y := k * period + offset
				n.draw_rect(Rect2(x, y, w, 24), color)
				n.draw_rect(Rect2(x, y, w, 5), color.lightened(0.16))
				for post in range(int(w / 20.0)):
					n.draw_rect(Rect2(x + post * 20 + 4, y - 18, 5, 18), color)
				n.draw_rect(Rect2(x, y - 22, w, 5), color)
				for arch in range(int(w / 100.0)):
					var ax := x + arch * 100.0
					_poly(n, [Vector2(ax, y + 22), Vector2(ax + 16, y + 22), Vector2(ax + 16, y + 56), Vector2(ax, y + 96)], color)
					_poly(n, [Vector2(ax + 16, y + 22), Vector2(ax + 50, y + 24), Vector2(ax + 16, y + 56)], color)
					_poly(n, [Vector2(ax + 100, y + 22), Vector2(ax + 84, y + 22), Vector2(ax + 84, y + 56), Vector2(ax + 100, y + 96)], color)
					_poly(n, [Vector2(ax + 84, y + 22), Vector2(ax + 50, y + 24), Vector2(ax + 84, y + 56)], color)
			x += w + rng.randf_range(160, 340)
		else: # giant clockwork and hanging chains
			var r := rng.randf_range(80, 150)
			var offset := rng.randf_range(0, period)
			var chain := rng.randf_range(160, 300)
			for _once in range(1):
				var at := Vector2(x, k * period + offset)
				for tooth in range(14):
					var out := Vector2.from_angle(TAU * tooth / 14.0)
					var side := out.orthogonal() * r * 0.11
					_poly(n, [at + out * r * 0.9 + side, at + out * r * 1.16 + side * 0.6, at + out * r * 1.16 - side * 0.6, at + out * r * 0.9 - side], color)
				n.draw_arc(at, r * 0.82, 0.0, TAU, 40, color, r * 0.26, true)
				for spoke in range(3):
					var out := Vector2.from_angle(PI * spoke / 3.0 + 0.3)
					n.draw_line(at - out * r * 0.8, at + out * r * 0.8, color, r * 0.14)
				n.draw_circle(at, r * 0.22, color)
				n.draw_circle(at, r * 0.08, Color("#d9a441", 0.5))
			for link in range(int(height / 22.0) + 1):
				n.draw_arc(Vector2(x + chain, top + link * 22.0), 9.0, 0.0, TAU, 12, color, 5.0)
			x += rng.randf_range(520, 820)

func _draw_motes(n: Node2D) -> void:
	var theme: Dictionary = THEMES[_theme()]
	var view := get_viewport_rect().size / camera.zoom.x
	var centre := camera.get_screen_center_position()
	for m: Vector3 in _mote_list:
		var p := Vector2(
			fposmod(m.x + sin(_clock * (0.6 + m.z) + m.x) * 40.0 + _clock * 18.0 * m.z - centre.x, view.x),
			fposmod(m.y + _clock * theme.fall * (0.5 + m.z) - centre.y, view.y)) - view * 0.5
		if map_index == 1: # tumbling leaves
			var a := _clock * 2.0 + m.x
			var u := Vector2(cos(a), sin(a)) * 7.0
			n.draw_colored_polygon(PackedVector2Array([p - u, p + u.orthogonal() * 0.45, p + u, p - u.orthogonal() * 0.45]), theme.mote)
		elif map_index == KEEP: # air rushing past as you fall
			n.draw_line(p, p + Vector2(0, 16.0 + m.z * 34.0), Color(theme.mote, 0.12 + m.z * 0.2), 2.0)
		else:
			n.draw_texture_rect(Art.puff(), Rect2(p, Vector2.ONE * (4.0 + m.z * 6.0)), false, theme.mote)

func _make_grain() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 5 + map_index
	noise.frequency = 0.05
	var src := noise.get_seamless_image(128, 128)
	var rock: Color = THEMES[_theme()].rock
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for x in range(128):
		for y in range(128):
			var v := src.get_pixel(x, y).r
			# three flat tones give a hand-painted look
			var tone := rock.darkened(0.16) if v < 0.42 else (rock.lightened(0.09) if v > 0.66 else rock)
			img.set_pixel(x, y, tone)
	return ImageTexture.create_from_image(img)

func _outline(r: Rect2, rng: RandomNumberGenerator) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var rough := 0.0 if map_index == 0 else 1.0
	pts.append(r.position + Vector2(6, 0))
	pts.append(Vector2(r.end.x - 6, r.position.y))
	pts.append(Vector2(r.end.x, r.position.y + 7))
	var steps := int(r.size.y / 45.0)
	for i in range(1, steps):
		pts.append(Vector2(r.end.x + rng.randf_range(0, 5) * rough, r.position.y + i * r.size.y / steps))
	pts.append(Vector2(r.end.x - 5, r.end.y))
	steps = int(r.size.x / 38.0)
	for i in range(1, steps):
		pts.append(Vector2(r.end.x - i * r.size.x / steps, r.end.y + rng.randf_range(1, 15) * rough))
	pts.append(Vector2(r.position.x + 5, r.end.y))
	steps = int(r.size.y / 45.0)
	for i in range(steps - 1, 0, -1):
		pts.append(Vector2(r.position.x - rng.randf_range(0, 5) * rough, r.position.y + i * r.size.y / steps))
	pts.append(Vector2(r.position.x, r.position.y + 7))
	return pts

func _draw_block(n: Node2D, r: Rect2, solids: Array, rng: RandomNumberGenerator) -> void:
	var theme: Dictionary = THEMES[_theme()]
	var frost: bool = Data.MAPS[map_index].get("frost", false)
	var cherry: bool = Data.MAPS[map_index].get("cherry", false)
	var lab: bool = Data.MAPS[map_index].get("lab", false)
	if cherry:
		_cherry_deco(n, r, rng)
	elif lab:
		pass
	elif frost:
		_frost_deco(n, r, rng)
	else:
		_props(n, r, solids, rng)
	if r.end.y < world.y - 1.0 and not Data.MAPS[map_index].get("solo", false) and not frost and not cherry and not lab:
		_hanging(n, r, rng)
	var pts := _outline(r, rng)
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append(p / 256.0)
	n.draw_colored_polygon(pts, Color.WHITE, uvs, _grain)
	n.draw_rect(Rect2(r.position.x + 3, r.end.y - 12, r.size.x - 6, 12), Color(0, 0, 0, 0.22))
	match map_index:
		0: _metal(n, r)
		1, VALE: _soil(n, r, rng)
		2: _bricks(n, r, rng)
		3: _ice(n, r, rng)
		_:
			if Data.MAPS[map_index].get("frost", false):
				_ice(n, r, rng)
			elif Data.MAPS[map_index].get("cherry", false):
				_stone(n, r, rng)
			elif lab:
				_metal(n, r)
		KEEP: _slate(n, r, rng)
	var closed := pts.duplicate()
	closed.append(pts[0])
	n.draw_polyline(closed, INK, 4.0, true)
	_surface(n, r, theme.top, rng)

func _metal(n: Node2D, r: Rect2) -> void:
	for i in range(1, int(r.size.x / 90.0) + 1):
		var x := r.position.x + i * 90.0
		if x < r.end.x - 10:
			n.draw_line(Vector2(x, r.position.y + 12), Vector2(x, r.end.y), Color(0, 0, 0, 0.4), 3.0)
			n.draw_line(Vector2(x + 3, r.position.y + 12), Vector2(x + 3, r.end.y), Color(1, 1, 1, 0.14), 2.0)
	for i in range(int(r.size.x / 45.0)):
		for y in [r.position.y + 19.0, r.end.y - 8.0]:
			n.draw_circle(Vector2(r.position.x + 14 + i * 45, y), 2.6, Color("#c3ccd6"))

func _soil(n: Node2D, r: Rect2, rng: RandomNumberGenerator) -> void:
	for i in range(int(r.get_area() / 5200.0)):
		var p := Vector2(rng.randf_range(r.position.x + 10, r.end.x - 10), rng.randf_range(r.position.y + 22, maxf(r.position.y + 23, r.end.y - 8)))
		var s := rng.randf_range(4, 10)
		_poly(n, [p + Vector2(-s, 0), p + Vector2(-s * 0.4, -s * 0.7), p + Vector2(s * 0.7, -s * 0.5), p + Vector2(s, s * 0.2), p + Vector2(0, s * 0.6)], Color("#b8967a"))
		n.draw_line(p + Vector2(-s * 0.5, -s * 0.5), p + Vector2(s * 0.5, -s * 0.4), Color("#dcc4a6"), 2.0)

func _bricks(n: Node2D, r: Rect2, rng: RandomNumberGenerator) -> void:
	var row := 0
	var y := r.position.y + 12.0
	while y < r.end.y - 4:
		n.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(0, 0, 0, 0.35), 2.5)
		var x := r.position.x + (24.0 if row % 2 == 0 else 52.0)
		while x < r.end.x - 4:
			n.draw_line(Vector2(x, y), Vector2(x, minf(y + 22, r.end.y)), Color(0, 0, 0, 0.35), 2.5)
			if rng.randf() < 0.18:
				n.draw_polyline(PackedVector2Array([Vector2(x + 8, y + 3), Vector2(x + 17, y + 10), Vector2(x + 13, y + 19)]), Color(0, 0, 0, 0.4), 1.5)
			x += 56.0
		y += 22.0
		row += 1

func _ice(n: Node2D, r: Rect2, rng: RandomNumberGenerator) -> void:
	for i in range(int(r.get_area() / 4200.0)):
		var p := Vector2(rng.randf_range(r.position.x + 8, r.end.x - 30), rng.randf_range(r.position.y + 18, maxf(r.position.y + 19, r.end.y - 14)))
		var length := rng.randf_range(8, 22)
		n.draw_line(p, p + Vector2(length, -length * 0.6), Color(1, 1, 1, 0.45), 2.5)
		n.draw_line(p + Vector2(6, 3), p + Vector2(6 + length * 0.5, 3 - length * 0.3), Color(1, 1, 1, 0.25), 1.5)

func _slate(n: Node2D, r: Rect2, rng: RandomNumberGenerator) -> void:
	var y := r.position.y + 22.0
	var row := 0
	while y < r.end.y - 6:
		n.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(0, 0, 0, 0.4), 2.5)
		y += 24.0
		row += 1
	var x := r.position.x + 40.0
	while x < r.end.x - 12:
		n.draw_line(Vector2(x, r.position.y + 12), Vector2(x, r.end.y - 4), Color(0, 0, 0, 0.32), 2.5)
		x += rng.randf_range(46, 78)

func _surface(n: Node2D, r: Rect2, color: Color, rng: RandomNumberGenerator) -> void:
	if map_index == KEEP: # brass walkway edge with studs
		n.draw_rect(Rect2(r.position + Vector2(-3, -2), Vector2(r.size.x + 6, 12)), color)
		n.draw_rect(Rect2(r.position + Vector2(-3, -2), Vector2(r.size.x + 6, 4)), color.lightened(0.4))
		n.draw_rect(Rect2(r.position + Vector2(-3, -2), Vector2(r.size.x + 6, 12)), INK, false, 2.5)
		var sx := r.position.x + 12.0
		while sx < r.end.x - 8:
			n.draw_circle(Vector2(sx, r.position.y + 5), 2.4, Color("#6b4a14"))
			sx += 26.0
		return
	if map_index == 0: # painted hazard edge
		n.draw_rect(Rect2(r.position + Vector2(2, 0), Vector2(r.size.x - 4, 10)), color)
		var x := r.position.x + 6
		while x < r.end.x - 22:
			_poly(n, [Vector2(x, r.position.y), Vector2(x + 11, r.position.y), Vector2(x + 19, r.position.y + 10), Vector2(x + 8, r.position.y + 10)], INK)
			x += 24.0
		n.draw_line(r.position + Vector2(3, 11), Vector2(r.end.x - 3, r.position.y + 11), INK, 2.5)
		return
	if map_index == 3: # a thick, lumpy snow cap
		var sx := r.position.x + 8
		while sx < r.end.x - 6:
			var lump := rng.randf_range(6, 11)
			n.draw_circle(Vector2(sx, r.position.y + 5), lump + 2.0, Color("#b9d8ee"))
			n.draw_circle(Vector2(sx, r.position.y + 2), lump, color)
			sx += rng.randf_range(11, 19)
		n.draw_rect(Rect2(r.position + Vector2(1, -4), Vector2(r.size.x - 2, 9)), color)
		n.draw_line(r.position + Vector2(2, -4), Vector2(r.end.x - 2, r.position.y - 4), Color("#7fa6c6"), 2.0)
		return
	var thickness := 11.0 if map_index == 1 or map_index == VALE else 7.0
	var x := r.position.x + 4
	while x < r.end.x - 4:
		var drip := rng.randf_range(4, 10) if map_index == 1 or map_index == VALE else rng.randf_range(2, 6)
		n.draw_circle(Vector2(x, r.position.y + thickness - 2), drip, color.darkened(0.28))
		n.draw_circle(Vector2(x, r.position.y + thickness - 5), drip * 0.85, color)
		x += rng.randf_range(9, 16) if map_index == 1 or map_index == VALE else rng.randf_range(14, 40)
	n.draw_rect(Rect2(r.position + Vector2(1, -3), Vector2(r.size.x - 2, thickness)), color)
	n.draw_line(r.position + Vector2(4, -1), Vector2(r.end.x - 4, r.position.y - 1), color.lightened(0.4), 2.5)
	n.draw_line(r.position + Vector2(2, -4), Vector2(r.end.x - 2, r.position.y - 4), INK, 2.0)
	x = r.position.x + 8
	while x < r.end.x - 8:
		var h := rng.randf_range(7, 15)
		_poly(n, [Vector2(x - 4, r.position.y - 3), Vector2(x - 5, r.position.y - h * 0.8), Vector2(x, r.position.y - 6), Vector2(x + 2, r.position.y - h), Vector2(x + 5, r.position.y - 3)], color.darkened(rng.randf_range(0.0, 0.2)))
		if map_index == 1 and rng.randf() < 0.07:
			var bloom := Vector2(x + 7, r.position.y - 12)
			n.draw_line(bloom, bloom + Vector2(0, 9), color.darkened(0.3), 2.0)
			n.draw_circle(bloom, 4.0, [Color("#ff6b81"), Color("#ffe066"), Color("#ffffff")][rng.randi() % 3])
			n.draw_circle(bloom, 1.6, Color("#b5651d"))
		x += rng.randf_range(16, 34)

func _hanging(n: Node2D, r: Rect2, rng: RandomNumberGenerator) -> void:
	var x := r.position.x + rng.randf_range(20, 70)
	while x < r.end.x - 14:
		var length := rng.randf_range(24, 82)
		if map_index == KEEP: # lanterns on chains and torn banners
			if rng.randf() < 0.5:
				for link in range(int(length / 9.0)):
					n.draw_arc(Vector2(x, r.end.y + 6 + link * 9), 4.0, 0, TAU, 10, Color("#8a7a4a"), 2.0)
				var lamp := Vector2(x, r.end.y + length + 10)
				n.draw_texture_rect(Art.puff(), Rect2(lamp - Vector2(60, 60), Vector2(120, 120)), false, Color("#ffb347", 0.34))
				_poly(n, [lamp + Vector2(-10, -9), lamp + Vector2(10, -9), lamp + Vector2(7, 11), lamp + Vector2(-7, 11)], INK)
				_poly(n, [lamp + Vector2(-6, -6), lamp + Vector2(6, -6), lamp + Vector2(4, 8), lamp + Vector2(-4, 8)], Color("#ffd98a"))
			elif x < r.end.x - 34:
				_poly(n, [Vector2(x, r.end.y - 2), Vector2(x + 28, r.end.y - 2), Vector2(x + 28, r.end.y + length), Vector2(x + 14, r.end.y + length - 14), Vector2(x, r.end.y + length)], Color("#6e2742"))
				n.draw_circle(Vector2(x + 14, r.end.y + length * 0.4), 6.0, Color("#d9a441"))
		elif map_index == 0: # chains and lamps
			for link in range(int(length / 9.0)):
				n.draw_arc(Vector2(x, r.end.y + 6 + link * 9), 4.0, 0, TAU, 10, Color("#8b95a3"), 2.0)
			if rng.randf() < 0.5:
				var lamp := Vector2(x, r.end.y + length + 8)
				n.draw_texture_rect(Art.puff(), Rect2(lamp - Vector2(55, 40), Vector2(110, 110)), false, Color("#ffe39a", 0.3))
				_poly(n, [lamp + Vector2(-13, 4), lamp + Vector2(-6, -8), lamp + Vector2(6, -8), lamp + Vector2(13, 4)], Color("#323a46"))
				n.draw_circle(lamp + Vector2(0, 5), 5.0, Color("#fff2b8"))
		elif map_index == 3: # icicles
			for k in range(rng.randi_range(2, 4)):
				var ix := x + k * 11.0
				if ix > r.end.x - 8:
					break
				var drop := rng.randf_range(14, 46)
				_poly(n, [Vector2(ix - 6, r.end.y - 2), Vector2(ix + 6, r.end.y - 2), Vector2(ix, r.end.y + drop)], Color("#cdeaff", 0.95))
				n.draw_line(Vector2(ix - 2, r.end.y), Vector2(ix, r.end.y + drop * 0.8), Color.WHITE, 1.5)
		else: # vines
			var pts := PackedVector2Array()
			var sway := rng.randf_range(-12, 12)
			for i in range(6):
				var t := i / 5.0
				pts.append(Vector2(x + sin(t * PI * 1.6) * sway, r.end.y + t * length))
			var green := Color("#3f7a2e") if map_index == 1 else Color("#5d7040")
			n.draw_polyline(pts, green.darkened(0.3), 3.5, true)
			for i in range(1, 6):
				var side := 1.0 if i % 2 == 0 else -1.0
				_poly(n, [pts[i], pts[i] + Vector2(side * 7, -5), pts[i] + Vector2(side * 12, 2), pts[i] + Vector2(side * 5, 4)], green.lightened(0.08 * (i % 3)))
		x += rng.randf_range(60, 150)

## True when a prop of this width and height fits on top of r at x.
func _fits(x: float, y: float, w: float, h: float, solids: Array) -> bool:
	var area := Rect2(x - w * 0.5, y - h, w, h - 1)
	return not solids.any(func(s: Rect2): return s.intersects(area))

func _props(n: Node2D, r: Rect2, solids: Array, rng: RandomNumberGenerator) -> void:
	var x := r.position.x + rng.randf_range(40, 130)
	var y := r.position.y
	while x < r.end.x - 40:
		var kind := rng.randi() % 3
		if map_index == KEEP:
			if kind == 0 and _fits(x, y, 24, 60, solids): # brazier
				n.draw_line(Vector2(x, y), Vector2(x, y - 30), Color("#8a6a24"), 6.0)
				_poly(n, [Vector2(x - 12, y - 40), Vector2(x + 12, y - 40), Vector2(x + 6, y - 28), Vector2(x - 6, y - 28)], Color("#d9a441"))
				n.draw_texture_rect(Art.puff(), Rect2(x - 45, y - 90, 90, 90), false, Color("#8f7aff", 0.4))
				_poly(n, [Vector2(x - 9, y - 40), Vector2(x, y - 62), Vector2(x + 9, y - 40)], Color("#9d86ff"))
				_poly(n, [Vector2(x - 4, y - 40), Vector2(x, y - 51), Vector2(x + 4, y - 40)], Color("#eae4ff"))
		elif map_index == 0:
			if kind == 0 and _fits(x, y, 50, 90, solids): # stacked crates
				for box in [Rect2(x - 24, y - 36, 36, 36), Rect2(x + 13, y - 28, 28, 28), Rect2(x - 16, y - 64, 28, 28)]:
					n.draw_rect(box, INK)
					n.draw_rect(box.grow(-3), Color("#8d6a42"))
					n.draw_line(box.position + Vector2(4, 4), box.end - Vector2(4, 4), Color("#5e4428"), 4.0)
					n.draw_rect(box.grow(-5), Color("#b58b58"), false, 2.5)
			elif kind == 1 and _fits(x, y, 30, 60, solids): # barrel
				n.draw_rect(Rect2(x - 15, y - 42, 30, 42), INK)
				n.draw_rect(Rect2(x - 12, y - 39, 24, 37), Color("#a8453a"))
				for band_y in [y - 30, y - 12]:
					n.draw_line(Vector2(x - 12, band_y), Vector2(x + 12, band_y), Color("#d9a08f"), 3.0)
		elif map_index == 1 or map_index == VALE:
			if kind == 0 and _fits(x, y, 70, 150, solids): # young tree
				n.draw_polyline(PackedVector2Array([Vector2(x, y), Vector2(x - 6, y - 50), Vector2(x + 2, y - 100)]), Color("#3b2a1c"), 14.0, true)
				n.draw_polyline(PackedVector2Array([Vector2(x, y), Vector2(x - 6, y - 50), Vector2(x + 2, y - 100)]), Color("#7a5434"), 9.0, true)
				for blob in [Vector3(-26, -102, 24), Vector3(27, -104, 25), Vector3(2, -128, 30), Vector3(2, -100, 26)]:
					n.draw_circle(Vector2(x + blob.x, y + blob.y), blob.z + 2, Color("#1f4426"))
					n.draw_circle(Vector2(x + blob.x, y + blob.y), blob.z, Color("#3f8a3a"))
					n.draw_circle(Vector2(x + blob.x - 6, y + blob.y - 8), blob.z * 0.45, Color("#68b24a"))
			elif kind == 1: # bush
				for blob in [Vector3(-17, -9, 14), Vector3(2, -17, 18), Vector3(21, -8, 13)]:
					n.draw_circle(Vector2(x + blob.x, y + blob.y), blob.z + 2, Color("#1f4426"))
					n.draw_circle(Vector2(x + blob.x, y + blob.y), blob.z, Color("#4d9a3c"))
		elif map_index == 3:
			if kind == 0 and _fits(x, y, 70, 130, solids): # pine
				n.draw_rect(Rect2(x - 6, y - 22, 12, 22), Color("#4a3526"))
				for tier in range(3):
					var ty := y - 18 - tier * 30
					var w := 38.0 - tier * 8.0
					_poly(n, [Vector2(x - w - 3, ty + 2), Vector2(x, ty - 49), Vector2(x + w + 3, ty + 2)], INK)
					_poly(n, [Vector2(x - w, ty), Vector2(x, ty - 45), Vector2(x + w, ty)], Color("#2f6b55"))
					_poly(n, [Vector2(x - w * 0.45, ty - 25), Vector2(x, ty - 45), Vector2(x + w * 0.45, ty - 25), Vector2(x, ty - 29)], Color("#f4faff"))
			elif kind == 1 and _fits(x, y, 40, 70, solids): # snowman
				for ball in [Vector2(-17, 18), Vector2(-42, 13), Vector2(-60, 9)]:
					n.draw_circle(Vector2(x, y + ball.x), ball.y + 2, Color("#6b8fae"))
					n.draw_circle(Vector2(x, y + ball.x), ball.y, Color("#eef7ff"))
				_poly(n, [Vector2(x, y - 61), Vector2(x + 15, y - 58), Vector2(x, y - 56)], Color("#ff8a2a"))
				for eye in [-3.0, 4.0]:
					n.draw_circle(Vector2(x + eye, y - 63), 1.8, INK)
		else:
			var h := rng.randf_range(50, 105)
			if kind == 0 and _fits(x, y, 40, h + 14, solids): # broken column
				_poly(n, [Vector2(x - 14, y), Vector2(x - 14, y - h), Vector2(x - 3, y - h + 11), Vector2(x + 6, y - h - 8), Vector2(x + 14, y - h + 3), Vector2(x + 14, y)], Color("#6e6558"))
				for flute in [-7.0, 1.0, 9.0]:
					n.draw_line(Vector2(x + flute, y - 8), Vector2(x + flute, y - h + 14), Color("#9d9280"), 3.0)
				n.draw_rect(Rect2(x - 19, y - 9, 38, 9), Color("#9d9280"))
			elif kind == 1 and _fits(x, y, 20, 60, solids): # torch
				n.draw_line(Vector2(x, y), Vector2(x, y - 40), Color("#3a2a20"), 6.0)
				n.draw_texture_rect(Art.puff(), Rect2(x - 45, y - 92, 90, 90), false, Color("#2f9bff", 0.5) if Data.MAPS[map_index].get("solo", false) else Color("#ff9a3c", 0.42))
				_poly(n, [Vector2(x - 7, y - 42), Vector2(x, y - 62), Vector2(x + 7, y - 42)], Color("#3fb6ff") if Data.MAPS[map_index].get("solo", false) else Color("#ffb03a"))
				_poly(n, [Vector2(x - 3, y - 42), Vector2(x, y - 53), Vector2(x + 3, y - 42)], Color("#d8f4ff") if Data.MAPS[map_index].get("solo", false) else Color("#fff0a0"))
		x += rng.randf_range(130, 280)


# ---------------------------------------------------------------- the island

func _build_isle() -> void:
	var isle: Dictionary = Royale.level(map_index)
	var heights: PackedFloat32Array = isle.heights
	var chunk := 600.0
	for k in range(int(ceil(world.x / chunk))):
		var piece := Node2D.new()
		piece.draw.connect(_draw_ground.bind(piece, heights, k * chunk, (k + 1) * chunk, k))
		_blocks.add_child(piece)
	var groups := {}
	for t in isle.trees:
		var key := int(t.pos.x / chunk)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(t)
	for key in groups:
		var piece := Node2D.new()
		piece.draw.connect(_draw_trees.bind(piece, groups[key]))
		_blocks.add_child(piece)
	for st in isle.structures:
		var piece := Node2D.new()
		piece.draw.connect(_draw_structure.bind(piece, st))
		_blocks.add_child(piece)

## Colour theme of this map (a downloaded map names the built-in theme it wants).
var _bank_lights: Node2D

## Story map: the SBI bank with police cars out front, drawn behind the solid blocks.
func _build_bank() -> void:
	var back := Node2D.new()
	back.draw.connect(_draw_bank.bind(back))
	_blocks.add_child(back)
	_blocks.move_child(back, 0)
	_bank_lights = Node2D.new()
	_bank_lights.draw.connect(_draw_bank_lights.bind(_bank_lights))
	_blocks.add_child(_bank_lights)

func _draw_bank(n: Node2D) -> void:
	var font := ThemeDB.fallback_font
	var gy := 1200.0
	# street and the bank building behind the fighters
	n.draw_rect(Rect2(-200, 700, 1750, 500), Color("#2b3550", 0.55))
	for i in range(8):
		n.draw_rect(Rect2(40 + i * 200, 780 + (i % 3) * 40, 90, 420), Color("#222a40", 0.5))
	n.draw_rect(Rect2(1500, 640, 2400, 560), Color("#cfd8e6"))
	n.draw_rect(Rect2(1500, 640, 2400, 560), INK, false, 5.0)
	for i in range(14):
		n.draw_rect(Rect2(1520 + i * 172, 660, 6, 530), Color("#b3bfd2"))
	n.draw_rect(Rect2(1500, 1100, 2400, 100), Color("#9aa7bd"))
	# roof sign block, stepped like the drawing
	n.draw_rect(Rect2(1500, 500, 2400, 140), Color("#1b5fa8"))
	n.draw_rect(Rect2(1500, 500, 2400, 140), INK, false, 5.0)
	n.draw_rect(Rect2(1500, 420, 700, 80), Color("#174d88"))
	n.draw_rect(Rect2(1500, 420, 700, 80), INK, false, 5.0)
	n.draw_string(font, Vector2(1740, 618), "SBI", HORIZONTAL_ALIGNMENT_LEFT, -1, 120, Color("#ffffff"))
	n.draw_circle(Vector2(1650, 570), 46.0, Color("#ffffff"))
	n.draw_circle(Vector2(1650, 570), 38.0, Color("#1b9be0"))
	n.draw_circle(Vector2(1650, 570), 12.0, Color("#ffffff"))
	n.draw_rect(Rect2(1644, 570, 12, 30), Color("#ffffff"))
	n.draw_string(font, Vector2(2900, 600), "STATE BANK", HORIZONTAL_ALIGNMENT_LEFT, -1, 60, Color("#dbe9ff"))
	# teller desks, safe and the hostages sitting against the back wall
	n.draw_rect(Rect2(3560, 760, 260, 440), Color("#5a6575"))
	n.draw_rect(Rect2(3560, 760, 260, 440), INK, false, 4.0)
	n.draw_circle(Vector2(3690, 980), 70.0, Color("#8c97a8"))
	n.draw_circle(Vector2(3690, 980), 70.0, INK, false, 4.0)
	n.draw_circle(Vector2(3690, 980), 12.0, INK)
	for hx in [3100.0, 3260.0, 3420.0]:
		var base := Vector2(hx, gy)
		n.draw_circle(base + Vector2(0, -82), 14.0, Color("#f3ead8"))
		n.draw_circle(base + Vector2(0, -82), 14.0, INK, false, 2.5)
		n.draw_line(base + Vector2(0, -68), base + Vector2(0, -28), INK, 3.0)
		n.draw_line(base + Vector2(0, -28), base + Vector2(-14, 0), INK, 3.0)
		n.draw_line(base + Vector2(0, -28), base + Vector2(14, 0), INK, 3.0)
		n.draw_line(base + Vector2(0, -60), base + Vector2(-20, -90), INK, 3.0)
		n.draw_line(base + Vector2(0, -60), base + Vector2(20, -90), INK, 3.0)
	for bx in [1250.0]: # crate cover
		n.draw_rect(Rect2(bx, 1100, 100, 100), Color("#9a6a3a"))
		n.draw_rect(Rect2(bx, 1100, 100, 100), INK, false, 4.0)
		n.draw_line(Vector2(bx, 1100), Vector2(bx + 100, 1200), INK, 3.0)
		n.draw_line(Vector2(bx + 100, 1100), Vector2(bx, 1200), INK, 3.0)

func _draw_bank_lights(n: Node2D) -> void:
	var font := ThemeDB.fallback_font
	# two police cars
	for cx in [300.0, 900.0]:
		var body := Rect2(cx, 1130, 330, 70)
		n.draw_rect(Rect2(cx + 70, 1090, 170, 44), Color("#dfe9f5"))
		n.draw_rect(Rect2(cx + 70, 1090, 170, 44), INK, false, 3.0)
		n.draw_rect(Rect2(cx + 84, 1098, 66, 30), Color("#7fc4ee"))
		n.draw_rect(Rect2(cx + 160, 1098, 66, 30), Color("#7fc4ee"))
		n.draw_rect(body, Color("#6aa9dc"))
		n.draw_rect(body, INK, false, 4.0)
		n.draw_string(font, Vector2(cx + 82, 1182), "POLICE", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color("#ffffff"))
		for wx in [cx + 70.0, cx + 262.0]:
			n.draw_circle(Vector2(wx, 1200), 24.0, INK)
			n.draw_circle(Vector2(wx, 1200), 11.0, Color("#aab4c4"))
	var on := int(_clock * 4.0) % 2 == 0
	for cx in [300.0, 900.0]:
		var red := Color("#ff2a2a") if on else Color("#5a1010")
		var blue := Color("#2a6aff") if not on else Color("#102050")
		n.draw_rect(Rect2(cx + 120, 1078, 30, 14), red)
		n.draw_rect(Rect2(cx + 160, 1078, 30, 14), blue)
		if on:
			n.draw_circle(Vector2(cx + 135, 1076), 40.0, Color(1, 0.2, 0.2, 0.18))
		else:
			n.draw_circle(Vector2(cx + 175, 1076), 40.0, Color(0.2, 0.4, 1.0, 0.18))

## "Solo Leveling" dungeon look for the Neon Arena: a huge magic circle, dungeon gates, floating crystals and shadow soldiers.
var _solo_back: Node2D
var _solo_front: Node2D

func _build_solo() -> void:
	_solo_back = Node2D.new()
	_solo_back.draw.connect(_draw_solo_back.bind(_solo_back))
	_blocks.add_child(_solo_back)
	_blocks.move_child(_solo_back, 0)
	_solo_front = Node2D.new()
	_solo_front.draw.connect(_draw_solo_front.bind(_solo_front))
	_blocks.add_child(_solo_front)

func _draw_solo_back(n: Node2D) -> void:
	var blue := Color("#3fb6ff")
	var c := Vector2(1400, 620)
	# the big summoning circle, slowly turning
	for k in range(4):
		var r := 520.0 - k * 70.0
		n.draw_arc(c, r, 0, TAU, 96, Color(blue, 0.30 - k * 0.05), 5.0 - k)
	for i in range(12):
		var a := _clock * 0.15 + i * TAU / 12.0
		var u := Vector2(cos(a), sin(a))
		n.draw_line(c + u * 300.0, c + u * 520.0, Color(blue, 0.22), 3.0)
		n.draw_circle(c + u * 520.0, 9.0, Color(blue, 0.45))
	var tri := PackedVector2Array()
	for i in range(4):
		var a2 := -_clock * 0.2 + i * TAU / 3.0
		tri.append(c + Vector2(cos(a2), sin(a2)) * 300.0)
	n.draw_polyline(tri, Color(blue, 0.4), 4.0)
	# dungeon gates: tall dark arches with a glowing rift
	for gx in [220.0, 2380.0]:
		n.draw_rect(Rect2(gx, 560, 200, 840), Color("#04071a"))
		n.draw_circle(Vector2(gx + 100, 560), 100.0, Color("#04071a"))
		n.draw_rect(Rect2(gx + 40, 600, 120, 800), Color(blue, 0.10 + 0.05 * sin(_clock * 2.0 + gx)))
		n.draw_arc(Vector2(gx + 100, 560), 100.0, PI, TAU, 24, Color(blue, 0.6), 4.0)
		n.draw_line(Vector2(gx, 560), Vector2(gx, 1400), Color(blue, 0.6), 4.0)
		n.draw_line(Vector2(gx + 200, 560), Vector2(gx + 200, 1400), Color(blue, 0.6), 4.0)
	# shadow soldiers standing guard, glowing eyes
	for sx in [700.0, 1000.0, 1800.0, 2100.0]:
		var base := Vector2(sx, 1400)
		var sh := Color("#02030c")
		n.draw_rect(Rect2(base.x - 16, base.y - 110, 32, 80), sh)
		n.draw_rect(Rect2(base.x - 14, base.y - 36, 12, 36), sh)
		n.draw_rect(Rect2(base.x + 2, base.y - 36, 12, 36), sh)
		n.draw_circle(base + Vector2(0, -126), 17.0, sh)
		n.draw_line(base + Vector2(18, -100), base + Vector2(44, -190), sh, 5.0)
		n.draw_circle(base + Vector2(-6, -128), 3.0, Color("#8fe0ff"))
		n.draw_circle(base + Vector2(6, -128), 3.0, Color("#8fe0ff"))
		n.draw_circle(base + Vector2(0, -128), 24.0 + sin(_clock * 3.0 + sx) * 3.0, Color(blue, 0.10))
	# floating crystals
	for i in range(9):
		var cx := 250.0 + i * 300.0
		var cy := 300.0 + (i % 3) * 120.0 + sin(_clock * 0.9 + i) * 14.0
		var h := 36.0 + (i % 4) * 8.0
		n.draw_colored_polygon(PackedVector2Array([Vector2(cx, cy - h), Vector2(cx + 16, cy), Vector2(cx, cy + h), Vector2(cx - 16, cy)]), Color(blue, 0.55))
		n.draw_circle(Vector2(cx, cy), h * 1.4, Color(blue, 0.07))

func _draw_solo_front(n: Node2D) -> void:
	var blue := Color("#3fb6ff")
	var solids: Array = Data.MAPS[map_index].solids
	# glowing edge on every platform
	for r: Rect2 in solids:
		var pulse := 0.55 + 0.25 * sin(_clock * 2.0 + r.position.x * 0.01)
		n.draw_rect(Rect2(r.position.x, r.position.y - 3, r.size.x, 5), Color(blue, pulse))
		n.draw_rect(Rect2(r.position.x, r.position.y - 14, r.size.x, 12), Color(blue, 0.10))
	# mist over the floor
	for i in range(10):
		var mx := fposmod(i * 330.0 + _clock * 24.0, 3300.0) - 250.0
		n.draw_texture_rect(Art.puff(), Rect2(mx, 1300 + (i % 2) * 30, 420, 130), false, Color(blue, 0.12))
	# mana sparks rising
	for i in range(40):
		var sx := fposmod(i * 71.0 + sin(_clock + i) * 20.0, 2800.0)
		var sy := 1500.0 - fposmod(_clock * (30.0 + (i % 5) * 12.0) + i * 97.0, 1500.0)
		n.draw_circle(Vector2(sx, sy), 2.0 + (i % 3), Color(blue, 0.7))

func _theme() -> int:
	if Data.MAPS[map_index].get("cherry", false):
		return CHERRY_THEME
	if Data.MAPS[map_index].get("frost", false):
		return FROST_THEME
	if Data.MAPS[map_index].get("solo", false):
		return FROST_THEME - 1
	return clampi(int(Data.MAPS[map_index].get("theme", map_index)), 0, THEMES.size() - 1)

func _gtop(y: float, x: float) -> Color:
	if map_index == NYC and y < Data.ROYALE_WATER - 50.0:
		return Color("#74c24a") if x > Royale.PARK.x and x < Royale.PARK.y else Color("#9a9ea6")
	return _ground_top(y)

func _gbody(y: float) -> Color:
	if map_index == NYC and y < Data.ROYALE_WATER - 50.0:
		return Color("#5f626b")
	return _ground_body(y)

static func _ground_top(y: float) -> Color:
	if y > Data.ROYALE_WATER - 50.0:
		return Color("#e9d59b")
	if y < 1080.0:
		return Color("#f1f6fb")
	if y < 1400.0:
		return Color("#9a948a").lerp(Color("#6fbf3f"), clampf((y - 1250.0) / 150.0, 0.0, 1.0))
	return Color("#7acb45").lerp(Color("#e9d59b"), clampf((y - 1850.0) / 140.0, 0.0, 1.0))

static func _ground_body(y: float) -> Color:
	if y < 1250.0:
		return Color("#6d6a72")
	return Color("#8a6a45").lerp(Color("#cdb274"), clampf((y - 1880.0) / 110.0, 0.0, 1.0))

func _draw_ground(n: Node2D, heights: PackedFloat32Array, x0: float, x1: float, k: int) -> void:
	var step := Royale.STEP
	var i0 := int(x0 / step)
	var i1 := mini(int(x1 / step) + 1, heights.size() - 1)
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in range(i0, i1 + 1):
		pts.append(Vector2(i * step, heights[i]))
		cols.append(_gbody(heights[i]))
	for i in range(i1, i0 - 1, -1):
		pts.append(Vector2(i * step, world.y))
		cols.append(Color("#3a2c22"))
	n.draw_polygon(pts, cols)
	var top := PackedVector2Array()
	var top_cols := PackedColorArray()
	var strata := PackedVector2Array()
	for i in range(i0, i1 + 1):
		top.append(Vector2(i * step, heights[i]))
		top_cols.append(_gtop(heights[i], i * step))
		strata.append(Vector2(i * step, heights[i] + 46.0 + sin(i * 0.4) * 5.0))
	n.draw_polyline(top, INK, 24.0, true)
	n.draw_polyline_colors(top, top_cols, 17.0, true)
	n.draw_polyline(strata, Color(0, 0, 0, 0.16), 5.0, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5000 + k
	for i in range(i0, i1, 2):
		var y := heights[i]
		var x := i * step
		if y > Data.ROYALE_WATER - 30.0 and y < Data.ROYALE_WATER + 120.0:
			continue
		if map_index == NYC and (x < Royale.PARK.x or x > Royale.PARK.y):
			continue
		if rng.randf() < 0.55:
			var c := _gtop(y, x).darkened(0.2)
			for b in range(3):
				var bx := x + b * 5.0
				n.draw_line(Vector2(bx, y - 6.0), Vector2(bx + rng.randf_range(-3, 3), y - rng.randf_range(10, 19)), c, 2.2, true)
		elif rng.randf() < 0.18 and y < Data.ROYALE_WATER - 40.0:
			var rr := rng.randf_range(7, 15)
			n.draw_circle(Vector2(x, y + 2.0), rr + 2.0, INK)
			n.draw_circle(Vector2(x, y + 2.0), rr, Color("#9aa0a6"))
			n.draw_circle(Vector2(x - rr * 0.3, y - rr * 0.2), rr * 0.4, Color("#c4c9cd"))
	for i in range(i0, i1, 5): # buried stones
		if rng.randf() < 0.5:
			var at := Vector2(i * step + rng.randf_range(-6, 6), heights[i] + rng.randf_range(70, 300))
			n.draw_circle(at, rng.randf_range(6, 16), Color(0, 0, 0, 0.14))

func _draw_trees(n: Node2D, list: Array) -> void:
	for t in list:
		var at: Vector2 = t.pos
		var k: float = t.size
		if t.kind == 0: # palm
			var lean := sin(at.x * 0.013) * 26.0
			var tip := at + Vector2(lean, -150.0 * k)
			n.draw_polyline(PackedVector2Array([at, at + Vector2(lean * 0.3, -70.0 * k), tip]), INK, 14.0 * k, true)
			n.draw_polyline(PackedVector2Array([at, at + Vector2(lean * 0.3, -70.0 * k), tip]), Color("#a8793f"), 9.0 * k, true)
			for leaf in range(7):
				var a := -PI + leaf * PI / 6.0
				var end := tip + Vector2(cos(a) * 92.0 * k, sin(a) * 40.0 * k + 38.0 * k)
				var mid := tip.lerp(end, 0.5) + Vector2(0, -26.0 * k)
				n.draw_colored_polygon(PackedVector2Array([tip, mid + Vector2(0, -7), end, mid + Vector2(0, 8)]), Color("#2f8f3f").lightened(0.06 * (leaf % 2)))
			n.draw_circle(tip + Vector2(-6, 8), 5.0 * k, Color("#7a4d22"))
			n.draw_circle(tip + Vector2(7, 9), 5.0 * k, Color("#7a4d22"))
		else: # broadleaf tree
			var h := 120.0 * k
			n.draw_rect(Rect2(at.x - 8.0 * k, at.y - h * 0.6, 16.0 * k, h * 0.6), INK)
			n.draw_rect(Rect2(at.x - 5.5 * k, at.y - h * 0.6, 11.0 * k, h * 0.6), Color("#7a5230"))
			for blob in [Vector3(0, -h * 0.9, 52), Vector3(-34, -h * 0.72, 40), Vector3(34, -h * 0.74, 42), Vector3(2, -h * 1.12, 38)]:
				n.draw_circle(at + Vector2(blob.x, blob.y) * k * 0.9, blob.z * k * 0.9 + 3.0, INK)
			for blob in [Vector3(0, -h * 0.9, 52), Vector3(-34, -h * 0.72, 40), Vector3(34, -h * 0.74, 42), Vector3(2, -h * 1.12, 38)]:
				n.draw_circle(at + Vector2(blob.x, blob.y) * k * 0.9, blob.z * k * 0.9, Color("#3f9a3c"))
				n.draw_circle(at + Vector2(blob.x - 10, blob.y - 12) * k * 0.9, blob.z * k * 0.45, Color("#63bb4c"))

static func _box(n: Node2D, r: Rect2, fill: Color, line := INK, width := 3.0) -> void:
	n.draw_rect(r, fill)
	n.draw_rect(Rect2(r.position, Vector2(r.size.x, minf(5.0, r.size.y * 0.3))), fill.lightened(0.18))
	n.draw_rect(r, line, false, width)

func _draw_structure(n: Node2D, st: Dictionary) -> void:
	_draw_structure_body(n, st)
	if st.get("hides", false): # a leaf sign: soldiers inside cannot be seen from outside
		var rr: Rect2 = st.rect
		var at := Vector2(rr.position.x + rr.size.x * 0.5, rr.position.y - (84.0 if st.kind == "house" else 26.0))
		n.draw_circle(at, 15.0, INK)
		n.draw_circle(at, 12.0, Color("#3f9a3c"))
		n.draw_colored_polygon(PackedVector2Array([at + Vector2(-8, 4), at + Vector2(-2, -8), at + Vector2(8, -6), at + Vector2(4, 4), at + Vector2(-2, 8)]), Color("#b8f06a"))
		n.draw_line(at + Vector2(-8, 8), at + Vector2(3, -3), Color("#2a6a2a"), 2.0)

func _draw_structure_body(n: Node2D, st: Dictionary) -> void:
	var r: Rect2 = st.rect
	var parts: Array = st.get("parts", [])
	match st.kind:
		"office":
			var cols: Array = [Color("#8aa6bd"), Color("#b5a58f"), Color("#9aa3ad"), Color("#a9b8a0"), Color("#b98a7a")]
			var body: Color = cols[st.tone]
			var top_y: float = r.position.y + (180.0 if st.get("mast", false) else 0.0) + 20.0
			var shell := Rect2(r.position.x, top_y - 20.0, r.size.x, r.end.y - top_y + 20.0)
			n.draw_rect(shell, body.darkened(0.45))
			for wy in range(int((shell.size.y - 30.0) / 52.0)):
				for wx in range(int((shell.size.x - 30.0) / 40.0)):
					var lit := (wx * 7 + wy * 13 + int(shell.position.x)) % 5 == 0
					n.draw_rect(Rect2(shell.position.x + 22.0 + wx * 40.0, shell.position.y + 34.0 + wy * 52.0, 22.0, 30.0), Color("#ffe9a8") if lit else Color("#bfe0f5"))
			for part: Rect2 in parts:
				if part.size.y > 100.0 and part.size.x < 30.0 and part.size.y < 220.0 and part.position.y < top_y - 4.0:
					n.draw_rect(part, Color("#c9d0d8")) # antenna
				else:
					_box(n, part, body)
			n.draw_rect(Rect2(shell.position.x - 4.0, shell.position.y - 4.0, shell.size.x + 8.0, 12.0), INK)
			if st.get("mast", false):
				n.draw_circle(Vector2(r.position.x + r.size.x * 0.5, r.position.y + 4.0), 5.0, Color("#ff5f4d"))
		"avengers":
			var glass := Color("#6f8fb0")
			var shell := Rect2(r.position.x + 20.0, r.position.y + 130.0, r.size.x - 40.0, r.size.y - 130.0)
			n.draw_rect(shell, Color("#33455c"))
			for wy in range(int((shell.size.y - 40.0) / 46.0)):
				for wx in range(int((shell.size.x - 30.0) / 34.0)):
					var lit := (wx * 5 + wy * 3) % 4 == 0
					n.draw_rect(Rect2(shell.position.x + 22.0 + wx * 34.0, shell.position.y + 40.0 + wy * 46.0, 18.0, 28.0), Color("#fff1b8") if lit else Color("#9cc4e4"))
			for part: Rect2 in parts:
				if part.size.y > 100.0 and part.size.x < 40.0:
					_box(n, part, glass)
				elif part.size.y < 20.0 and part.position.y < r.position.y + 150.0:
					_box(n, part, Color("#d7e2ee"))
				else:
					_box(n, part, glass.lightened(0.1))
			# the crown, stepped
			var cx := r.position.x + r.size.x * 0.5
			var ty := r.position.y + 130.0
			_box(n, Rect2(cx - 150.0, ty - 14.0, 300.0, 20.0), Color("#d7e2ee"))
			for ring in [[130.0, 70.0], [80.0, 80.0]]:
				_box(n, Rect2(cx - ring[0], ty - 14.0 - ring[1] * 0.5, ring[0] * 2.0, 10.0), Color("#c8d6e6"))
			# the big A
			var ac := Vector2(cx, shell.position.y + 330.0)
			var glow := 0.9
			n.draw_texture_rect(Art.puff(), Rect2(ac - Vector2(170, 170), Vector2(340, 340)), false, Color("#8fd8ff", 0.35 * glow))
			var apex := ac + Vector2(0, -130)
			var l_foot := ac + Vector2(-100, 130)
			var r_foot := ac + Vector2(100, 130)
			for pass_i in range(2):
				var wdt := 34.0 if pass_i == 0 else 20.0
				var col := INK if pass_i == 0 else Color("#e9f6ff")
				n.draw_line(l_foot, apex, col, wdt)
				n.draw_line(r_foot, apex, col, wdt)
				n.draw_line(ac + Vector2(-52, 52), ac + Vector2(52, 52), col, wdt * 0.8)
			n.draw_circle(ac + Vector2(0, 90), 11.0, Color("#8fd8ff", glow))
		"liberty":
			var x0 := r.position.x + 40.0
			var gy := r.end.y
			var stone := Color("#b9b2a2")
			var green := Color("#62b39e")
			var dark := Color("#3f7f70")
			var polys: Array = [[Vector2(x0 - 40, gy), Vector2(x0 + 20, gy - 40), Vector2(x0 + 220, gy - 40), Vector2(x0 + 280, gy)]]
			_poly(n, polys[0], stone.darkened(0.15))
			_poly(n, [Vector2(x0 + 20, gy - 40), Vector2(x0 + 20, gy - 300), Vector2(x0 + 220, gy - 300), Vector2(x0 + 220, gy - 40)], stone)
			n.draw_rect(Rect2(x0 + 20, gy - 300, 200, 260), INK, false, 4.0)
			for row in range(1, 6):
				n.draw_line(Vector2(x0 + 20, gy - 40 - row * 43), Vector2(x0 + 220, gy - 40 - row * 43), Color(0, 0, 0, 0.16), 2.0)
			n.draw_rect(Rect2(x0, gy - 316, 240, 18), stone.lightened(0.1))
			n.draw_rect(Rect2(x0, gy - 316, 240, 18), INK, false, 3.0)
			var cx := x0 + 120.0
			var by := gy - 316.0
			# robe
			_poly(n, [Vector2(cx - 62, by), Vector2(cx - 40, by - 330), Vector2(cx + 40, by - 330), Vector2(cx + 62, by)], green)
			n.draw_polyline(PackedVector2Array([Vector2(cx - 62, by), Vector2(cx - 40, by - 330), Vector2(cx + 40, by - 330), Vector2(cx + 62, by)]), INK, 4.0, true)
			for fold in [-30.0, -8.0, 16.0, 36.0]:
				n.draw_line(Vector2(cx + fold, by - 8), Vector2(cx + fold * 0.6, by - 300), dark, 3.0)
			# torch arm raised
			n.draw_polyline(PackedVector2Array([Vector2(cx + 34, by - 300), Vector2(cx + 74, by - 420), Vector2(cx + 82, by - 640)]), INK, 26.0, true)
			n.draw_polyline(PackedVector2Array([Vector2(cx + 34, by - 300), Vector2(cx + 74, by - 420), Vector2(cx + 82, by - 640)]), green, 18.0, true)
			_box(n, Rect2(cx + 50, by - 666, 64, 12), Color("#d9a441"))
			_poly(n, [Vector2(cx + 60, by - 666), Vector2(cx + 82, by - 740), Vector2(cx + 104, by - 666)], Color("#ffb03a"))
			_poly(n, [Vector2(cx + 70, by - 666), Vector2(cx + 82, by - 712), Vector2(cx + 94, by - 666)], Color("#fff0a0"))
			n.draw_texture_rect(Art.puff(), Rect2(cx + 82 - 80, by - 700 - 80, 160, 160), false, Color("#ffcf5a", 0.3))
			# tablet on the left arm
			_box(n, Rect2(cx - 78, by - 250, 34, 70), Color("#8fc9b6"))
			# head and crown
			n.draw_circle(Vector2(cx, by - 358), 34.0, INK)
			n.draw_circle(Vector2(cx, by - 358), 30.0, green)
			for ray in range(7):
				var a := -PI + 0.25 + ray * (PI - 0.5) / 6.0
				var tip := Vector2(cx, by - 372) + Vector2(cos(a), sin(a)) * 70.0
				n.draw_line(Vector2(cx, by - 372) + Vector2(cos(a), sin(a)) * 28.0, tip, INK, 9.0)
				n.draw_line(Vector2(cx, by - 372) + Vector2(cos(a), sin(a)) * 28.0, tip, green.lightened(0.15), 5.0)
			n.draw_rect(Rect2(cx - 36, by - 384, 72, 12), Color("#7fcab4"))
			n.draw_rect(Rect2(cx - 36, by - 384, 72, 12), INK, false, 2.5)
			n.draw_circle(Vector2(cx - 10, by - 354), 3.0, INK)
			n.draw_circle(Vector2(cx + 10, by - 354), 3.0, INK)
		"balloon":
			var at: Vector2 = st.at
			var env := at + Vector2(0, -250)
			for rope in [-44.0, -14.0, 14.0, 44.0]:
				n.draw_line(at + Vector2(rope, -46), env + Vector2(rope * 2.2, 100), Color("#6b4a2e"), 3.0)
			n.draw_circle(env, 142.0, INK)
			var stripes: Array = [Color("#e0453a"), Color("#f4c542"), Color("#3a86d6"), Color("#f4f0e6")]
			n.draw_circle(env, 138.0, Color("#e0453a"))
			for k in range(4):
				var sx: float = -100.0 + k * 66.0
				var chord := sqrt(maxf(1.0, 138.0 * 138.0 - sx * sx))
				var col: Color = stripes[(k + 1) % 4]
				n.draw_colored_polygon(PackedVector2Array([env + Vector2(sx, -chord * 0.95), env + Vector2(sx + 50, -sqrt(maxf(1.0, 138.0 * 138.0 - (sx + 50) * (sx + 50))) * 0.95), env + Vector2(sx + 50, 90), env + Vector2(sx, 90)]), col)
			n.draw_circle(env + Vector2(-44, -50), 36.0, Color(1, 1, 1, 0.16))
			n.draw_arc(env, 138.0, 0.0, TAU, 40, INK, 4.0)
			for part: Rect2 in parts:
				_box(n, part, Color("#9a6b3c"))
			n.draw_rect(Rect2(at.x - 56, at.y - 46, 112, 46), Color("#7a5430", 0.6))
		"house":
			var walls: Array = [Color("#d6a468"), Color("#cfd7b0"), Color("#e2c3aa"), Color("#a9c4d4")]
			var roofs: Array = [Color("#a8483a"), Color("#4f6c90"), Color("#7a5a3a"), Color("#4d804a"), ]
			var wall: Color = walls[st.tone]
			var roof: Color = roofs[st.tone]
			var inside := Rect2(r.position.x, r.position.y + 16.0, r.size.x, r.size.y - 16.0)
			n.draw_rect(inside, wall.darkened(0.42))
			for i in range(1, int(inside.size.x / 34.0)):
				n.draw_line(Vector2(inside.position.x + i * 34.0, inside.position.y), Vector2(inside.position.x + i * 34.0, inside.end.y), Color(0, 0, 0, 0.12), 2.0)
			for wx in [0.28, 0.72]:
				var win := Rect2(inside.position.x + inside.size.x * wx - 22.0, inside.position.y + 34.0, 44.0, 42.0)
				n.draw_rect(win, Color("#bfe8ff"))
				n.draw_rect(win, INK, false, 3.0)
				n.draw_line(win.position + Vector2(22, 0), win.position + Vector2(22, 42), INK, 2.0)
				n.draw_line(win.position + Vector2(0, 21), win.position + Vector2(44, 21), INK, 2.0)
			for part: Rect2 in parts.slice(1):
				_box(n, part, wall)
			if parts.size() > 0:
				var rf: Rect2 = parts[0]
				var ridge := rf.position.y - 58.0
				var cx := rf.position.x + rf.size.x * 0.5
				n.draw_colored_polygon(PackedVector2Array([Vector2(rf.position.x - 4, rf.position.y + 2), Vector2(cx, ridge), Vector2(rf.end.x + 4, rf.position.y + 2)]), roof)
				n.draw_polyline(PackedVector2Array([Vector2(rf.position.x - 4, rf.position.y + 2), Vector2(cx, ridge), Vector2(rf.end.x + 4, rf.position.y + 2)]), INK, 3.5, true)
				for row in range(1, 4):
					var y := rf.position.y - row * 14.0
					var half := (cx - rf.position.x + 4) * (1.0 - (rf.position.y - y) / 60.0)
					n.draw_line(Vector2(cx - half, y), Vector2(cx + half, y), roof.darkened(0.25), 2.0)
				_box(n, rf, roof.darkened(0.12))
		"clock":
			var brick := Color("#b9744f")
			var inside := Rect2(r.position.x + 14.0, r.position.y + 170.0, r.size.x - 28.0, r.size.y - 170.0)
			n.draw_rect(inside, brick.darkened(0.5))
			for row in range(int(inside.size.y / 30.0)):
				n.draw_line(Vector2(inside.position.x, inside.position.y + row * 30.0), Vector2(inside.end.x, inside.position.y + row * 30.0), Color(0, 0, 0, 0.14), 2.0)
			for part: Rect2 in parts:
				if part.size.y > 100.0 and part.size.x < 30.0 and part.position.y < r.end.y - 300.0 and part.size.y < 200.0:
					n.draw_rect(part, Color("#c9d0d8")) # spire
					continue
				if part.size.y > 100.0:
					_box(n, part, brick)
				elif part.size.y < 24.0 and part.size.x > 100.0 and part.position.y < r.position.y + 260.0:
					_box(n, part, brick.darkened(0.1))
				else:
					_box(n, part, Color("#b8925e"))
			var top_y := r.position.y + 160.0
			var cx := r.position.x + r.size.x * 0.5
			n.draw_colored_polygon(PackedVector2Array([Vector2(r.position.x - 4, top_y + 4), Vector2(cx, top_y - 118), Vector2(r.end.x + 4, top_y + 4)]), Color("#3e8f7d"))
			n.draw_polyline(PackedVector2Array([Vector2(r.position.x - 4, top_y + 4), Vector2(cx, top_y - 118), Vector2(r.end.x + 4, top_y + 4)]), INK, 4.0, true)
			var face := Vector2(cx, r.position.y + 250.0)
			n.draw_circle(face, 56.0, INK)
			n.draw_circle(face, 51.0, Color("#fff8e4"))
			for h in range(12):
				var a := h * TAU / 12.0
				n.draw_line(face + Vector2.from_angle(a) * 41.0, face + Vector2.from_angle(a) * 48.0, INK, 3.0)
			n.draw_line(face, face + Vector2.from_angle(-1.9) * 30.0, INK, 5.0)
			n.draw_line(face, face + Vector2.from_angle(-0.3) * 42.0, INK, 3.5)
			n.draw_circle(face, 5.0, Color("#d6332b"))
			for wy in range(3):
				n.draw_rect(Rect2(cx - 9.0, r.position.y + 360.0 + wy * 150.0, 18.0, 52.0), Color("#ffe6a0"))
				n.draw_rect(Rect2(cx - 9.0, r.position.y + 360.0 + wy * 150.0, 18.0, 52.0), INK, false, 3.0)
		"factory":
			var steel := Color("#8d99a6")
			var inside := Rect2(r.position.x + 10.0, r.end.y - 330.0, r.size.x - 20.0, 330.0)
			n.draw_rect(inside, Color("#3a4350"))
			for i in range(1, int(inside.size.x / 60.0)):
				n.draw_line(Vector2(inside.position.x + i * 60.0, inside.position.y), Vector2(inside.position.x + i * 60.0, inside.end.y), Color(0, 0, 0, 0.18), 2.0)
			for wx in range(6):
				n.draw_rect(Rect2(inside.position.x + 60.0 + wx * 140.0, inside.position.y + 26.0, 80.0, 34.0), Color("#ffe3a0", 0.55))
			for part: Rect2 in parts:
				if part.size.x < 100.0 and part.size.y > 250.0 and part.position.y < r.position.y + 460.0: # smoke stacks
					_box(n, part, Color("#9c5a45"))
					for band in range(int(part.size.y / 70.0)):
						n.draw_rect(Rect2(part.position.x, part.position.y + 30.0 + band * 70.0, part.size.x, 12.0), Color("#f0e8dc"))
				elif part.size.y <= 16.0:
					_box(n, part, Color("#f2c230"))
					for k in range(int(part.size.x / 26.0)):
						n.draw_rect(Rect2(part.position.x + k * 26.0, part.position.y, 13.0, part.size.y), Color("#26272c"))
				elif part.size.x <= 130.0 and part.size.y <= 130.0:
					_box(n, part, Color("#b0803f"))
					n.draw_line(part.position, part.end, INK, 3.0)
					n.draw_line(Vector2(part.end.x, part.position.y), Vector2(part.position.x, part.end.y), INK, 3.0)
				else:
					_box(n, part, steel)
			for t in range(3):
				n.draw_circle(Vector2(r.position.x + 185.0 + t * 20.0, r.position.y - 10.0 - t * 40.0), 30.0 + t * 12.0, Color(0.5, 0.5, 0.52, 0.4 - t * 0.1))
		"tower":
			var concrete := Color("#8798ae")
			var inside := Rect2(r.position.x + 20.0, r.position.y + 230.0, r.size.x - 40.0, r.size.y - 230.0)
			n.draw_rect(inside, Color("#243246"))
			for row in range(int(inside.size.y / 64.0)):
				for col in range(3):
					if (row * 3 + col) % 5 != 0:
						n.draw_rect(Rect2(inside.position.x + 24.0 + col * 70.0, inside.position.y + 22.0 + row * 64.0, 44.0, 30.0), Color("#ffe6a0", 0.5 if (row + col) % 2 == 0 else 0.22))
			for part: Rect2 in parts:
				if part.size.x < 12.0 and part.size.y > 150.0:
					n.draw_rect(part, Color("#9aa3ad"))
					n.draw_circle(Vector2(part.position.x + 4.0, part.position.y), 6.0, Color("#ff3d3d"))
				else:
					_box(n, part, concrete if part.size.y > 40.0 else Color("#aab6c6"))
			var helipad := Vector2(r.position.x + r.size.x * 0.5, r.position.y + 232.0 - 10.0)
			n.draw_line(helipad + Vector2(-70, 0), helipad + Vector2(70, 0), Color("#f2c230"), 4.0)
		"mast":
			for part: Rect2 in parts:
				if part.size.x < 14.0 and part.size.y > 200.0:
					n.draw_rect(part, INK)
					n.draw_rect(Rect2(part.position.x + 2.0, part.position.y, part.size.x - 4.0, part.size.y), Color("#cfd6dd"))
					for k in range(1, 6):
						n.draw_line(Vector2(part.position.x - 18.0, part.position.y + k * 50.0), Vector2(part.end.x + 18.0, part.position.y + k * 50.0 - 24.0), INK, 2.5)
					n.draw_circle(part.position + Vector2(5, 0), 7.0, Color("#ff3d3d"))
				else:
					_box(n, part, Color("#9a7a52"))
		"bunker":
			n.draw_rect(Rect2(r.position.x + 8.0, r.position.y + 20.0, r.size.x - 16.0, r.size.y - 20.0), Color("#2f353d"))
			for part: Rect2 in parts:
				_box(n, part, Color("#8a8f94"))
			n.draw_rect(Rect2(r.position.x + 90.0, r.position.y + 50.0, 90.0, 22.0), Color("#ffe6a0", 0.4))


# ---------------------------------------------------------------- space station

## Non-solid scenery of the space station: [kind, position, size].
func _space_decor() -> Array:
	var cx := world.x * 0.5
	return [
		["ring", Vector2(cx, 880.0), 640.0],
		["holo", Vector2(cx, 2000.0), 300.0],
		["beam", Vector2(cx, 760.0), 2640.0],
		["spire", Vector2(cx, 435.0), 1.0],
		["base", Vector2(8.0, 1875.0), 1.0],
		["base", Vector2(world.x - 8.0, 1875.0), -1.0],
		["portal", Vector2(cx, 3390.0), 1.0],
	]

func _draw_space_decor(n: Node2D, d: Array) -> void:
	var kind: String = d[0]
	var at: Vector2 = d[1]
	var size: float = d[2]
	match kind:
		"ring": # two great stone crescents hugging the centre
			for side in [-1.0, 1.0]:
				var a0 := (PI * 0.62) if side < 0.0 else (-PI * 0.38)
				var pts := PackedVector2Array()
				var inner := PackedVector2Array()
				for k in range(0, 25):
					var a: float = a0 + k * (PI * 0.76 / 24.0)
					var pulse := sin(float(k) / 24.0 * PI)
					pts.append(at + Vector2(cos(a), sin(a)) * (size + 46.0 * pulse))
					inner.append(at + Vector2(cos(a), sin(a)) * (size - 46.0 * pulse))
				inner.reverse()
				pts.append_array(inner)
				n.draw_colored_polygon(pts, Color("#8b95ad"))
				var closed := pts.duplicate()
				closed.append(pts[0])
				n.draw_polyline(closed, INK, 4.0, true)
				var glow := PackedVector2Array()
				for k in range(3, 22):
					var a: float = a0 + k * (PI * 0.76 / 24.0)
					glow.append(at + Vector2(cos(a), sin(a)) * size)
				n.draw_polyline(glow, Color("#46d4ff"), 9.0, true)
				n.draw_polyline(glow, Color("#d8f7ff"), 3.0, true)
		"holo": # a dashed ring of light
			for k in range(14):
				var a := k * TAU / 14.0
				n.draw_arc(at, size, a, a + TAU / 14.0 * 0.6, 8, Color(0.4, 0.85, 1.0, 0.75), 5.0, true)
			n.draw_arc(at, size * 0.7, 0.0, TAU, 40, Color(0.4, 0.85, 1.0, 0.25), 3.0, true)
		"beam":
			n.draw_rect(Rect2(at.x - 3.0, at.y, 6.0, size), Color(0.5, 0.9, 1.0, 0.35))
			n.draw_rect(Rect2(at.x - 1.0, at.y, 2.0, size), Color(0.9, 1.0, 1.0, 0.8))
		"spire": # the tower on the highest island
			var base := at
			var tiers := [[150.0, 70.0, 50.0], [110.0, 50.0, 80.0], [70.0, 30.0, 90.0]]
			var y := base.y
			for t in tiers:
				var w1: float = t[0]
				var w2: float = t[1]
				var h: float = t[2]
				var shape := PackedVector2Array([Vector2(base.x - w1 * 0.5, y), Vector2(base.x + w1 * 0.5, y), Vector2(base.x + w2 * 0.5, y - h), Vector2(base.x - w2 * 0.5, y - h)])
				n.draw_colored_polygon(shape, Color("#7f89a3"))
				var edge := shape.duplicate()
				edge.append(shape[0])
				n.draw_polyline(edge, INK, 4.0, true)
				n.draw_line(Vector2(base.x, y - 6.0), Vector2(base.x, y - h + 6.0), Color("#46d4ff"), 5.0)
				y -= h
			n.draw_line(Vector2(base.x, y), Vector2(base.x, y - 120.0), INK, 8.0)
			n.draw_line(Vector2(base.x, y), Vector2(base.x, y - 118.0), Color("#c9d3e6"), 4.0)
			n.draw_circle(Vector2(base.x, y - 124.0), 8.0, Color("#ff5f4d"))
			for k in range(3):
				n.draw_arc(Vector2(base.x, y + 30.0 + k * 22.0), 110.0 - k * 14.0, PI, TAU, 24, Color(0.5, 0.9, 1.0, 0.7), 4.0, true)
		"base": # a team outpost: flag, dish and a glowing door; size is the facing (+1 blue, -1 red)
			var face := size
			var team := Color("#3a7bff") if face > 0.0 else Color("#ff3b3b")
			var x := at.x
			var floor_y := at.y
			var door := Rect2(x + face * 150.0 - 40.0, floor_y - 120.0, 80.0, 120.0) if face > 0.0 else Rect2(x + face * 150.0 - 40.0, floor_y - 120.0, 80.0, 120.0)
			n.draw_rect(Rect2(door.position - Vector2(26, 34), door.size + Vector2(52, 34)), Color("#8b95ad"))
			n.draw_rect(Rect2(door.position - Vector2(26, 34), door.size + Vector2(52, 34)), INK, false, 4.0)
			n.draw_rect(door, Color(team, 0.35))
			n.draw_rect(door, team.lightened(0.4), false, 5.0)
			n.draw_texture_rect(Art.puff(), Rect2(door.position - Vector2(60, 30), door.size + Vector2(120, 100)), false, Color(team, 0.45))
			var pole := Vector2(x + face * 60.0, floor_y)
			n.draw_line(pole, pole + Vector2(0, -330.0), INK, 9.0)
			n.draw_line(pole, pole + Vector2(0, -330.0), Color("#dfe6f2"), 5.0)
			n.draw_circle(pole + Vector2(0, -336.0), 9.0, Color("#ff5f4d"))
			var flag := PackedVector2Array([pole + Vector2(0, -318.0), pole + Vector2(face * 110.0, -306.0), pole + Vector2(face * 100.0, -262.0), pole + Vector2(0, -250.0)])
			n.draw_colored_polygon(flag, team)
			n.draw_polyline(PackedVector2Array([flag[0], flag[1], flag[2], flag[3], flag[0]]), INK, 4.0, true)
			n.draw_circle(pole + Vector2(face * 50.0, -284.0), 14.0, Color("#f4f6fa"))
			var dish := Vector2(x + face * 270.0, floor_y - 40.0)
			n.draw_line(dish, dish + Vector2(0, -60.0), INK, 8.0)
			n.draw_arc(dish + Vector2(0, -70.0), 44.0, PI * 0.15, PI * 0.85, 12, INK, 10.0, true)
			n.draw_arc(dish + Vector2(0, -70.0), 44.0, PI * 0.15, PI * 0.85, 12, Color("#e3e9f3"), 5.0, true)
		"portal": # the glowing pad in the middle of the great island
			n.draw_texture_rect(Art.puff(), Rect2(at - Vector2(190, 130), Vector2(380, 160)), false, Color(0.3, 0.8, 1.0, 0.55))
			n.draw_colored_polygon(PackedVector2Array([at + Vector2(-110, 0), at + Vector2(110, 0), at + Vector2(86, 16), at + Vector2(-86, 16)]), Color("#cfd8e6"))
			n.draw_polyline(PackedVector2Array([at + Vector2(-110, 0), at + Vector2(110, 0), at + Vector2(86, 16), at + Vector2(-86, 16), at + Vector2(-110, 0)]), INK, 4.0, true)
			n.draw_colored_polygon(PackedVector2Array([at + Vector2(-80, -2), at + Vector2(80, -2), at + Vector2(60, -22), at + Vector2(-60, -22)]), Color(0.45, 0.9, 1.0, 0.9))
			n.draw_rect(Rect2(at.x - 5.0, at.y - 260.0, 10.0, 240.0), Color(0.6, 0.95, 1.0, 0.35))
			n.draw_rect(Rect2(at.x - 2.0, at.y - 260.0, 4.0, 240.0), Color(1, 1, 1, 0.85))

## One floating platform: a hull with a chamfered deck, glowing strips, moss and vines.
func _draw_space_plate(n: Node2D, r: Rect2, k: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 300 + k * 17
	var w := r.size.x
	var t := r.size.y
	var x := r.position.x
	var y := r.position.y
	var depth := clampf(w * 0.32, 46.0, 230.0)
	var warm := rng.randf() < 0.55
	var strip := Color("#ff9d2e") if warm else Color("#3fd0ff")
	var hull := PackedVector2Array([Vector2(x + w * 0.06, y + t), Vector2(x + w * 0.94, y + t), Vector2(x + w * 0.62, y + t + depth * 0.7), Vector2(x + w * 0.5, y + t + depth), Vector2(x + w * 0.38, y + t + depth * 0.7)])
	n.draw_colored_polygon(hull, Color("#5d6682"))
	n.draw_polyline(PackedVector2Array([hull[0], hull[4], hull[3], hull[2], hull[1]]), INK, 4.0, true)
	for m in range(1, 4):
		var f := m / 4.0
		n.draw_line(Vector2(x + w * (0.06 + 0.88 * f), y + t + 2.0), Vector2(x + w * (0.4 + 0.2 * f), y + t + depth * 0.82), Color(0, 0, 0, 0.28), 3.0)
	# thruster glow under the hull
	n.draw_texture_rect(Art.puff(), Rect2(Vector2(x + w * 0.5 - 28.0, y + t + depth - 14.0), Vector2(56, 56)), false, Color(strip, 0.9))
	# chamfered deck
	var deck := PackedVector2Array([Vector2(x + 10.0, y), Vector2(x + w - 10.0, y), Vector2(x + w, y + t * 0.45), Vector2(x + w - 8.0, y + t), Vector2(x + 8.0, y + t), Vector2(x, y + t * 0.45)])
	n.draw_colored_polygon(deck, Color("#9aa4bd"))
	n.draw_rect(Rect2(x + 12.0, y, w - 24.0, 6.0), Color("#c7cfe2"))
	var closed := deck.duplicate()
	closed.append(deck[0])
	n.draw_polyline(closed, INK, 4.0, true)
	# glowing strip along the front
	var sx := x + w * 0.18
	var sw := w * 0.64
	n.draw_rect(Rect2(sx, y + t * 0.5 - 3.0, sw, 7.0), strip)
	n.draw_rect(Rect2(sx, y + t * 0.5 - 1.0, sw, 2.0), strip.lightened(0.6))
	if w > 300.0:
		for m in range(1, int(w / 150.0)):
			n.draw_line(Vector2(x + m * 150.0, y + 8.0), Vector2(x + m * 150.0, y + t - 3.0), Color(0, 0, 0, 0.3), 3.0)
	# moss on top and vines below
	var mx := x + 6.0
	while mx < x + w - 10.0:
		var seg := rng.randf_range(22.0, 54.0)
		n.draw_colored_polygon(PackedVector2Array([Vector2(mx, y + 3.0), Vector2(mx + seg, y + 3.0), Vector2(mx + seg * 0.8, y - 7.0), Vector2(mx + seg * 0.2, y - 9.0)]), Color("#7fd23c") if rng.randf() < 0.7 else Color("#5fb52c"))
		mx += seg + rng.randf_range(0.0, 14.0)
	for m in range(int(w / 90.0) + 1):
		var vx := x + rng.randf_range(14.0, maxf(15.0, w - 14.0))
		var len := rng.randf_range(28.0, 80.0)
		n.draw_polyline(PackedVector2Array([Vector2(vx, y + t - 4.0), Vector2(vx + rng.randf_range(-6.0, 6.0), y + t + len * 0.5), Vector2(vx + rng.randf_range(-8.0, 8.0), y + t + len)]), Color("#a6e22e"), 4.0, true)
	# props: crystals and rocks
	if w > 240.0:
		var cx2 := x + w * rng.randf_range(0.15, 0.3)
		var col := Color("#46d4ff") if rng.randf() < 0.5 else Color("#ff4fa3")
		for c2 in range(3):
			var hh := rng.randf_range(22.0, 46.0)
			var bx := cx2 + c2 * 11.0
			var crystal := PackedVector2Array([Vector2(bx - 7, y - 4), Vector2(bx, y - 4 - hh), Vector2(bx + 7, y - 4)])
			n.draw_colored_polygon(crystal, col)
			n.draw_polyline(PackedVector2Array([crystal[0], crystal[1], crystal[2], crystal[0]]), INK, 3.0, true)
		var rx := x + w * rng.randf_range(0.6, 0.8)
		n.draw_colored_polygon(PackedVector2Array([Vector2(rx - 22, y - 2), Vector2(rx - 12, y - 24), Vector2(rx + 10, y - 28), Vector2(rx + 24, y - 2)]), Color("#8a93a8"))
		n.draw_polyline(PackedVector2Array([Vector2(rx - 22, y - 2), Vector2(rx - 12, y - 24), Vector2(rx + 10, y - 28), Vector2(rx + 24, y - 2)]), INK, 3.0, true)

func _draw_space_layer(n: Node2D, i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + i
	var d: float = DEPTHS[i]
	var mid := Vector2(world.x * d * 0.5, world.y * d * 0.5)
	if i == 0:
		var planet := mid + Vector2(0, -10)
		var radius := 560.0
		for g in range(6):
			n.draw_circle(planet, radius + 70.0 - g * 12.0, Color(0.3, 0.6, 1.0, 0.05 + g * 0.02))
		n.draw_circle(planet, radius, Color("#1b4f9e"))
		for b in range(60):
			var a := rng.randf() * TAU
			var rr := sqrt(rng.randf()) * radius * 0.82
			n.draw_circle(planet + Vector2(cos(a), sin(a)) * rr, rng.randf_range(14.0, 42.0), Color("#1f6b57", rng.randf_range(0.35, 0.55)))
		for b in range(16):
			var a := rng.randf() * TAU
			var rr := sqrt(rng.randf()) * radius * 0.85
			n.draw_circle(planet + Vector2(cos(a), sin(a)) * rr, rng.randf_range(10.0, 30.0), Color(1, 1, 1, rng.randf_range(0.1, 0.2)))
		for b in range(90):
			var a := rng.randf_range(PI * 0.55, PI * 1.45)
			var rr := sqrt(rng.randf()) * radius * 0.8
			n.draw_circle(planet + Vector2(cos(a), sin(a)) * rr, rng.randf_range(1.5, 3.0), Color("#ffc65a", 0.9))
		n.draw_arc(planet, radius, 0.0, TAU, 80, Color(0.5, 0.8, 1.0, 0.9), 8.0, true)
		n.draw_arc(planet, radius + 8.0, PI * 1.05, PI * 1.95, 60, Color(0.7, 0.9, 1.0, 0.5), 6.0, true)
		# moon
		var moon := planet + Vector2(-760.0, -170.0)
		n.draw_circle(moon, 64.0, Color("#aab2c2"))
		for c2 in range(7):
			n.draw_circle(moon + Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40)), rng.randf_range(6.0, 14.0), Color("#7e879a"))
		n.draw_arc(moon, 64.0, 0.0, TAU, 32, INK, 4.0, true)
		# galaxy
		var gal := planet + Vector2(780.0, -250.0)
		for s2 in range(160):
			var a := s2 * 0.31
			var rr := 8.0 + s2 * 0.75
			n.draw_circle(gal + Vector2(cos(a), sin(a) * 0.45) * rr, 2.0 + rng.randf() * 2.0, Color(0.75, 0.5, 1.0, 0.55 - s2 * 0.0025))
		n.draw_texture_rect(Art.puff(), Rect2(gal - Vector2(90, 60), Vector2(180, 120)), false, Color(0.8, 0.6, 1.0, 0.6))
		return
	# mid and near layers: asteroids and satellites drifting around the arena
	var count := 12 if i == 1 else 20
	for k in range(count):
		var at := Vector2(rng.randf_range(-300.0, world.x * d + 300.0), rng.randf_range(-250.0, world.y * d + 250.0))
		if rng.randf() < 0.25 and i == 1:
			_space_satellite(n, at, rng)
		else:
			_space_rock(n, at, rng.randf_range(22.0, 54.0) * (1.0 + i * 0.35), rng)

func _space_rock(n: Node2D, at: Vector2, size: float, rng: RandomNumberGenerator) -> void:
	var pts := PackedVector2Array()
	var sides := 7
	for k in range(sides):
		var a := k * TAU / sides
		pts.append(at + Vector2(cos(a) * size * rng.randf_range(0.75, 1.15), sin(a) * size * rng.randf_range(0.6, 0.95)))
	n.draw_colored_polygon(pts, Color("#6b6a86"))
	n.draw_colored_polygon(PackedVector2Array([pts[0], pts[1], pts[2], at]), Color("#8a89a6"))
	var closed := pts.duplicate()
	closed.append(pts[0])
	n.draw_polyline(closed, INK, 3.0, true)

func _space_satellite(n: Node2D, at: Vector2, rng: RandomNumberGenerator) -> void:
	var tilt := rng.randf_range(-0.5, 0.5)
	var u := Vector2.from_angle(tilt)
	var v := u.orthogonal()
	for side in [-1.0, 1.0]:
		var c: Vector2 = at + u * side * 48.0
		n.draw_colored_polygon(PackedVector2Array([c - u * 26.0 - v * 12.0, c + u * 26.0 - v * 12.0, c + u * 26.0 + v * 12.0, c - u * 26.0 + v * 12.0]), Color("#e08a3c"))
		n.draw_polyline(PackedVector2Array([c - u * 26.0 - v * 12.0, c + u * 26.0 - v * 12.0, c + u * 26.0 + v * 12.0, c - u * 26.0 + v * 12.0, c - u * 26.0 - v * 12.0]), INK, 3.0, true)
	n.draw_circle(at, 17.0, Color("#aeb8cc"))
	n.draw_arc(at, 17.0, 0.0, TAU, 20, INK, 3.0, true)
	n.draw_line(at, at + v * -30.0, INK, 3.0)


# ---------------------------------------------------------------- emerald falls

## Buildings, water and a cave drawn on top of the terrain.
## Each entry: type, position (x = centre, y = the surface it stands on) and size.
func _vale_decor() -> Array:
	return [
		{"t": "pool", "x": 300.0, "w": 400.0, "y": 1470.0, "d": 30.0},
		{"t": "pool", "x": 1000.0, "w": 280.0, "y": 1470.0, "d": 30.0},
		{"t": "pool", "x": 2420.0, "w": 220.0, "y": 1470.0, "d": 30.0},
		{"t": "fall", "x": 300.0, "w": 76.0, "y0": 806.0, "y1": 1500.0},
		{"t": "fall", "x": 2600.0, "w": 76.0, "y0": 846.0, "y1": 1500.0},
		{"t": "arch", "x": 1080.0, "w": 220.0, "y": 1048.0},
		{"t": "cave", "x": 3700.0, "w": 300.0, "y0": 1120.0, "y1": 1450.0},
		{"t": "house", "x": 140.0, "y": 800.0, "s": 1.0, "v": 0},
		{"t": "house", "x": 880.0, "y": 1020.0, "s": 1.0, "v": 1},
		{"t": "house", "x": 640.0, "y": 1230.0, "s": 0.85, "v": 2},
		{"t": "tower", "x": 1560.0, "y": 860.0},
		{"t": "house", "x": 1760.0, "y": 860.0, "s": 1.05, "v": 1},
		{"t": "house", "x": 2090.0, "y": 1000.0, "s": 0.8, "v": 2},
		{"t": "mill", "x": 3010.0, "y": 840.0},
		{"t": "house", "x": 3230.0, "y": 840.0, "s": 0.85, "v": 0},
		{"t": "house", "x": 3420.0, "y": 1250.0, "s": 0.8, "v": 1},
		{"t": "house", "x": 3580.0, "y": 980.0, "s": 0.8, "v": 2},
		{"t": "watch", "x": 3860.0, "y": 760.0},
		{"t": "crates", "x": 3890.0, "y": 1290.0},
	]

func _build_vale() -> void:
	var holder := Node2D.new()
	add_child(holder)
	for d: Dictionary in _vale_decor():
		var piece := Node2D.new()
		if d.t == "mill":
			piece.draw.connect(_draw_vale.bind(piece, d))
			holder.add_child(piece)
			var sails := Node2D.new()
			sails.position = Vector2(d.x, d.y - 168.0)
			sails.draw.connect(_draw_sails.bind(sails))
			holder.add_child(sails)
			_blades.append(sails)
			continue
		piece.draw.connect(_draw_vale.bind(piece, d))
		holder.add_child(piece)

func _draw_vale(n: Node2D, d: Dictionary) -> void:
	var x: float = d.x
	var y: float = d.get("y", 0.0)
	match d.t:
		"house":
			var sc: float = d.s
			var w := 132.0 * sc
			var h := 66.0 * sc
			var wall: Color = [Color("#efe8d6"), Color("#e6dcc4"), Color("#dfe6ea")][d.v]
			var roof: Color = [Color("#b8453a"), Color("#a03d33"), Color("#c25b3a")][d.v]
			n.draw_rect(Rect2(x - w * 0.5 - 3, y - h - 3, w + 6, h + 3), INK)
			n.draw_rect(Rect2(x - w * 0.5, y - h, w, h), wall)
			n.draw_rect(Rect2(x - w * 0.5, y - 10 * sc, w, 10 * sc), wall.darkened(0.15))
			var tri := [Vector2(x - w * 0.5 - 14 * sc, y - h), Vector2(x, y - h - 56 * sc), Vector2(x + w * 0.5 + 14 * sc, y - h)]
			_poly(n, [tri[0] + Vector2(-3, 3), tri[1] + Vector2(0, -4), tri[2] + Vector2(3, 3)], INK)
			_poly(n, tri, roof)
			n.draw_line(tri[0], tri[1], roof.lightened(0.3), 3.0 * sc)
			for k in range(1, 4):
				n.draw_line(tri[0].lerp(tri[2], k * 0.25) + Vector2(0, -2), Vector2(x, y - h - 56 * sc).lerp(tri[0].lerp(tri[2], k * 0.25), 0.25), roof.darkened(0.25), 2.0)
			n.draw_rect(Rect2(x + w * 0.22, y - h - 48 * sc, 14 * sc, 30 * sc), Color("#8d8a86")) # chimney
			n.draw_rect(Rect2(x + w * 0.22 - 2, y - h - 51 * sc, 18 * sc, 6 * sc), INK)
			n.draw_rect(Rect2(x - 12 * sc, y - 36 * sc, 24 * sc, 36 * sc), INK) # door
			n.draw_rect(Rect2(x - 9 * sc, y - 33 * sc, 18 * sc, 33 * sc), Color("#7a4d2c"))
			n.draw_circle(Vector2(x + 5 * sc, y - 16 * sc), 1.8 * sc, Color("#f2cc2e"))
			for side in [-1.0, 1.0]:
				var win := Rect2(x + side * 38 * sc - 11 * sc, y - 52 * sc, 22 * sc, 22 * sc)
				n.draw_rect(win.grow(2.5), INK)
				n.draw_rect(win, Color("#9bd3f0"))
				n.draw_line(win.position + Vector2(win.size.x * 0.5, 0), win.position + Vector2(win.size.x * 0.5, win.size.y), INK, 2.0)
				n.draw_line(win.position + Vector2(0, win.size.y * 0.5), win.position + Vector2(win.size.x, win.size.y * 0.5), INK, 2.0)
				n.draw_rect(Rect2(win.position + Vector2(-3, win.size.y), Vector2(win.size.x + 6, 5 * sc)), Color("#7a4d2c"))
		"tower":
			var w := 92.0
			var h := 300.0
			var stone := Color("#8a8f9a")
			n.draw_rect(Rect2(x - w * 0.5 - 3, y - h - 3, w + 6, h + 3), INK)
			n.draw_rect(Rect2(x - w * 0.5, y - h, w, h), stone)
			n.draw_rect(Rect2(x - w * 0.5, y - h, w * 0.3, h), stone.lightened(0.12))
			n.draw_rect(Rect2(x + w * 0.2, y - h, w * 0.3, h), stone.darkened(0.15))
			var row := 0
			var by := y - h + 14.0
			while by < y - 4:
				n.draw_line(Vector2(x - w * 0.5, by), Vector2(x + w * 0.5, by), stone.darkened(0.3), 2.0)
				var bx := x - w * 0.5 + (14.0 if row % 2 == 0 else 0.0)
				while bx < x + w * 0.5:
					n.draw_line(Vector2(bx, by), Vector2(bx, by + 18), stone.darkened(0.3), 2.0)
					bx += 28.0
				by += 18.0
				row += 1
			var top := y - h
			n.draw_rect(Rect2(x - w * 0.5 - 10, top - 14, w + 20, 18), INK)
			n.draw_rect(Rect2(x - w * 0.5 - 7, top - 11, w + 14, 14), stone.lightened(0.08))
			for k in range(5):
				var mx := x - w * 0.5 - 7 + k * 21.0
				n.draw_rect(Rect2(mx - 1, top - 34, 14, 22), INK)
				n.draw_rect(Rect2(mx + 1, top - 32, 10, 20), stone.lightened(0.08))
			for wy in [top + 60.0, top + 130.0]:
				n.draw_rect(Rect2(x - 5, wy, 10, 26), INK)
				n.draw_rect(Rect2(x - 3, wy + 2, 6, 22), Color("#1d2430"))
			n.draw_rect(Rect2(x - 15, y - 44, 30, 44), INK)
			n.draw_rect(Rect2(x - 12, y - 41, 24, 41), Color("#6e4527"))
			n.draw_arc(Vector2(x, y - 41), 12.0, PI, TAU, 10, INK, 3.0)
			n.draw_line(Vector2(x, top - 34), Vector2(x, top - 96), INK, 5.0) # flag
			n.draw_line(Vector2(x, top - 34), Vector2(x, top - 96), Color("#c9c2b4"), 2.5)
			_poly(n, [Vector2(x, top - 96), Vector2(x + 44, top - 87), Vector2(x + 6, top - 74)], INK)
			_poly(n, [Vector2(x + 2, top - 93), Vector2(x + 38, top - 86), Vector2(x + 5, top - 77)], Color("#d93a34"))
		"mill":
			var bottom := 70.0
			var topw := 44.0
			var h := 168.0
			var body := [Vector2(x - bottom * 0.5, y), Vector2(x - topw * 0.5, y - h), Vector2(x + topw * 0.5, y - h), Vector2(x + bottom * 0.5, y)]
			_poly(n, [body[0] + Vector2(-3, 2), body[1] + Vector2(-3, -2), body[2] + Vector2(3, -2), body[3] + Vector2(3, 2)], INK)
			_poly(n, body, Color("#e8e2d2"))
			_poly(n, [body[0], body[1], Vector2(x - 6, y - h), Vector2(x - 12, y)], Color("#f6f1e4"))
			_poly(n, [Vector2(x + 14, y), Vector2(x + 14, y - h), body[2], body[3]], Color("#c9c1ae"))
			var cap := [Vector2(x - 34, y - h), Vector2(x, y - h - 48), Vector2(x + 34, y - h)]
			_poly(n, [cap[0] + Vector2(-3, 3), cap[1] + Vector2(0, -4), cap[2] + Vector2(3, 3)], INK)
			_poly(n, cap, Color("#9a5a32"))
			_poly(n, [cap[0], cap[1], Vector2(x - 6, y - h - 20), Vector2(x - 6, y - h)], Color("#b87442"))
			n.draw_rect(Rect2(x - 11, y - 40, 22, 40), INK)
			n.draw_rect(Rect2(x - 8, y - 37, 16, 37), Color("#6e4527"))
			n.draw_rect(Rect2(x - 8, y - 112, 16, 18), INK)
			n.draw_rect(Rect2(x - 5, y - 109, 10, 12), Color("#9bd3f0"))
		"watch":
			var legs := 190.0
			for side in [-1.0, 1.0]:
				n.draw_line(Vector2(x + side * 42, y), Vector2(x + side * 28, y - legs), INK, 9.0)
				n.draw_line(Vector2(x + side * 42, y), Vector2(x + side * 28, y - legs), Color("#8a5a32"), 5.0)
			for brace in [0.3, 0.65]:
				var by: float = y - legs * brace
				var half: float = 42.0 - 14.0 * brace
				n.draw_line(Vector2(x - half, by), Vector2(x + half, by + 40), INK, 6.0)
				n.draw_line(Vector2(x + half, by), Vector2(x - half, by + 40), INK, 6.0)
				n.draw_line(Vector2(x - half, by), Vector2(x + half, by + 40), Color("#a06a3c"), 3.0)
				n.draw_line(Vector2(x + half, by), Vector2(x - half, by + 40), Color("#a06a3c"), 3.0)
			var deck := y - legs
			n.draw_rect(Rect2(x - 52, deck - 6, 104, 14), INK)
			n.draw_rect(Rect2(x - 49, deck - 3, 98, 9), Color("#b07a46"))
			n.draw_rect(Rect2(x - 40, deck - 52, 80, 46), INK)
			n.draw_rect(Rect2(x - 37, deck - 49, 74, 43), Color("#c9954f"))
			n.draw_rect(Rect2(x - 12, deck - 40, 24, 18), Color("#1d2430"))
			_poly(n, [Vector2(x - 54, deck - 50), Vector2(x, deck - 84), Vector2(x + 54, deck - 50)], INK)
			_poly(n, [Vector2(x - 50, deck - 52), Vector2(x, deck - 80), Vector2(x + 50, deck - 52)], Color("#8a3b2e"))
			n.draw_line(Vector2(x, deck - 82), Vector2(x, deck - 128), INK, 4.0)
			_poly(n, [Vector2(x, deck - 128), Vector2(x + 34, deck - 120), Vector2(x + 4, deck - 108)], Color("#d93a34"))
		"fall":
			var w: float = d.w
			var y0: float = d.y0
			var y1: float = d.y1
			var edge := Rect2(x - w * 0.5, y0, w, y1 - y0)
			n.draw_rect(edge.grow(3), Color("#2c6c9a"))
			n.draw_rect(edge, Color("#58b8ea"))
			n.draw_rect(Rect2(edge.position, Vector2(w * 0.35, edge.size.y)), Color("#8bd6f6"))
			var rng := RandomNumberGenerator.new()
			rng.seed = int(x)
			for k in range(14):
				var sx := x - w * 0.5 + rng.randf_range(6, w - 6)
				var sy := rng.randf_range(y0 + 10, y1 - 90)
				n.draw_line(Vector2(sx, sy), Vector2(sx, sy + rng.randf_range(30, 80)), Color(1, 1, 1, 0.75), 3.0)
			n.draw_texture_rect(Art.puff(), Rect2(x - 90, y1 - 70, 180, 90), false, Color(1, 1, 1, 0.8))
			n.draw_texture_rect(Art.puff(), Rect2(x - 60, y0 - 16, 120, 40), false, Color(1, 1, 1, 0.6))
		"pool":
			var w: float = d.w
			var top: float = d.y
			var depth: float = d.d
			n.draw_rect(Rect2(x, top, w, depth), Color("#3a9fdc", 0.62))
			n.draw_rect(Rect2(x, top, w, 8), Color("#aee6ff", 0.8))
			var k := x + 14.0
			while k < x + w - 20:
				n.draw_line(Vector2(k, top + 3), Vector2(k + 26, top + 3), Color(1, 1, 1, 0.8), 2.5)
				n.draw_line(Vector2(k + 12, top + 17), Vector2(k + 40, top + 17), Color(1, 1, 1, 0.35), 2.0)
				k += 70.0
		"arch":
			var w: float = d.w
			var stone := Color("#8f949c")
			n.draw_rect(Rect2(x - 2, y - 28, w + 4, 38), INK)
			n.draw_rect(Rect2(x, y - 26, w, 34), stone)
			for k in range(1, 9):
				n.draw_line(Vector2(x + k * w / 9.0, y - 26), Vector2(x + k * w / 9.0, y + 8), stone.darkened(0.3), 2.0)
			var cx := x + w * 0.5
			n.draw_arc(Vector2(cx, y + 78), 64.0, PI, TAU, 24, INK, 28.0, true)
			n.draw_arc(Vector2(cx, y + 78), 64.0, PI, TAU, 24, stone, 21.0, true)
			for sx in [x, x + w - 34]:
				n.draw_rect(Rect2(sx - 2, y + 8, 38, 104), INK)
				n.draw_rect(Rect2(sx, y + 8, 34, 102), stone.darkened(0.05))
			for k in range(7): # railing posts
				n.draw_rect(Rect2(x + 4 + k * 34.0, y - 46, 6, 20), Color("#6e4527"))
			n.draw_line(Vector2(x, y - 44), Vector2(x + w, y - 44), Color("#6e4527"), 4.0)
		"cave":
			var w: float = d.w
			var y0: float = d.y0
			var y1: float = d.y1
			n.draw_rect(Rect2(x - 20, y0, w + 40, y1 - y0), Color("#2a2420"))
			n.draw_rect(Rect2(x, y0, w, y1 - y0), Color("#1a1612"))
			n.draw_texture_rect(Art.puff(), Rect2(x + 40, y1 - 260, w + 120, 300), false, Color("#ffb347", 0.5))
			for k in range(4):
				var lx := x + 40.0 + k * 70.0
				n.draw_line(Vector2(lx, y0), Vector2(lx, y0 + 40 + k * 7.0), Color("#3a322c"), 6.0)
				n.draw_circle(Vector2(lx, y0 + 46 + k * 7.0), 7.0, Color("#ffd27a"))
				n.draw_texture_rect(Art.puff(), Rect2(lx - 30, y0 + 16 + k * 7.0, 60, 60), false, Color("#ffc24a", 0.45))
		"crates":
			for box in [Rect2(x - 70, y - 32, 32, 32), Rect2(x - 36, y - 26, 26, 26), Rect2(x - 62, y - 58, 26, 26)]:
				n.draw_rect(box.grow(2.5), INK)
				n.draw_rect(box, Color("#9a7040"))
				n.draw_line(box.position, box.end, Color("#6a4a28"), 3.0)
			n.draw_circle(Vector2(x + 20, y - 18), 14.0, Color("#f2cc2e")) # a heap of gold
			n.draw_circle(Vector2(x + 38, y - 12), 11.0, Color("#e8b020"))
			n.draw_circle(Vector2(x + 28, y - 28), 9.0, Color("#fff0a0"))

func _draw_sails(n: Node2D) -> void:
	n.draw_circle(Vector2.ZERO, 10.0, INK)
	for k in range(4):
		var a := k * PI * 0.5
		var u := Vector2(cos(a), sin(a))
		var side := u.orthogonal()
		n.draw_line(Vector2.ZERO, u * 112.0, INK, 8.0)
		n.draw_line(Vector2.ZERO, u * 112.0, Color("#9a6a3c"), 4.0)
		var sail := PackedVector2Array([u * 22.0 + side * 3.0, u * 108.0 + side * 3.0, u * 108.0 + side * 30.0, u * 22.0 + side * 30.0])
		n.draw_colored_polygon(sail, Color("#f3ecd8"))
		n.draw_polyline(PackedVector2Array([sail[0], sail[1], sail[2], sail[3], sail[0]]), INK, 2.5, true)
		n.draw_line(u * 65.0 + side * 3.0, u * 65.0 + side * 30.0, Color("#b9ad8f"), 2.0)
	n.draw_circle(Vector2.ZERO, 6.0, Color("#c79a3c"))

# ---------------------------------------------------------------- FROST CAMP (downloaded map)
var _frost_back: Node2D
var _frost_front: Node2D
const FROST_ORBS := [Vector3(250, 620, 26), Vector3(640, 430, 22), Vector3(930, 690, 30), Vector3(1170, 470, 20), Vector3(1500, 360, 34), Vector3(1830, 470, 20), Vector3(2070, 690, 30), Vector3(2360, 430, 22), Vector3(2750, 620, 26), Vector3(700, 1170, 24), Vector3(2300, 1170, 24), Vector3(1500, 1330, 38), Vector3(1180, 1410, 18), Vector3(1820, 1410, 18), Vector3(430, 1100, 16), Vector3(2570, 1100, 16)]

func _build_frost() -> void:
	_frost_back = Node2D.new()
	_frost_back.draw.connect(_draw_frost_back.bind(_frost_back))
	_blocks.add_child(_frost_back)
	_blocks.move_child(_frost_back, 0)
	_frost_front = Node2D.new()
	_frost_front.draw.connect(_draw_frost_front.bind(_frost_front))
	_blocks.add_child(_frost_front)

## Night sky: stars and three swaying aurora ribbons.
func _frost_sky(n: Node2D, half: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in range(110):
		n.draw_circle(Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y * 0.3)), rng.randf_range(0.6, 1.7), Color(0.9, 0.95, 1.0, rng.randf_range(0.3, 0.95) * (0.75 + 0.25 * sin(_clock * 2.0 + i))))
	for band in range(3):
		var color: Color = [Color("#4dffb4"), Color("#4fc8ff"), Color("#a67cff")][band]
		for i in range(46):
			var x := -half.x + i * half.x / 22.5
			var y := -half.y * 0.66 + band * 44.0 + sin(i * 0.31 + band * 1.7 + _clock * 0.5) * 50.0
			n.draw_texture_rect(Art.puff(), Rect2(x - 55, y - 50, 110, 190), false, Color(color, 0.10 + 0.03 * sin(_clock + i + band)))

## Frost camp platforms: military crates and barrels on top, icicles underneath.
func _frost_deco(n: Node2D, r: Rect2, rng: RandomNumberGenerator) -> void:
	if r.size.x >= 240.0 and r.size.y < 200.0 and r.position.y < 1450.0:
		var cx := r.position.x + rng.randf_range(40.0, r.size.x - 120.0)
		var kind := rng.randi() % 3
		var top := r.position.y
		if kind == 0:
			_box(n, Rect2(cx, top - 34, 62, 34), Color("#59603a"))
			n.draw_rect(Rect2(cx + 4, top - 30, 54, 5), Color("#e8b020"))
			n.draw_line(Vector2(cx + 8, top - 18), Vector2(cx + 54, top - 18), Color("#3d4328"), 3.0)
			n.draw_rect(Rect2(cx - 2, top - 38, 66, 6), Color(1, 1, 1, 0.8))
		elif kind == 1:
			_box(n, Rect2(cx, top - 40, 30, 40), Color("#a8302a"))
			n.draw_rect(Rect2(cx + 2, top - 28, 26, 8), Color("#e8b020"))
			n.draw_rect(Rect2(cx - 1, top - 43, 32, 5), Color(1, 1, 1, 0.8))
		else:
			_box(n, Rect2(cx, top - 28, 44, 28), Color("#4a5668"))
			_box(n, Rect2(cx + 46, top - 28, 44, 28), Color("#59603a"))
			n.draw_rect(Rect2(cx - 2, top - 32, 94, 6), Color(1, 1, 1, 0.8))
	if r.end.y < world.y - 1.0:
		var x := r.position.x + 8.0
		while x < r.end.x - 12.0:
			var len := rng.randf_range(10.0, 44.0)
			var wd := rng.randf_range(5.0, 11.0)
			var y := r.end.y - 6.0
			n.draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + wd, y), Vector2(x + wd * 0.5, y + len)]), Color(0.72, 0.9, 1.0, 0.9))
			n.draw_colored_polygon(PackedVector2Array([Vector2(x + wd * 0.2, y), Vector2(x + wd * 0.5, y), Vector2(x + wd * 0.4, y + len * 0.6)]), Color(1, 1, 1, 0.7))
			x += rng.randf_range(14.0, 34.0)

func _frost_tower(n: Node2D, x: float, banner: Color, label: String, door: Color) -> void:
	var steel := Color("#26303f")
	var dark := Color("#161c27")
	_box(n, Rect2(x, 400, 270, 360), steel)
	_box(n, Rect2(x - 14, 360, 298, 56), dark)
	for k in range(4): # hazard stripes on the roof edge
		n.draw_colored_polygon(PackedVector2Array([Vector2(x - 8 + k * 70, 396), Vector2(x + 24 + k * 70, 396), Vector2(x + 4 + k * 70, 412), Vector2(x - 28 + k * 70, 412)]), Color("#e8b020"))
	for wx in [x + 36, x + 120, x + 196]: # glowing windows
		_box(n, Rect2(wx, 450, 40, 36), Color("#ffc66a"), INK, 3.0)
		n.draw_texture_rect(Art.puff(), Rect2(wx - 26, 424, 92, 90), false, Color(1.0, 0.75, 0.3, 0.2))
	n.draw_line(Vector2(x + 135, 360), Vector2(x + 135, 290), INK, 6.0)
	var blink := 0.5 + 0.5 * sin(_clock * 4.0 + x)
	n.draw_circle(Vector2(x + 135, 286), 9.0, banner.lightened(0.2))
	n.draw_texture_rect(Art.puff(), Rect2(x + 135 - 40, 246, 80, 80), false, Color(banner, 0.35 + 0.35 * blink))
	# the hanging banner with a star
	var sway := sin(_clock * 1.6 + x) * 5.0
	n.draw_colored_polygon(PackedVector2Array([Vector2(x + 190, 420), Vector2(x + 250, 420), Vector2(x + 250 + sway, 560), Vector2(x + 220 + sway, 540), Vector2(x + 190 + sway, 560)]), banner)
	n.draw_circle(Vector2(x + 220 + sway * 0.5, 475), 14.0, Color(1, 1, 1, 0.85))
	# the base door
	_box(n, Rect2(x + 30, 640, 120, 120), dark)
	n.draw_rect(Rect2(x + 42, 652, 96, 108), Color(door, 0.55 + 0.2 * sin(_clock * 3.0 + x)))
	n.draw_texture_rect(Art.puff(), Rect2(x - 40, 600, 240, 200), false, Color(door, 0.18))
	n.draw_string(ThemeDB.fallback_font, Vector2(x + 26, 618), label, HORIZONTAL_ALIGNMENT_LEFT, 130, 40, Color(1, 1, 1, 0.85))

func _frost_tunnel(n: Node2D, x0: float, dir: float) -> void:
	# a mine tunnel: dark inside, timber frames, warm lamps, rails and a cart
	var w := 900.0
	var a := x0 if dir > 0.0 else x0 - w
	n.draw_rect(Rect2(a, 1030, w, 220), Color("#09111f"))
	for k in range(4):
		var fx := a + 90.0 + k * 230.0
		var wood := Color("#6b4a2a")
		n.draw_rect(Rect2(fx, 1040, 14, 210), wood)
		n.draw_rect(Rect2(fx + 130, 1040, 14, 210), wood)
		n.draw_rect(Rect2(fx - 6, 1034, 156, 14), wood.lightened(0.1))
		n.draw_line(Vector2(fx, 1100), Vector2(fx + 40, 1048), wood, 8.0)
		n.draw_line(Vector2(fx + 144, 1100), Vector2(fx + 104, 1048), wood, 8.0)
		var lamp := Vector2(fx + 72, 1066)
		n.draw_circle(lamp, 6.0, Color("#ffd98a"))
		n.draw_texture_rect(Art.puff(), Rect2(lamp - Vector2(80, 60), Vector2(160, 150)), false, Color(1.0, 0.7, 0.3, 0.30 + 0.08 * sin(_clock * 5.0 + fx)))
	n.draw_line(Vector2(a, 1240), Vector2(a + w, 1240), Color("#4a5566"), 4.0)
	for k in range(int(w / 40.0)):
		n.draw_rect(Rect2(a + k * 40.0, 1244, 22, 6), Color("#5a3d22"))
	var cx := a + (330.0 if dir > 0.0 else 380.0)
	_box(n, Rect2(cx, 1196, 74, 38), Color("#59616f"))
	n.draw_circle(Vector2(cx + 14, 1238), 8.0, INK)
	n.draw_circle(Vector2(cx + 60, 1238), 8.0, INK)
	n.draw_rect(Rect2(cx + 6, 1186, 62, 12), Color("#8892a2"))

func _draw_frost_back(n: Node2D) -> void:
	var ice := Color("#38b6ff")
	# rock walls beside the fall
	for side in [0, 1]:
		var sx: float = 760.0 if side == 0 else 2240.0
		var d: float = 1.0 if side == 0 else -1.0
		n.draw_colored_polygon(PackedVector2Array([Vector2(sx - d * 120, 220), Vector2(sx + d * 270, 250), Vector2(sx + d * 270, 1000), Vector2(sx - d * 120, 1000), Vector2(sx - d * 60, 600)]), Color("#17284a"))
		n.draw_colored_polygon(PackedVector2Array([Vector2(sx - d * 120, 220), Vector2(sx + d * 270, 250), Vector2(sx + d * 250, 290), Vector2(sx - d * 90, 270), Vector2(sx - d * 100, 262)]), Color("#e9f6ff"))
	# the frozen waterfall
	var fx0 := 1030.0
	var fw := 940.0
	n.draw_rect(Rect2(fx0, -300, fw, 1400), Color("#124f94"))
	for i in range(14):
		var x := fx0 + i * fw / 14.0
		n.draw_rect(Rect2(x, -300, fw / 14.0, 1400), Color(ice, 0.18 + 0.10 * sin(i * 1.7 + _clock * 0.8)))
	for i in range(70):
		var sx := fx0 + 12.0 + fposmod(i * 61.0, fw - 24.0)
		var sy := fposmod(_clock * (170.0 + (i % 5) * 45.0) + i * 83.0, 1500.0) - 350.0
		var ln := 36.0 + (i % 4) * 22.0
		n.draw_line(Vector2(sx, sy), Vector2(sx, sy + ln), Color(0.85, 0.96, 1.0, 0.28 + (i % 3) * 0.12), 3.0)
	# the dam beam and its pillars
	n.draw_rect(Rect2(880, 210, 1240, 46), Color("#262f3d"))
	for k in range(31):
		n.draw_colored_polygon(PackedVector2Array([Vector2(884 + k * 40, 256), Vector2(902 + k * 40, 210), Vector2(918 + k * 40, 210), Vector2(900 + k * 40, 256)]), Color("#d9a521") if k % 2 == 0 else Color("#1b222d"))
	for px in [1010.0, 1330.0, 1650.0, 1940.0]:
		_box(n, Rect2(px, 256, 52, 340), Color("#2c3646"))
		n.draw_rect(Rect2(px + 6, 270, 8, 320), Color(1, 1, 1, 0.07))
	# the control tower in the middle with its screens and the winged star
	_box(n, Rect2(1330, 640, 340, 140), Color("#2b3545"))
	_box(n, Rect2(1390, 580, 220, 70), Color("#344055"))
	for k in range(3):
		n.draw_rect(Rect2(1410 + k * 62, 598, 48, 34), Color(0.25, 0.85, 1.0, 0.7 + 0.2 * sin(_clock * 3.0 + k)))
	n.draw_texture_rect(Art.puff(), Rect2(1330, 520, 340, 180), false, Color(0.2, 0.8, 1.0, 0.16))
	n.draw_circle(Vector2(1500, 712), 26.0, Color(1, 1, 1, 0.16))
	n.draw_colored_polygon(PackedVector2Array([Vector2(1500, 690), Vector2(1507, 706), Vector2(1524, 708), Vector2(1511, 719), Vector2(1515, 736), Vector2(1500, 727), Vector2(1485, 736), Vector2(1489, 719), Vector2(1476, 708), Vector2(1493, 706)]), Color(1, 1, 1, 0.8))
	n.draw_line(Vector2(1440, 580), Vector2(1440, 500), INK, 5.0)
	n.draw_line(Vector2(1560, 580), Vector2(1560, 520), INK, 5.0)
	for bx in [1440.0, 1560.0]:
		var b := 0.5 + 0.5 * sin(_clock * 5.0 + bx)
		n.draw_circle(Vector2(bx, 500 if bx < 1500 else 520), 7.0, Color("#ff4b4b"))
		n.draw_texture_rect(Art.puff(), Rect2(bx - 30, 466 if bx < 1500 else 486, 60, 60), false, Color(1, 0.2, 0.2, 0.2 + 0.5 * b))
	# the two base towers (A red, B blue) and the tunnels
	_frost_tower(n, 40.0, Color("#d43a3a"), "A1", Color("#ff3b3b"))
	_frost_tower(n, 2690.0, Color("#2d6bff"), "B1", Color("#3b8bff"))
	_frost_tunnel(n, 0.0, 1.0)
	_frost_tunnel(n, 3000.0, -1.0)
	# the cavern: glowing ice crystals and a pool of light
	n.draw_texture_rect(Art.puff(), Rect2(1000, 1250, 1000, 340), false, Color(0.2, 0.7, 1.0, 0.20 + 0.06 * sin(_clock * 1.4)))
	var crng := RandomNumberGenerator.new()
	crng.seed = 4
	for i in range(18):
		var bx: float = 950.0 + i * 62.0 + crng.randf_range(-14, 14)
		var h := crng.randf_range(50, 150)
		var wv := crng.randf_range(14, 28)
		var pts := PackedVector2Array([Vector2(bx - wv, 1500), Vector2(bx - wv * 0.3, 1500 - h), Vector2(bx + wv * 0.5, 1500 - h * 0.85), Vector2(bx + wv, 1500)])
		n.draw_colored_polygon(pts, Color(0.35, 0.8, 1.0, 0.85))
		n.draw_colored_polygon(PackedVector2Array([Vector2(bx - wv * 0.3, 1500 - h), Vector2(bx + wv * 0.5, 1500 - h * 0.85), Vector2(bx + wv * 0.1, 1500 - h * 0.4)]), Color(0.85, 0.97, 1.0, 0.8))
		n.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3]]), INK, 2.0)
	# pines on the cliffs
	for tx in [470.0, 560.0, 2440.0, 2530.0, 700.0, 2300.0]:
		for k in range(3):
			var y := 330.0 + k * 38.0
			var wd := 38.0 + k * 20.0
			n.draw_colored_polygon(PackedVector2Array([Vector2(tx, y - 44), Vector2(tx - wd * 0.5, y + 18), Vector2(tx + wd * 0.5, y + 18)]), Color("#0f3a4c"))
			n.draw_colored_polygon(PackedVector2Array([Vector2(tx, y - 44), Vector2(tx - wd * 0.2, y - 18), Vector2(tx + wd * 0.2, y - 18)]), Color(1, 1, 1, 0.75))

func _draw_frost_front(n: Node2D) -> void:
	var ice := Color("#7fdcff")
	var solids: Array = Data.MAPS[map_index].solids
	for r: Rect2 in solids:
		var pulse := 0.4 + 0.15 * sin(_clock * 2.0 + r.position.x * 0.01)
		n.draw_rect(Rect2(r.position.x + 2, r.position.y - 2, r.size.x - 4, 3), Color(ice, pulse))
	# waterfall mist
	for i in range(10):
		var mx := 1000.0 + fposmod(i * 113.0 + _clock * 14.0, 1000.0)
		n.draw_texture_rect(Art.puff(), Rect2(mx - 150, 1020 + (i % 3) * 30 - sin(_clock + i) * 10, 300, 120), false, Color(0.8, 0.95, 1.0, 0.09))
	# the ice balls: floating glossy spheres with rings and orbiting sparks
	for k in range(FROST_ORBS.size()):
		var o: Vector3 = FROST_ORBS[k]
		var c := Vector2(o.x, o.y + sin(_clock * 1.2 + k * 1.3) * 12.0)
		var r := o.z
		n.draw_texture_rect(Art.puff(), Rect2(c - Vector2(r, r) * 2.6, Vector2(r, r) * 5.2), false, Color(0.3, 0.8, 1.0, 0.20 + 0.06 * sin(_clock * 2.0 + k)))
		n.draw_circle(c, r + 3.0, Color("#0a2a55"))
		n.draw_circle(c, r, Color("#2f8fe0"))
		n.draw_circle(c + Vector2(-r * 0.12, -r * 0.14), r * 0.82, Color("#6cc8ff"))
		n.draw_circle(c + Vector2(-r * 0.2, -r * 0.26), r * 0.5, Color("#c6ecff"))
		n.draw_arc(c, r * 0.72, 3.5, 5.4, 12, Color(1, 1, 1, 0.65), 3.0)
		n.draw_circle(c + Vector2(-r * 0.38, -r * 0.42), r * 0.14, Color(1, 1, 1, 0.95))
		n.draw_arc(c, r * 1.5, _clock * 0.8 + k, _clock * 0.8 + k + 2.2, 16, Color(0.8, 0.95, 1.0, 0.45), 2.0)
		for j in range(3):
			var a := _clock * 1.3 + j * TAU / 3.0 + k
			n.draw_circle(c + Vector2(cos(a), sin(a) * 0.5) * r * 1.5, 2.0, Color(1, 1, 1, 0.85))
	# snow dust drifting along the cavern and ice sparks
	for i in range(34):
		var sx := fposmod(i * 91.0 + sin(_clock * 0.7 + i) * 30.0, 3000.0)
		var sy := 1560.0 - fposmod(_clock * (24.0 + (i % 5) * 9.0) + i * 131.0, 1500.0)
		n.draw_circle(Vector2(sx, sy), 1.6 + (i % 3) * 0.7, Color(0.75, 0.93, 1.0, 0.55))


# ---------------------------------------------------------------- CHERRY PLAZA (downloaded map)
var _cherry_back: Node2D
var _cherry_front: Node2D

func _build_cherry() -> void:
	_cherry_back = Node2D.new()
	_cherry_back.draw.connect(_draw_cherry_back.bind(_cherry_back))
	_blocks.add_child(_cherry_back)
	_blocks.move_child(_cherry_back, 0)
	_cherry_front = Node2D.new()
	_cherry_front.draw.connect(_draw_cherry_front.bind(_cherry_front))
	_blocks.add_child(_cherry_front)

## Plaza paving: pale stone slabs with joints.
func _stone(n: Node2D, r: Rect2, rng: RandomNumberGenerator) -> void:
	var y := r.position.y + 22.0
	var row := 0
	while y < r.end.y - 6.0:
		n.draw_line(Vector2(r.position.x + 4, y), Vector2(r.end.x - 4, y), Color(0.3, 0.25, 0.4, 0.22), 2.0)
		var x := r.position.x + (0.0 if row % 2 == 0 else 34.0)
		while x < r.end.x - 4.0:
			if x > r.position.x + 4.0:
				n.draw_line(Vector2(x, y - 22.0), Vector2(x, y), Color(0.3, 0.25, 0.4, 0.2), 2.0)
			x += 68.0
		y += 22.0
		row += 1
	n.draw_rect(Rect2(r.position.x + 3, r.position.y + 3, r.size.x - 6, 4), Color(1, 1, 1, 0.55))

## Platform dressing: flower planters, ammo crates, sandbags and lamp posts on top.
func _cherry_deco(n: Node2D, r: Rect2, rng: RandomNumberGenerator) -> void:
	if r.size.x < 200.0 or r.position.y > 1500.0:
		return
	var top := r.position.y
	var cx := r.position.x + rng.randf_range(24.0, r.size.x - 120.0)
	match rng.randi() % 4:
		0:
			_box(n, Rect2(cx, top - 26, 72, 26), Color("#b9b2c6"))
			for k in range(7):
				var fx := cx + 8.0 + k * 9.5
				n.draw_circle(Vector2(fx, top - 32 - (k % 2) * 4), 6.0, [Color("#ff8fb8"), Color("#ffd1e0"), Color("#ffe27a")][k % 3])
				n.draw_circle(Vector2(fx, top - 32 - (k % 2) * 4), 2.2, Color("#ffd24a"))
		1:
			_box(n, Rect2(cx, top - 34, 64, 34), Color("#4d5b44"))
			n.draw_rect(Rect2(cx + 4, top - 29, 56, 5), Color("#d9b43a"))
			n.draw_line(Vector2(cx + 8, top - 15), Vector2(cx + 56, top - 15), Color("#343e2e"), 3.0)
		2:
			for k in range(3):
				n.draw_circle(Vector2(cx + 14 + k * 24, top - 11), 13.0, INK)
				n.draw_circle(Vector2(cx + 14 + k * 24, top - 11), 11.0, Color("#b39d6a"))
			n.draw_circle(Vector2(cx + 26, top - 27), 12.0, INK)
			n.draw_circle(Vector2(cx + 26, top - 27), 10.0, Color("#c2ac78"))
		_:
			n.draw_line(Vector2(cx, top), Vector2(cx, top - 88), INK, 6.0)
			n.draw_line(Vector2(cx, top), Vector2(cx, top - 88), Color("#2c2a36"), 3.0)
			n.draw_circle(Vector2(cx, top - 94), 9.0, Color("#fff3c0"))
			n.draw_texture_rect(Art.puff(), Rect2(cx - 40, top - 134, 80, 80), false, Color(1.0, 0.92, 0.6, 0.35))

func _cherry_tree(n: Node2D, x: float, base: float, scale: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var trunk := PackedVector2Array([Vector2(x - 20 * scale, base), Vector2(x - 11 * scale, base - 160 * scale), Vector2(x + 13 * scale, base - 170 * scale), Vector2(x + 24 * scale, base)])
	n.draw_colored_polygon(trunk, Color("#4a3030"))
	n.draw_polyline(PackedVector2Array([Vector2(x - 6 * scale, base - 120 * scale), Vector2(x - 90 * scale, base - 200 * scale), Vector2(x - 150 * scale, base - 215 * scale)]), Color("#4a3030"), 14.0 * scale, true)
	n.draw_polyline(PackedVector2Array([Vector2(x + 8 * scale, base - 130 * scale), Vector2(x + 95 * scale, base - 205 * scale), Vector2(x + 160 * scale, base - 230 * scale)]), Color("#4a3030"), 13.0 * scale, true)
	var cols := [Color("#f49ab8"), Color("#f7b3c9"), Color("#ffd0de"), Color("#ee86ab"), Color("#ffe3ec")]
	var centre := Vector2(x, base - 260.0 * scale)
	for k in range(46):
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * 150.0 * scale
		var p := centre + Vector2(cos(a) * d * 1.25, sin(a) * d * 0.75)
		n.draw_circle(p, rng.randf_range(24.0, 44.0) * scale, cols[k % cols.size()])
	for k in range(26):
		var a2 := rng.randf() * TAU
		var d2 := sqrt(rng.randf()) * 140.0 * scale
		n.draw_circle(centre + Vector2(cos(a2) * d2 * 1.25, sin(a2) * d2 * 0.7 - 16.0 * scale), rng.randf_range(8.0, 16.0) * scale, Color(1, 1, 1, 0.5))

func _cherry_tower(n: Node2D, deck: Rect2, banner: Color, label: String) -> void:
	var foot := 1560.0
	var steel := Color("#3a3f50")
	for lx in [deck.position.x + 20.0, deck.end.x - 30.0]:
		n.draw_rect(Rect2(lx, deck.end.y, 10, foot - deck.end.y), steel)
	n.draw_line(Vector2(deck.position.x + 25, deck.end.y), Vector2(deck.end.x - 25, foot - 40), steel, 5.0)
	n.draw_line(Vector2(deck.end.x - 25, deck.end.y), Vector2(deck.position.x + 25, foot - 40), steel, 5.0)
	n.draw_rect(Rect2(deck.position.x, deck.position.y - 40, deck.size.x, 6), steel)
	for k in range(9):
		n.draw_line(Vector2(deck.position.x + 8 + k * deck.size.x / 8.5, deck.position.y), Vector2(deck.position.x + 8 + k * deck.size.x / 8.5, deck.position.y - 40), steel, 3.0)
	var bx := deck.position.x + deck.size.x * 0.5
	n.draw_rect(Rect2(bx - 34, deck.position.y - 190, 68, 120), INK)
	n.draw_rect(Rect2(bx - 31, deck.position.y - 187, 62, 113), banner)
	n.draw_colored_polygon(PackedVector2Array([Vector2(bx - 31, deck.position.y - 74), Vector2(bx, deck.position.y - 92), Vector2(bx + 31, deck.position.y - 74)]), INK)
	n.draw_circle(Vector2(bx, deck.position.y - 140), 16.0, Color("#f3eee0"))
	n.draw_string(ThemeDB.fallback_font, Vector2(bx - 20, deck.position.y - 134), label, HORIZONTAL_ALIGNMENT_CENTER, 40, 18, banner.darkened(0.3))
	n.draw_rect(Rect2(bx - 36, deck.position.y - 226, 72, 30), steel) # searchlight
	n.draw_circle(Vector2(bx, deck.position.y - 211), 11.0, Color("#fff3c0"))
	n.draw_texture_rect(Art.puff(), Rect2(bx - 90, deck.position.y - 300, 180, 160), false, Color(1.0, 0.95, 0.7, 0.22))

func _draw_cherry_back(n: Node2D) -> void:
	var w := 3200.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	# far skyline and soft hills
	for i in range(9):
		var bx := 80.0 + i * 380.0
		n.draw_rect(Rect2(bx, 800 + (i % 3) * 30, 60 + (i % 4) * 16, 260), Color("#b5b4d2"))
	var hill := PackedVector2Array([Vector2(0, 1130)])
	for i in range(33):
		hill.append(Vector2(i * 100.0, 1040.0 + sin(i * 0.5) * 34.0))
	hill.append(Vector2(w, 1130))
	hill.append(Vector2(w, 1560))
	hill.append(Vector2(0, 1560))
	n.draw_colored_polygon(hill, Color("#a6cf8c"))
	n.draw_rect(Rect2(0, 1250, w, 310), Color("#97c67b"))
	# the grand hall: white colonnade, portico and a dome with a flag
	var hx := 1600.0
	var base := 1130.0
	n.draw_rect(Rect2(hx - 560, base - 70, 1120, 70), Color("#e9e6ee"))
	n.draw_rect(Rect2(hx - 560, base - 74, 1120, 8), Color("#ffffff"))
	for k in range(-5, 6):
		n.draw_rect(Rect2(hx + k * 88.0 - 10, base - 70, 20, 62), Color("#cfcbd8"))
	n.draw_rect(Rect2(hx - 420, base - 215, 840, 145), Color("#f6f4f9"))
	n.draw_rect(Rect2(hx - 420, base - 215, 840, 145), INK, false, 3.0)
	for row in range(2):
		for k in range(-4, 5):
			var wx := hx + k * 88.0 - 14.0
			n.draw_rect(Rect2(wx, base - 190 + row * 66, 28, 44), INK)
			n.draw_rect(Rect2(wx + 2, base - 188 + row * 66, 24, 40), Color("#ffd98a"))
	n.draw_colored_polygon(PackedVector2Array([Vector2(hx - 450, base - 215), Vector2(hx, base - 290), Vector2(hx + 450, base - 215)]), Color("#fdfcff"))
	n.draw_polyline(PackedVector2Array([Vector2(hx - 450, base - 215), Vector2(hx, base - 290), Vector2(hx + 450, base - 215), Vector2(hx - 450, base - 215)]), INK, 3.0)
	for k in range(-3, 4):
		n.draw_rect(Rect2(hx + k * 100.0 - 16, base - 212, 32, 142), Color("#ffffff"))
		n.draw_rect(Rect2(hx + k * 100.0 - 16, base - 212, 32, 142), Color("#b9b5c8"), false, 2.0)
	n.draw_rect(Rect2(hx - 150, base - 330, 300, 60), Color("#f2f0f7"))
	n.draw_colored_polygon(PackedVector2Array([Vector2(hx - 160, base - 330), Vector2(hx - 120, base - 420), Vector2(hx + 120, base - 420), Vector2(hx + 160, base - 330)]), Color("#ffffff"))
	n.draw_arc(Vector2(hx, base - 330), 120.0, PI, TAU, 24, INK, 3.0)
	n.draw_line(Vector2(hx, base - 440), Vector2(hx, base - 520), INK, 4.0)
	# grand steps
	for k in range(7):
		n.draw_rect(Rect2(hx - 130 - k * 10.0, base + k * 0.0 - 6 + k * 3.0, 260 + k * 20.0, 6), Color("#dedae6"))
	# lawn path, lamps and low hedges
	for k in range(-6, 7):
		if k % 2 == 0:
			n.draw_line(Vector2(hx + k * 210.0, 1230), Vector2(hx + k * 210.0, 1170), INK, 5.0)
			n.draw_circle(Vector2(hx + k * 210.0, 1164), 8.0, Color("#fff3c0"))
	# helicopter parked on the right lawn
	var hp := Vector2(2560, 1190)
	n.draw_colored_polygon(PackedVector2Array([hp + Vector2(-70, 0), hp + Vector2(-40, -36), hp + Vector2(40, -36), hp + Vector2(80, -8), hp + Vector2(180, -16), hp + Vector2(180, -4), hp + Vector2(70, 14), hp + Vector2(-60, 16)]), Color("#3b4252"))
	n.draw_colored_polygon(PackedVector2Array([hp + Vector2(-60, -6), hp + Vector2(-34, -30), hp + Vector2(10, -30), hp + Vector2(10, -4)]), Color("#8fd0ea"))
	n.draw_line(hp + Vector2(-30, 20), hp + Vector2(60, 20), INK, 3.0)
	n.draw_line(hp + Vector2(0, -36), hp + Vector2(0, -50), INK, 4.0)
	# blossom trees behind and around the plaza
	for t in [[260.0, 1560.0, 1.15, 1], [720.0, 1300.0, 0.7, 2], [1050.0, 1180.0, 0.6, 3], [2150.0, 1180.0, 0.6, 4], [2480.0, 1300.0, 0.7, 5], [2940.0, 1560.0, 1.15, 6], [1600.0, 1180.0, 0.5, 7]]:
		_cherry_tree(n, t[0], t[1], t[2], int(t[3]) * 101)
	# the reflecting pond at the foot of the plaza
	n.draw_rect(Rect2(830, 1480, 1540, 80), Color("#8fb8e0"))
	n.draw_rect(Rect2(830, 1480, 1540, 10), Color("#b9d6f0"))
	n.draw_rect(Rect2(830, 1480, 1540, 80), INK, false, 3.0)
	_cherry_tower(n, Rect2(100, 1040, 440, 34), Color("#b0262e"), "A")
	_cherry_tower(n, Rect2(2660, 1040, 440, 34), Color("#2a62d8"), "B")

func _draw_cherry_front(n: Node2D) -> void:
	var cam := camera.get_screen_center_position() if camera != null else Vector2(1600, 850)
	# rotor of the parked helicopter and pond ripples
	var hp := Vector2(2560, 1140)
	var ang := _clock * 2.0
	n.draw_line(hp + Vector2(cos(ang), 0) * 150.0, hp - Vector2(cos(ang), 0) * 150.0, Color(0.15, 0.15, 0.2, 0.6), 5.0)
	for i in range(6):
		var rx := 900.0 + fposmod(i * 260.0 + _clock * 12.0, 1400.0)
		n.draw_arc(Vector2(rx, 1520.0 + (i % 2) * 14.0), 10.0 + fposmod(_clock * 8.0 + i * 5.0, 22.0), 0.0, TAU, 20, Color(1, 1, 1, 0.3), 2.0)
	# falling cherry petals around the camera
	var count: int = 24 if quality <= 0 else [40, 70, 110][clampi(quality - 1, 0, 2)]
	for i in range(count):
		var fall := 70.0 + (i % 5) * 22.0
		var px := cam.x - 900.0 + fposmod(i * 137.0 + _clock * (26.0 + (i % 4) * 8.0) + sin(_clock * 0.8 + i) * 55.0, 1800.0)
		var py := cam.y - 560.0 + fposmod(i * 89.0 + _clock * fall, 1120.0)
		var rot := _clock * (1.5 + (i % 3)) + i
		var sz := 5.0 + (i % 4) * 1.6
		var d := Vector2(cos(rot), sin(rot)) * sz
		var pts := PackedVector2Array([Vector2(px, py) + d, Vector2(px, py) + d.orthogonal() * 0.5, Vector2(px, py) - d * 0.8, Vector2(px, py) - d.orthogonal() * 0.5])
		n.draw_colored_polygon(pts, Color("#ffb7cf") if i % 3 != 0 else Color("#ffe0ea"))


# ---------------------------------------------------------------- the secret lab (story chapter 2)
var _lab_back: Node2D

func _build_lab() -> void:
	_lab_back = Node2D.new()
	_lab_back.draw.connect(_draw_lab.bind(_lab_back))
	_blocks.add_child(_lab_back)
	_blocks.move_child(_lab_back, 0)

func _draw_lab(n: Node2D) -> void:
	var font := ThemeDB.fallback_font
	var w := world.x
	var h := world.y
	n.draw_rect(Rect2(-900, -900, w + 1800, h + 1800), Color("#10151f"))
	# wall panels
	for x in range(0, int(w), 240):
		n.draw_rect(Rect2(x + 4, 40, 232, h - 140), Color("#1a2231"))
		n.draw_rect(Rect2(x + 4, 40, 232, h - 140), Color("#2b364b"), false, 3.0)
		n.draw_rect(Rect2(x + 20, 70, 200, 14), Color("#243047"))
	# pipes along the ceiling
	for i in range(3):
		n.draw_rect(Rect2(0, 64 + i * 22, w, 10), Color("#3a465c"))
		n.draw_rect(Rect2(0, 64 + i * 22, w, 10), INK, false, 2.0)
	# glass tubes with a sleeping test subject each
	for i in range(7):
		var tx := 260.0 + i * 420.0
		var glow := 0.55 + 0.25 * sin(_clock * 2.0 + i)
		n.draw_rect(Rect2(tx - 60, 330, 120, h - 440), Color(0.2, 1.0, 0.55, 0.16 * glow))
		n.draw_rect(Rect2(tx - 60, 330, 120, h - 440), Color("#7fe8b8", 0.8), false, 5.0)
		n.draw_rect(Rect2(tx - 70, 310, 140, 26), Color("#4a5670"))
		n.draw_rect(Rect2(tx - 70, h - 120, 140, 26), Color("#4a5670"))
		var body := Vector2(tx, h - 300)
		n.draw_circle(body + Vector2(0, -80), 22.0, Color("#3d5b4a", 0.85))
		n.draw_rect(Rect2(body.x - 24, body.y - 58, 48, 120), Color("#3d5b4a", 0.85))
		for b in range(6):
			var by := h - 140.0 - fposmod(_clock * (40.0 + b * 9.0) + b * 113.0 + i * 57.0, h - 520.0)
			n.draw_circle(Vector2(tx - 40 + (b % 3) * 40, by), 3.0 + b % 3, Color(0.8, 1.0, 0.9, 0.6))
	# consoles and blinking lights between the tubes
	for i in range(6):
		var cx := 470.0 + i * 420.0
		n.draw_rect(Rect2(cx - 70, h - 205, 140, 105), Color("#2b364b"))
		n.draw_rect(Rect2(cx - 70, h - 205, 140, 105), INK, false, 3.0)
		n.draw_rect(Rect2(cx - 56, h - 192, 112, 42), Color("#0b1a22"))
		for j in range(5):
			var on := int(_clock * 2.0 + i + j) % 3 != 0
			n.draw_rect(Rect2(cx - 50 + j * 22, h - 140, 14, 10), Color("#3fe08a") if on else Color("#1d4a33"))
	# red warning lamp
	var pulse := 0.5 + 0.5 * sin(_clock * 5.0)
	for x in [120.0, w - 120.0]:
		n.draw_circle(Vector2(x, 130), 16.0, Color(1.0, 0.15, 0.1, 0.5 + 0.5 * pulse))
		n.draw_circle(Vector2(x, 130), 60.0, Color(1.0, 0.1, 0.1, 0.12 * pulse))
	n.draw_string(font, Vector2(w * 0.5 - 330, 200), "PROJECT SUPER SOLDIER  -  RESTRICTED", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color("#ff5a4a", 0.6))
