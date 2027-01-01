extends RefCounted
## The battle royale island: terrain, buildings, hiding grass and loot.
## Everything is generated from fixed seeds, so every player builds the same island.

const Data := preload("res://scripts/data.gd")
const STEP := 20.0
const WORLD := Vector2(12000, 2600)

# Ground height (y, smaller = higher) at key points; the gaps are smoothed.
const PROFILE := [
	[0, 2330], [900, 2330], [1250, 2200], [1480, 2020], [1700, 1900], [2000, 1830], [2700, 1800],
	[3000, 1740], [3300, 1560], [3650, 1500], [4000, 1700], [4300, 1790], [5100, 1790],
	[5400, 1760], [6500, 1760], [6900, 1700], [7300, 1500], [7800, 1160], [8150, 930], [8500, 1150],
	[8900, 1550], [9300, 1740], [9500, 1790], [10500, 1790], [10900, 1740], [11400, 1680], [12000, 1660],
]
# Flat building sites: [x0, x1, ground y]
const PADS := [
	[1850, 2650, 1810], [4250, 5150, 1790], [5450, 6450, 1760], [9400, 10300, 1790],
	[3480, 3860, 1500], [8050, 8250, 930], [6950, 7250, 1700], [10600, 11300, 1730],
]

const CITY_WORLD := Vector2(24000, 2600)
const PARK := Vector2(8200, 9800) # the green park in New York (no buildings)
const CITY_PROFILE := [
	[0, 2330], [900, 2330], [1500, 2150], [1900, 1830], [2000, 1810], [3200, 1810], [3500, 2100],
	[3700, 2250], [4000, 2150], [4300, 1800], [4500, 1790], [23000, 1790], [23400, 1900],
	[23800, 2300], [24000, 2330],
]
const AVENGERS_X := 13000.0
const LIBERTY_X := 2450.0

static var _cache := {}
static var _city_cache := {}

## The level for a battle royale map index.
static func level(map: int) -> Dictionary:
	return city() if map == Data.NYC_MAP else island()

static func ground(heights: PackedFloat32Array, x: float) -> float:
	var f := clampf(x / STEP, 0.0, heights.size() - 1.001)
	var i := int(f)
	return lerpf(heights[i], heights[i + 1], f - i)

static func island() -> Dictionary:
	if _cache.is_empty():
		_cache = _build()
	return _cache

static func _base_height(x: float, table: Array = PROFILE) -> float:
	var y := 1660.0
	for i in range(table.size() - 1):
		var a: Array = table[i]
		var b: Array = table[i + 1]
		if x >= a[0] and x <= b[0]:
			var t: float = (x - a[0]) / float(b[0] - a[0])
			t = t * t * (3.0 - 2.0 * t)
			y = lerpf(a[1], b[1], t)
			break
	return y

static func _build() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424242
	var count := int(WORLD.x / STEP) + 2
	var heights := PackedFloat32Array()
	heights.resize(count)
	for i in range(count):
		var x := i * STEP
		var y := _base_height(x)
		var land := clampf((2250.0 - y) / 400.0, 0.0, 1.0)
		y += (sin(x * 0.011) * 14.0 + sin(x * 0.0043 + 1.3) * 26.0 + sin(x * 0.027) * 5.0) * land
		heights[i] = y
	for pad in PADS: # level ground for buildings, blended into the hills
		_flatten(heights, pad[0], pad[1], pad[2])
	var solids: Array = []
	var structures: Array = []
	var houses: Array = [] # interiors where soldiers cannot be seen from outside
	var spots: Array = [] # [x, y] where loot may be placed
	# ---- generic houses
	var taken: Array = [[4560, 4690], [5480, 6420], [9680, 9980], [8030, 8240], [3480, 3770]] # x ranges already built on
	var x := 1800.0
	while x < WORLD.x - 500.0:
		var w := float(rng.randi_range(230, 300))
		var h := float(rng.randi_range(150, 185))
		var l := ground(heights, x)
		var r := ground(heights, x + w)
		var gy := (l + r) * 0.5
		if absf(l - r) > 170.0 or gy > Data.ROYALE_WATER - 30.0 or _overlaps(taken, x - 30.0, x + w + 30.0) or rng.randf() < 0.12:
			x += 140.0
			continue
		_flatten(heights, x, x + w, gy)
		var n0 := solids.size()
		_house(solids, structures, houses, spots, x, gy, w, h, rng.randi_range(-1, 1), rng)
		structures[-1].parts = solids.slice(n0)
		taken.append([x, x + w])
		x += w + rng.randf_range(90.0, 190.0) # always room to walk out between houses
	# ---- landmarks
	var n1 := solids.size()
	_clock_tower(solids, structures, spots, 4620.0, ground(heights, 4620.0))
	structures[-1].parts = solids.slice(n1)
	n1 = solids.size()
	_factory(solids, structures, houses, spots, 5500.0, 1760.0)
	structures[-1].parts = solids.slice(n1)
	n1 = solids.size()
	_skyscraper(solids, structures, houses, spots, 9700.0, 1790.0)
	structures[-1].parts = solids.slice(n1)
	n1 = solids.size()
	_peak_hut(solids, structures, spots, 8100.0, 930.0)
	structures[-1].parts = solids.slice(n1)
	n1 = solids.size()
	_bunker(solids, structures, houses, spots, 3500.0, 1500.0)
	structures[-1].parts = solids.slice(n1)
	for i in range(int(4560 / STEP), int(4690 / STEP)):
		heights[i] = 1790.0
	# only every other building hides the soldiers inside (marked with a leaf sign)
	var room_buildings: Array = structures.filter(func(st: Dictionary): return st.kind in ["house", "factory", "tower", "bunker"])
	var hiding_rooms: Array = []
	for i in range(room_buildings.size()):
		var hides := i % 2 == 0
		room_buildings[i].hides = hides
		if hides:
			hiding_rooms.append(houses[i])
	houses = hiding_rooms
	# ---- hiding grass (big bushes) on land
	var bushes: Array = []
	x = 1650.0
	while x < WORLD.x - 120.0:
		x += rng.randf_range(24.0, 70.0)
		var gy2 := ground(heights, x)
		if gy2 > Data.ROYALE_WATER - 20.0 or _overlaps(taken, x - 40.0, x + 40.0):
			continue
		if absf(ground(heights, x - 30.0) - ground(heights, x + 30.0)) > 80.0:
			continue
		bushes.append(Vector2(x, gy2 + 2.0))
	# ---- trees (scenery only)
	var trees: Array = []
	x = 1500.0
	while x < WORLD.x - 60.0:
		x += rng.randf_range(50.0, 150.0)
		var gy3 := ground(heights, x)
		if gy3 > Data.ROYALE_WATER + 10.0 or _overlaps(taken, x - 60.0, x + 60.0):
			continue
		trees.append({"pos": Vector2(x, gy3 + 4.0), "kind": 0 if (x < 2900.0 or x > 9000.0 or gy3 > 1780.0) else 1, "size": rng.randf_range(0.8, 1.35)})
	# ---- loot on the ground and in buildings
	var loot: Array = []
	for spot in spots:
		loot.append(spot)
	var step_x := 170.0
	x = 1700.0
	while x < WORLD.x - 100.0:
		x += step_x * rng.randf_range(0.6, 1.4)
		var gy4 := ground(heights, x)
		if gy4 < Data.ROYALE_WATER - 10.0:
			loot.append([x, gy4 - 30.0])
	loot = loot.filter(func(spot): return not solids.any(func(r: Rect2): return r.grow(6.0).has_point(Vector2(spot[0], spot[1]))))
	return {"heights": heights, "solids": solids, "structures": structures, "houses": houses, "bushes": bushes, "trees": trees, "loot": loot, "rng_seed": rng.seed}

static func _overlaps(list: Array, a: float, b: float) -> bool:
	for r in list:
		if a < r[1] and b > r[0]:
			return true
	return false

## A one-room house. `door` 0 opens on the left, 1 on the right, -1 has both.
static func _house(solids: Array, structures: Array, houses: Array, spots: Array, x: float, gy: float, w: float, h: float, door: int, rng: RandomNumberGenerator) -> void:
	var door_h := 84.0
	var t := 14.0
	solids.append(Rect2(x - 12.0, gy - h - 16.0, w + 24.0, 18.0)) # roof
	if door != 0 and door != -1:
		solids.append(Rect2(x, gy - h, t, h - 6.0)) # closed left wall
	else:
		solids.append(Rect2(x, gy - h, t, h - door_h)) # left wall with a doorway
	if door != 1 and door != -1:
		solids.append(Rect2(x + w - t, gy - h, t, h - 6.0))
	else:
		solids.append(Rect2(x + w - t, gy - h, t, h - door_h))
	if w > 300.0: # a shelf inside the bigger houses
		solids.append(Rect2(x + w * 0.3, gy - 70.0, w * 0.4, 10.0))
	houses.append(Rect2(x + t, gy - h, w - 2.0 * t, h))
	structures.append({"kind": "house", "rect": Rect2(x, gy - h - 16.0, w, h + 16.0), "tone": rng.randi() % 4, "door": door})
	spots.append([x + w * 0.5, gy - 30.0])
	if rng.randf() < 0.6:
		spots.append([x + w * 0.3, gy - 30.0])

static func _clock_tower(solids: Array, structures: Array, spots: Array, x: float, gy: float) -> void:
	var w := 150.0
	var h := 760.0
	var t := 16.0
	solids.append(Rect2(x, gy - h, t, h - 90.0)) # left wall, doorway at the bottom
	solids.append(Rect2(x + w - t, gy - h, t, h - 90.0))
	for i in range(1, 5): # floors with an alternating gap to fly through
		var fy := gy - i * 150.0
		if i % 2 == 0:
			solids.append(Rect2(x + t, fy, w - t * 2.0 - 54.0, 12.0))
		else:
			solids.append(Rect2(x + t + 54.0, fy, w - t * 2.0 - 54.0, 12.0))
		spots.append([x + w * 0.5, fy - 30.0])
	solids.append(Rect2(x - 14.0, gy - h - 16.0, w + 28.0, 20.0)) # roof
	solids.append(Rect2(x + w * 0.5 - 6.0, gy - h - 150.0, 12.0, 134.0)) # spire
	structures.append({"kind": "clock", "rect": Rect2(x - 14.0, gy - h - 160.0, w + 28.0, h + 160.0)})
	spots.append([x + w * 0.5, gy - 30.0])

static func _factory(solids: Array, structures: Array, houses: Array, spots: Array, x: float, gy: float) -> void:
	var w := 900.0
	var h := 330.0
	var t := 20.0
	solids.append(Rect2(x, gy - h, t, h - 96.0))
	solids.append(Rect2(x + w - t, gy - h, t, h - 96.0))
	solids.append(Rect2(x - 10.0, gy - h - 20.0, w + 20.0, 24.0))
	solids.append(Rect2(x + 120.0, gy - 140.0, 300.0, 14.0)) # catwalks
	solids.append(Rect2(x + 480.0, gy - 210.0, 300.0, 14.0))
	solids.append(Rect2(x + 330.0, gy - 270.0, 24.0, 130.0))
	solids.append(Rect2(x + 700.0, gy - 120.0, 120.0, 120.0)) # crates
	solids.append(Rect2(x + 60.0, gy - 90.0, 90.0, 90.0))
	solids.append(Rect2(x + 150.0, gy - h - 420.0, 70.0, 400.0)) # smoke stacks
	solids.append(Rect2(x + 600.0, gy - h - 300.0, 70.0, 280.0))
	houses.append(Rect2(x + t, gy - h, w - 2.0 * t, h))
	structures.append({"kind": "factory", "rect": Rect2(x - 10.0, gy - h - 440.0, w + 20.0, h + 440.0)})
	for p in [[x + 270, gy - 170], [x + 640, gy - 240], [x + 450, gy - 30], [x + 780, gy - 150], [x + 100, gy - 120]]:
		spots.append(p)

static func _skyscraper(solids: Array, structures: Array, houses: Array, spots: Array, x: float, gy: float) -> void:
	var w := 260.0
	var h := 1000.0
	var t := 18.0
	solids.append(Rect2(x, gy - h, t, h - 96.0))
	solids.append(Rect2(x + w - t, gy - h, t, h - 96.0))
	for i in range(1, 8):
		var fy := gy - i * 125.0
		var gap := 80.0
		if i % 2 == 0:
			solids.append(Rect2(x + t, fy, w - t * 2.0 - gap, 12.0))
		else:
			solids.append(Rect2(x + t + gap, fy, w - t * 2.0 - gap, 12.0))
		spots.append([x + w * 0.5, fy - 30.0])
	solids.append(Rect2(x - 20.0, gy - h - 18.0, w + 40.0, 20.0))
	solids.append(Rect2(x + w * 0.5 - 4.0, gy - h - 220.0, 8.0, 200.0)) # antenna
	houses.append(Rect2(x + t, gy - h, w - 2.0 * t, h))
	structures.append({"kind": "tower", "rect": Rect2(x - 20.0, gy - h - 230.0, w + 40.0, h + 230.0)})
	spots.append([x + w * 0.5, gy - 30.0])
	spots.append([x + w * 0.5 - 20.0, gy - h - 40.0])

static func _peak_hut(solids: Array, structures: Array, spots: Array, x: float, gy: float) -> void:
	solids.append(Rect2(x - 10.0, gy - 120.0, 220.0, 14.0))
	solids.append(Rect2(x - 10.0, gy - 120.0, 14.0, 50.0))
	solids.append(Rect2(x + 190.0, gy - 120.0, 14.0, 120.0))
	solids.append(Rect2(x + 95.0, gy - 400.0, 10.0, 290.0)) # radio mast
	structures.append({"kind": "mast", "rect": Rect2(x - 10.0, gy - 410.0, 230.0, 420.0)})
	spots.append([x + 100.0, gy - 140.0])
	spots.append([x + 40.0, gy - 30.0])

static func _bunker(solids: Array, structures: Array, houses: Array, spots: Array, x: float, gy: float) -> void:
	solids.append(Rect2(x, gy - 150.0, 16.0, 70.0))
	solids.append(Rect2(x + 240.0, gy - 150.0, 16.0, 150.0))
	solids.append(Rect2(x - 8.0, gy - 168.0, 272.0, 20.0))
	houses.append(Rect2(x + 16.0, gy - 150.0, 224.0, 150.0))
	structures.append({"kind": "bunker", "rect": Rect2(x - 8.0, gy - 168.0, 272.0, 170.0)})
	spots.append([x + 120.0, gy - 30.0])
	spots.append([x + 60.0, gy - 30.0])

## Level ground between x0 and x1 at height y, blended into the land around it.
static func _flatten(heights: PackedFloat32Array, x0: float, x1: float, y: float) -> void:
	var from := int(x0 / STEP)
	var to := int(x1 / STEP)
	var blend := 10
	for i in range(maxi(0, from - blend), mini(heights.size(), to + blend + 1)):
		var w := 1.0
		if i < from:
			w = 1.0 - (from - i) / float(blend + 1)
		elif i > to:
			w = 1.0 - (i - to) / float(blend + 1)
		w = w * w * (3.0 - 2.0 * w)
		heights[i] = lerpf(heights[i], y, clampf(w, 0.0, 1.0))


# ---------------------------------------------------------------- New York

static func city() -> Dictionary:
	if _city_cache.is_empty():
		_city_cache = _build_city()
	return _city_cache

static func _build_city() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1010101
	var count := int(CITY_WORLD.x / STEP) + 2
	var heights := PackedFloat32Array()
	heights.resize(count)
	for i in range(count):
		var x := i * STEP
		var y := _base_height(x, CITY_PROFILE)
		var land := clampf((2250.0 - y) / 400.0, 0.0, 1.0)
		y += (sin(x * 0.011) * 5.0 + sin(x * 0.0043 + 1.3) * 9.0) * land
		heights[i] = y
	var solids: Array = []
	var structures: Array = []
	var houses: Array = []
	var spots: Array = []
	var taken: Array = [[LIBERTY_X - 120.0, LIBERTY_X + 520.0], [AVENGERS_X - 80.0, AVENGERS_X + 460.0], [PARK.x, PARK.y]]
	_flatten(heights, LIBERTY_X - 100.0, LIBERTY_X + 500.0, 1810.0)
	_flatten(heights, AVENGERS_X - 60.0, AVENGERS_X + 440.0, 1790.0)
	# ---- the city blocks
	var x := 4500.0
	while x < CITY_WORLD.x - 800.0:
		if _overlaps(taken, x, x + 60.0):
			x += 60.0
			continue
		var tall := rng.randf() < 0.5
		var w := float(rng.randi_range(190, 270)) if tall else float(rng.randi_range(210, 260))
		var gy := (ground(heights, x) + ground(heights, x + w)) * 0.5
		if gy > Data.ROYALE_WATER - 30.0 or _overlaps(taken, x - 4.0, x + w + 4.0):
			x += 140.0
			continue
		_flatten(heights, x, x + w, gy)
		var n0 := solids.size()
		if tall:
			_office(solids, structures, houses, spots, x, gy, w, float(rng.randi_range(380, 1150)), rng)
		else:
			_house(solids, structures, houses, spots, x, gy, w, float(rng.randi_range(150, 185)), rng.randi_range(-1, 1), rng)
		structures[-1].parts = solids.slice(n0)
		taken.append([x, x + w])
		x += w + (rng.randf_range(125.0, 200.0) if rng.randf() < 0.3 else rng.randf_range(10.0, 45.0)) # some gaps you can walk out through
	# ---- landmarks
	var n1 := solids.size()
	_avengers_tower(solids, structures, houses, spots, AVENGERS_X, 1790.0)
	structures[-1].parts = solids.slice(n1)
	n1 = solids.size()
	_liberty(solids, structures, spots, LIBERTY_X, 1810.0)
	structures[-1].parts = solids.slice(n1)
	var balloons: Array = []
	for at in [Vector2(6600, 900), Vector2(18400, 820)]:
		n1 = solids.size()
		_balloon(solids, structures, spots, at)
		structures[-1].parts = solids.slice(n1)
		balloons.append(at)
	# only every other building with a room hides the soldiers inside (marked with a leaf sign)
	var room_buildings: Array = structures.filter(func(st: Dictionary): return st.kind in ["house", "office", "avengers"])
	var hiding_rooms: Array = []
	for i in range(room_buildings.size()):
		var hides := i % 2 == 0
		room_buildings[i].hides = hides
		if hides:
			hiding_rooms.append(houses[i])
	houses = hiding_rooms
	# ---- hiding grass: street bushes and the park
	var bushes: Array = []
	x = 1850.0
	while x < CITY_WORLD.x - 120.0:
		x += rng.randf_range(50.0, 120.0) if (x > PARK.x and x < PARK.y) else rng.randf_range(90.0, 220.0)
		var gy2 := ground(heights, x)
		if gy2 > Data.ROYALE_WATER - 20.0 or _overlaps(taken.slice(0, 2), x - 40.0, x + 40.0):
			continue
		bushes.append(Vector2(x, gy2 + 2.0))
	var trees: Array = []
	x = 1900.0
	while x < CITY_WORLD.x - 60.0:
		var in_park := x > PARK.x and x < PARK.y
		x += rng.randf_range(60.0, 130.0) if in_park else rng.randf_range(260.0, 520.0)
		var gy3 := ground(heights, x)
		if gy3 > Data.ROYALE_WATER - 10.0 or _overlaps(taken.slice(3), x - 60.0, x + 60.0) and not in_park:
			continue
		trees.append({"pos": Vector2(x, gy3 + 4.0), "kind": 1 if (in_park or x > 4400.0) else 0, "size": rng.randf_range(0.8, 1.3)})
	var loot: Array = []
	for spot in spots:
		loot.append(spot)
	x = 1900.0
	while x < CITY_WORLD.x - 100.0:
		x += 260.0 * rng.randf_range(0.7, 1.4)
		var gy4 := ground(heights, x)
		if gy4 < Data.ROYALE_WATER - 10.0:
			loot.append([x, gy4 - 30.0])
	loot = loot.filter(func(spot): return not solids.any(func(r: Rect2): return r.grow(6.0).has_point(Vector2(spot[0], spot[1]))))
	return {"heights": heights, "solids": solids, "structures": structures, "houses": houses, "bushes": bushes, "trees": trees, "loot": loot, "balloons": balloons, "rng_seed": rng.seed}

## An office block: walls with a doorway, floors with alternating gaps, a roof.
static func _office(solids: Array, structures: Array, houses: Array, spots: Array, x: float, gy: float, w: float, h: float, rng: RandomNumberGenerator) -> void:
	var t := 16.0
	solids.append(Rect2(x, gy - h, t, h - 96.0))
	solids.append(Rect2(x + w - t, gy - h, t, h - 96.0))
	var floors := int(h / 130.0)
	for i in range(1, floors + 1):
		var fy := gy - i * 130.0
		var gap := 80.0
		if i % 2 == 0:
			solids.append(Rect2(x + t, fy, w - t * 2.0 - gap, 12.0))
		else:
			solids.append(Rect2(x + t + gap, fy, w - t * 2.0 - gap, 12.0))
		if i % 2 == 1:
			spots.append([x + w * 0.5, fy - 30.0])
	solids.append(Rect2(x - 14.0, gy - h - 16.0, w + 28.0, 20.0))
	var mast := rng.randf() < 0.4
	if mast:
		solids.append(Rect2(x + w * 0.5 - 4.0, gy - h - 190.0, 8.0, 172.0))
	houses.append(Rect2(x + t, gy - h, w - 2.0 * t, h))
	structures.append({"kind": "office", "rect": Rect2(x - 14.0, gy - h - (200.0 if mast else 20.0), w + 28.0, h + (200.0 if mast else 20.0)), "tone": rng.randi() % 5, "mast": mast})
	spots.append([x + w * 0.5, gy - 30.0])
	spots.append([x + w * 0.5 - 20.0, gy - h - 40.0])

## Avengers Tower: a wide stepped tower with a big A on its face.
static func _avengers_tower(solids: Array, structures: Array, houses: Array, spots: Array, x: float, gy: float) -> void:
	var w := 380.0
	var h := 1300.0
	var t := 18.0
	solids.append(Rect2(x, gy - h, t, h - 110.0))
	solids.append(Rect2(x + w - t, gy - h, t, h - 110.0))
	var floors := int(h / 140.0)
	for i in range(1, floors + 1):
		var fy := gy - i * 140.0
		var gap := 110.0
		if i % 2 == 0:
			solids.append(Rect2(x + t, fy, w - t * 2.0 - gap, 12.0))
		else:
			solids.append(Rect2(x + t + gap, fy, w - t * 2.0 - gap, 12.0))
		spots.append([x + w * 0.5, fy - 30.0])
	solids.append(Rect2(x - 20.0, gy - h - 18.0, w + 40.0, 22.0)) # roof
	solids.append(Rect2(x + 60.0, gy - h - 110.0, 260.0, 16.0)) # the crown ring on top
	houses.append(Rect2(x + t, gy - h, w - 2.0 * t, h))
	structures.append({"kind": "avengers", "rect": Rect2(x - 20.0, gy - h - 130.0, w + 40.0, h + 130.0)})
	spots.append([x + w * 0.5, gy - 30.0])
	spots.append([x + w * 0.5, gy - h - 134.0])
	spots.append([x + w * 0.5 + 60.0, gy - h - 40.0])

## The Statue of Liberty on her island: a pedestal, a column of robe, the crown and the torch to stand on.
static func _liberty(solids: Array, structures: Array, spots: Array, x: float, gy: float) -> void:
	solids.append(Rect2(x - 40.0, gy - 40.0, 320.0, 40.0)) # star fort base
	solids.append(Rect2(x + 20.0, gy - 300.0, 200.0, 260.0)) # pedestal
	solids.append(Rect2(x, gy - 316.0, 240.0, 18.0)) # pedestal ledge
	solids.append(Rect2(x + 85.0, gy - 640.0, 70.0, 326.0)) # robe
	solids.append(Rect2(x + 70.0, gy - 800.0, 100.0, 14.0)) # crown
	solids.append(Rect2(x + 170.0, gy - 980.0, 70.0, 12.0)) # torch platform
	structures.append({"kind": "liberty", "rect": Rect2(x - 40.0, gy - 1100.0, 320.0, 1100.0)})
	spots.append([x + 120.0, gy - 346.0])
	spots.append([x + 120.0, gy - 830.0])
	spots.append([x + 205.0, gy - 1010.0])
	spots.append([x + 120.0, gy - 70.0])

## A hot-air balloon: the basket is a platform players can stand in.
static func _balloon(solids: Array, structures: Array, spots: Array, at: Vector2) -> void:
	solids.append(Rect2(at.x - 56.0, at.y, 112.0, 12.0))
	solids.append(Rect2(at.x - 56.0, at.y - 46.0, 8.0, 46.0))
	solids.append(Rect2(at.x + 48.0, at.y - 46.0, 8.0, 46.0))
	structures.append({"kind": "balloon", "rect": Rect2(at.x - 150.0, at.y - 420.0, 300.0, 440.0), "at": at})
	spots.append([at.x, at.y - 30.0])
	spots.append([at.x + 20.0, at.y - 30.0])
