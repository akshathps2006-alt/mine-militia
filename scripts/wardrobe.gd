extends RefCounted
## The avatar wardrobe: every wearable item and the SVG that draws it.
## A "look" is a Dictionary of item indices, one per category.
##
## Head art uses a face that spans x 9..37, y 12..39 and looks to the right.
## {c} outfit colour, {d} darker, {l} lighter, {b} accent, {h} hair, {s} skin.

# Category key, label, and the part of the soldier the preview should show.
const CATEGORIES := [
	["hat", "HATS", "head"], ["hair", "HAIR", "head"], ["hair_color", "HAIR COLOUR", "head"],
	["beard", "BEARD", "head"], ["glasses", "GLASSES", "head"], ["mask", "MASKS", "head"],
	["outfit", "DRESS", "body"], ["color", "COLOUR", "body"], ["pants", "PANTS", "body"],
	["shoes", "SHOES", "body"], ["skin", "SKIN", "head"],
]

const NAMES := {
	"hat": ["HELMET", "CAP", "BANDANA", "NONE", "BERET", "COWBOY", "TOP HAT", "BEANIE", "HARD HAT", "PIRATE", "CROWN", "WIZARD", "HEADSET", "WINTER", "CHEF", "VIKING", "PARTY", "ARCTIC BEANIE", "GREEN HAT"],
	"hair": ["BALD", "SHORT", "SPIKY", "SIDE SWEEP", "LONG", "PONYTAIL", "AFRO", "MOHAWK", "CURLY", "MAN BUN", "BOB", "FLAT TOP", "ARCTIC SWEPT"],
	"hair_color": ["BLACK", "BROWN", "CHESTNUT", "BLONDE", "GINGER", "WHITE", "BLUE", "PINK", "ICE WHITE"],
	"beard": ["CLEAN", "STUBBLE", "GOATEE", "FULL", "LONG", "MOUSTACHE", "HANDLEBAR", "CHIN STRAP", "SOUL PATCH"],
	"glasses": ["NONE", "SHADES", "AVIATOR", "ROUND", "RED LENS", "3D", "STAR", "VISOR", "GOGGLES", "MONOCLE", "HEART", "EYE PATCH", "BLINDFOLD"],
	"mask": ["NONE", "BANDANA", "SURGICAL", "NINJA", "GAS MASK", "SKULL", "RESPIRATOR", "WAR PAINT", "CLOWN NOSE", "ARCTIC NINJA"],
	"outfit": ["SOLDIER", "T-SHIRT", "HOODIE", "SUIT", "LEATHER", "JERSEY", "TANK TOP", "ARMOUR", "HAWAIIAN", "LAB COAT", "CAMO", "KURTA", "SWEATER", "TRACKSUIT", "NINJA GI", "PIRATE VEST", "ARCTIC JACKET", "GREEN JACKET"],
	"color": ["HERO", "RED", "ORANGE", "YELLOW", "GREEN", "TEAL", "BLUE", "PURPLE", "PINK", "BLACK", "WHITE"],
	"pants": ["ARMY", "JEANS", "BLACK", "KHAKI", "CAMO", "RED", "WHITE", "SHORTS", "TRACK", "CARGO", "ARCTIC SHORTS"],
	"shoes": ["BOOTS", "BLACK BOOTS", "SNEAKERS", "RED KICKS", "BLUE KICKS", "GOLD", "SANDALS", "SNOW BOOTS", "CLEATS", "ARCTIC BOOTS", "GREEN BOOTS"],
	"skin": ["FAIR", "WARM", "TAN", "BROWN", "DEEP"],
	"bundle": ["NONE", "ARCTIC BLUE", "GREEN HAT"],
	"jetfx": ["NONE", "BLUE FLAME"],
}

## Items that only exist inside the Arctic Blue bundle: the wardrobe never lists them.
const BUNDLE_ONLY := {"hat": 17, "hair": 12, "hair_color": 8, "mask": 9, "outfit": 16, "pants": 10, "shoes": 9}
## The Green Hat bundle (a daily login reward) only swaps three pieces.
const GREEN_ONLY := {"hat": 18, "outfit": 17, "shoes": 10}

## True when item i of a category belongs to a bundle (the wardrobe never lists those).
static func is_bundle_piece(key: String, i: int) -> bool:
	return BUNDLE_ONLY.get(key, -1) == i or GREEN_ONLY.get(key, -1) == i

## How many ordinary (non-bundle) items a category has: bundle pieces sit at the end.
static func plain_count(key: String) -> int:
	var n: int = NAMES[key].size()
	while n > 0 and is_bundle_piece(key, n - 1):
		n -= 1
	return n

## The look with the Arctic Blue bundle worn over it (any hero, any look). Other looks pass through.
static func worn(look: Dictionary) -> Dictionary:
	var b := int(look.get("bundle", 0))
	if b == 2:
		var g: Dictionary = look.duplicate()
		for key in GREEN_ONLY:
			g[key] = GREEN_ONLY[key]
		g.color = 0
		return g
	if b != 1:
		return look
	var out: Dictionary = look.duplicate()
	for key in BUNDLE_ONLY:
		out[key] = BUNDLE_ONLY[key]
	out.beard = 0
	out.glasses = 0
	out.color = 0
	return out

const COLORS := [Color.WHITE, Color("#d93a34"), Color("#f08a24"), Color("#f2cc2e"), Color("#4fae45"), Color("#2bb3a3"), Color("#3478e0"), Color("#8a52d9"), Color("#f06aae"), Color("#33363f"), Color("#e9ecf2")]
const HAIR_COLORS := [Color("#25201e"), Color("#5a3825"), Color("#8a4a28"), Color("#e8c35a"), Color("#d96a28"), Color("#e8e6e0"), Color("#3a7be8"), Color("#f06aae"), Color("#e3eefb")]
const SKINS := [Color("#f4cba8"), Color("#e8b48a"), Color("#cf945f"), Color("#a86e45"), Color("#74482e"), Color("#f0903a"), Color("#fbf6ee"), Color("#8f98a3")] # the last three are Ava's, Rish's and Gaba's fur, not choices

static func default_look() -> Dictionary:
	return {"hat": 0, "hair": 1, "hair_color": 1, "beard": 0, "glasses": 0, "mask": 0, "outfit": 0, "color": 0, "pants": 0, "shoes": 0, "skin": 1, "bundle": 0, "jetfx": 0}

## Makes any input (a save file, a network message) into a valid look.
static func clean(raw: Variant) -> Dictionary:
	var look := default_look()
	if raw is Dictionary:
		for key in look:
			var value: Variant = raw.get(key, look[key])
			if value is int or value is float:
				look[key] = clampi(int(value), 0, NAMES[key].size() - 1)
	return look

## A random but not too busy outfit for bots.
static func random_look() -> Dictionary:
	var look := default_look()
	for key in look:
		var count: int = plain_count(key) # never the bundle pieces
		look[key] = randi() % (count if key != "bundle" and key != "jetfx" else 1)
	if randf() < 0.65:
		look.mask = 0
	if randf() < 0.5:
		look.glasses = 0
	if randf() < 0.5:
		look.beard = 0
	return look

const INK := "#1a1d24"

static func _p(d: String, fill: String, width := 2.0) -> String:
	return '<path d="%s" fill="%s" stroke="#1a1d24" stroke-width="%s" stroke-linejoin="round"/>' % [d, fill, width]

static func _l(d: String, color: String, width := 2.0) -> String:
	return '<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"/>' % [d, color, width]

static func _c(x: float, y: float, r: float, fill: String, width := 1.6) -> String:
	return '<circle cx="%s" cy="%s" r="%s" fill="%s" stroke="#1a1d24" stroke-width="%s"/>' % [x, y, r, fill, width]

# ---------------------------------------------------------------- head

static func _hair_back(i: int) -> String:
	match i:
		4: return _p("M10 18 Q2 28 5 45 L17 42 Q13 30 18 18Z", "{h}")
		5: return _p("M11 17 Q-4 18 0 36 Q3 31 6 33 Q4 24 14 24Z", "{h}") + _c(11, 19, 3, "{b}")
		6: return _c(21, 15, 17, "{h}", 2.2)
		10: return _p("M9 17 Q4 28 7 36 L18 35 Q14 26 17 16Z", "{h}")
	return ""

static func _hair_front(i: int) -> String:
	match i:
		1: return _p("M9 22 Q8 9 23 9 Q36 9 36 19 Q28 14 20 16 Q13 17 13 25Z", "{h}")
		2: return _p("M9 21 L7 9 L14 12 L16 2 L22 10 L28 2 L30 11 L38 8 L35 19 Q23 13 12 19 L11 25Z", "{h}")
		3: return _p("M8 23 Q5 7 24 7 Q40 8 38 22 Q32 12 20 18 Q12 21 13 26Z", "{h}")
		4: return _p("M8 25 Q7 8 23 9 Q37 9 36 20 Q25 13 14 18 L12 28Z", "{h}")
		5: return _p("M9 23 Q8 9 23 9 Q36 9 36 19 Q27 13 13 18 L12 25Z", "{h}")
		6: return _p("M9 20 Q10 6 23 7 Q37 7 36 19 Q23 12 9 20Z", "{h}")
		7: return _p("M17 15 L14 4 L20 7 L23 -3 L27 6 L33 1 L31 15 Q24 11 17 15Z", "{h}")
		8: return _c(12, 18, 5, "{h}") + _c(16, 12, 6, "{h}") + _c(24, 10, 6.5, "{h}") + _c(32, 13, 5.5, "{h}") + _c(11, 25, 4, "{h}")
		9: return _c(13, 8, 6, "{h}", 2.0) + _p("M9 22 Q8 10 23 10 Q36 10 36 19 Q23 13 12 20Z", "{h}")
		10: return _p("M8 28 Q6 8 23 8 Q38 8 37 21 L33 17 Q23 15 15 18 L14 30Z", "{h}")
		11: return _p("M10 21 L9 5 L34 5 L36 19 Q23 13 10 21Z", "{h}")
		12: return _p("M8 25 Q5 9 22 8 Q39 8 37 23 L33 17 L30 24 L26 16 L21 23 L17 16 L13 25Z", "{h}")
	return ""

## Hair that still shows around a hat.
static func _hair_under_hat(i: int) -> String:
	if i == 0 or i == 7:
		return ""
	return _p("M9 19 Q8 26 11 31 L15 28 Q12 24 14 19Z", "{h}", 1.4)

static func _beard(i: int) -> String:
	match i:
		1: return '<path d="M14 29 Q18 39 24 39 Q34 38 35 29 Q26 33 14 29Z" fill="{h}" fill-opacity="0.35"/>'
		2: return _p("M25 35 Q30 34 34 33 Q33 42 29 42 Q25 41 25 35Z", "{h}", 1.4)
		3: return _p("M11 27 Q11 42 24 42 Q36 41 36 28 Q31 31 31 31 Q27 29 23 32 Q17 32 11 27Z", "{h}")
		4: return _p("M11 27 Q10 40 20 43 Q24 52 29 46 Q37 40 36 28 Q31 31 23 31 Q17 32 11 27Z", "{h}")
		5: return _p("M22 31 Q28 27 36 30 Q31 32 29 31 Q26 34 22 31Z", "{h}", 1.4)
		6: return _l("M19 28 Q19 33 26 31 Q29 30 31 31 Q38 34 37 28", "{h}", 2.8)
		7: return _l("M12 26 Q13 39 25 39 Q33 39 35 31", "{h}", 3.0)
		8: return _p("M27 36 L31 36 L29 40Z", "{h}", 1.2)
	return ""

static func _glasses(i: int) -> String:
	var arm := _l("M20 23 L12 25", INK, 1.6)
	match i:
		1: return arm + _p("M19 21 L30 21 Q30 30 24 30 Q19 29 19 21Z M31 21 L38 21 Q38 29 34 29 Q31 28 31 21Z", "#15171c", 1.6) + _l("M21 23 L24 23", "#ffffff", 1.3)
		2: return arm + _p("M19 21 Q30 19 30 23 Q29 31 23 30 Q19 28 19 21Z M31 22 Q38 20 38 23 Q37 29 34 29 Q31 28 31 22Z", "#4a8a9c", 1.4) + _l("M19 21 L38 21", "#d8b34a", 1.4) + _l("M22 23 L25 22", "#dff6ff", 1.2)
		3: return arm + '<g fill="#bfe8ff" fill-opacity="0.35" stroke="#2c2f38" stroke-width="1.6"><circle cx="25" cy="25" r="5.4"/><circle cx="34" cy="25" r="4"/></g>' + _l("M30 25 L30.5 25", INK, 1.6)
		4: return arm + _p("M18 21 L38 21 L36 29 L21 29Z", "#c4241f", 1.8) + _l("M21 23 L27 23", "#ffb0a8", 1.4)
		5: return arm + '<rect x="19" y="21" width="11" height="8" fill="#e8453c" stroke="#f6f4ec" stroke-width="2.4"/><rect x="31" y="21" width="7" height="8" fill="#38b4f0" stroke="#f6f4ec" stroke-width="2.4"/>'
		6: return arm + _p("M25 17 L27 22 L32 22 L28 26 L30 31 L25 28 L20 31 L22 26 L18 22 L23 22Z M35 19 L36 23 L40 23 L37 26 L38 30 L35 28 L32 30 L33 26 L31 23 L34 23Z", "#ffcf33", 1.2) + _c(25, 25, 2, "#1a1d24", 0) + _c(35, 25, 1.6, "#1a1d24", 0)
		7: return arm + _p("M16 20 Q30 17 39 21 L38 28 Q29 26 18 29Z", "#27d6c8", 2.0) + _l("M20 23 Q29 21 36 23", "#e8fffd", 1.6)
		8: return _l("M12 22 L39 22", "#3a2c20", 3.0) + _c(25, 24, 5.6, "#8fe3ff", 2.4) + _c(34.5, 24, 4.2, "#8fe3ff", 2.4)
		9: return '<circle cx="33" cy="25" r="5" fill="#cdeeff" fill-opacity="0.35" stroke="#d8b34a" stroke-width="2"/>' + _l("M37 28 Q36 36 28 40", "#d8b34a", 1.0)
		10: return arm + _p("M25 31 Q17 26 19 22 Q22 19 25 23 Q28 19 31 22 Q32 26 25 31Z M35 30 Q30 26 31 23 Q33 21 35 23 Q37 21 39 23 Q40 26 35 30Z", "#ff4f8a", 1.4)
		12: return _p("M8 20 Q22 17 38 21 L38 30 Q22 28 8 30Z", "#15171c", 1.6) + _l("M12 22 L34 23", "#3a3f4c", 1.2)
		11: return _l("M9 20 L37 22", INK, 1.8) + _p("M20 21 L31 22 Q30 31 25 31 Q20 29 20 21Z", "#15171c", 1.6)
	return ""

static func _mask(i: int) -> String:
	match i:
		1: return _p("M12 27 Q25 30 37 28 L34 36 L26 46 L17 37Z", "{b}") + _l("M12 27 L5 23", "{b}", 3.0)
		2: return _l("M14 29 L12 26 M14 35 L11 30", "#f4f7fa", 1.4) + _p("M15 28 Q27 25 37 29 Q36 38 27 39 Q18 38 15 28Z", "#9fd8e8", 1.6) + _l("M19 32 L33 32 M20 35 L32 35", "#6aa8bc", 1.0)
		3: return _p("M9 28 Q22 31 37 28 Q36 39 23 40 Q10 39 9 28Z", "#262a33") + _l("M9 28 L2 33 M9 29 L4 39", "#262a33", 3.0)
		4: return _p("M17 28 Q28 25 37 29 L35 39 Q27 43 20 38Z", "#4b5560") + _c(30, 35, 5.5, "#2c333d") + _c(30, 35, 2, "#8b95a3", 0.8) + _l("M18 30 L11 24", "#2c333d", 2.4)
		5: return _p("M13 27 Q25 30 37 27 Q36 38 31 39 L19 39 Q13 35 13 27Z", "#f2efe4") + _l("M19 34 L34 34 M22 31 L22 38 M26 31 L26 39 M30 31 L30 38", INK, 1.2)
		6: return _l("M15 30 L10 26", INK, 2.0) + _c(29, 34, 6.5, "#5a6573", 2.0) + _c(21, 34, 3.6, "#e8a23a") + _c(37, 33, 3, "#e8a23a") + _l("M26 32 L32 32 M26 35 L32 35", "#c3ccd6", 1.2)
		7: return _l("M20 30 L25 34 M22 28 L28 33", "#c4241f", 2.4) + _l("M31 31 L36 29", "#c4241f", 2.4) + _l("M14 33 L20 36", "#2f7a3a", 2.4)
		8: return _c(36.5, 29, 4.2, "#e8332b") + _c(35.2, 27.6, 1.2, "#ffb0a8", 0)
		9: return _p("M9 27 Q22 30 37 27 Q36 41 23 41 Q10 40 9 27Z", "#16181e", 2.2) + _l("M9 27 L2 31 M9 30 L3 38", "#16181e", 3.0) + _l("M10 27.5 Q22 31 36 27.5", "#37d6ff", 1.3) + _l("M14 34 Q23 37 33 33", "#2c3340", 1.2)
	return ""

static func _hat(i: int) -> String:
	match i:
		0: return _p("M5 22 Q4 3 22 3 Q39 3 40 20 L41 22 Q24 16 5 24Z", "{c}", 2.4) + '<path d="M10 14 Q13 6 24 6 Q17 9 15 16Z" fill="{l}"/>' + _l("M6 19 Q22 12 39 18", "{b}", 3.4) + '<rect x="25" y="9" width="11" height="7" rx="3.5" fill="#8fe3ff" stroke="#1a1d24" stroke-width="1.8"/>' + _l("M27 11 l4 0", "#ffffff", 1.5)
		1: return _p("M8 19 Q9 5 23 5 Q36 5 36 18Z", "{b}", 2.4) + _p("M22 17 Q36 12 44 19 Q34 20 22 20Z", "{d}") + _c(23, 11, 3.4, "#ffe27a", 1.2) + _l("M11 13 Q14 8 20 7", "#ffffff", 1.6)
		2: return _p("M8 16 Q22 11 37 17 L36 21.5 Q22 16 9 22Z", "{b}", 1.8) + _p("M8 18 L1 15 L4 21 L0 26 L9 22Z", "{b}", 1.6)
		4: return _p("M6 18 Q4 5 22 5 Q43 5 39 15 L36 19 Q22 14 8 21Z", "#8a2f35", 2.2) + _l("M23 5 L25 0", INK, 2.4) + _c(14, 15, 2.6, "#ffe27a", 1.0)
		5: return _p("M12 16 Q12 0 19 2 Q23 5 27 2 Q34 0 34 16Z", "#8d5a30", 2.2) + _p("M0 15 Q23 25 46 13 Q38 23 23 22 Q8 23 0 15Z", "#a86e3c", 2.2) + _l("M13 14 Q23 17 33 14", "#3a2415", 3.0)
		6: return _p("M13 -8 L33 -8 L32 16 L14 16Z", "#22252d", 2.2) + _p("M5 15 Q23 11 41 15 L40 19 Q23 15 6 19Z", "#22252d", 2.2) + '<rect x="14" y="8" width="18" height="5" fill="#c4241f"/>' + _l("M17 -5 L17 5", "#5a6070", 2.0)
		7: return _p("M8 21 Q7 2 23 2 Q38 2 37 19 Q23 12 8 21Z", "{c}", 2.2) + _p("M7 20 Q23 10 38 18 L37 22 Q23 15 8 25Z", "{d}", 1.8) + _c(22, 1, 4, "#f2f2f2")
		8: return _p("M8 18 Q8 2 23 2 Q38 2 38 18Z", "#f2c022", 2.2) + _p("M4 18 Q23 13 43 18 L42 21 Q23 17 5 22Z", "#e8a812") + _l("M18 4 L18 15 M28 4 L28 15", "#fff1a8", 2.4)
		9: return _p("M2 19 Q8 14 8 7 Q22 -6 37 7 Q37 15 45 18 Q23 12 2 19Z", "#22252d", 2.2) + _c(23, 6, 4, "#f2efe4", 1.0) + _l("M18 11 L28 15 M28 11 L18 15", "#f2efe4", 1.8)
		10: return _p("M10 18 L9 1 L16 9 L23 -3 L29 9 L37 2 L35 17 Q23 12 10 18Z", "#ffc926", 2.2) + _c(23, 10, 2.8, "#e8332b", 1.0) + _c(15, 13, 1.8, "#38b4f0", 0.8) + _c(31, 12, 1.8, "#38b4f0", 0.8)
		11: return _p("M10 17 Q18 6 17 -9 Q28 -6 34 16 Q23 12 10 17Z", "#4a3a9c", 2.2) + _p("M3 17 Q23 8 43 16 Q23 22 3 17Z", "#5b49b8", 2.2) + _p("M22 0 L23.5 4 L27 4 L24 6 L25 10 L22 8 L19 10 L20 6 L17 4 L21 4Z", "#ffe27a", 0.8)
		12: return _l("M10 25 Q5 3 24 7 Q34 8 35 15", "#2b2f38", 4.0) + _c(12, 27, 6, "{b}", 2.0) + _c(12, 27, 2.4, "#2b2f38", 0)
		13: return _p("M8 19 Q10 0 26 2 Q40 4 42 16 Q35 8 33 17 Q23 12 8 19Z", "#d12f2f", 2.2) + _p("M7 18 Q22 10 37 16 L36 21 Q22 15 8 23Z", "#f6f4ec", 1.8) + _c(42, 17, 4, "#f6f4ec")
		14: return _c(14, 4, 7, "#f6f4ec", 2.0) + _c(24, -1, 8, "#f6f4ec", 2.0) + _c(33, 4, 7, "#f6f4ec", 2.0) + _p("M12 4 L34 4 L34 17 Q23 13 12 18Z", "#f6f4ec") + _l("M18 8 L18 13 M28 7 L28 13", "#c8ccd2", 1.4)
		15: return _p("M9 14 Q-2 10 2 -3 Q5 6 13 8Z M35 12 Q46 8 43 -4 Q40 5 31 6Z", "#f2ead0", 1.8) + _p("M7 19 Q8 2 23 2 Q38 2 38 17 Q23 12 7 19Z", "#8b95a3", 2.2) + _l("M23 3 L23 14", "#c3ccd6", 3.0) + _l("M8 17 Q23 11 37 16", "#d8a23a", 3.0)
		18: return _p("M5 16 Q24 22 43 15 L42 19 Q24 26 6 21Z", "#1d7a36", 2.2) + _p("M12 16 Q11 -3 24 -3 Q37 -3 36 15 Q24 20 12 16Z", "#2fbf55", 2.4) + _l("M12 11 Q24 15 36 10", "#ffd23f", 3.0) + _c(24, 12.5, 2.2, "#f6f4ec", 0) + _l("M16 1 Q22 -1 29 1", "#8cf0a0", 1.6)
		17: return _p("M9 15 Q8 -2 24 -2 Q40 -2 37 15 Q24 9 9 15Z", "#1e5fd6", 2.4) + _p("M8 13 Q23 6 38 12 L38 17 Q23 11 8 18Z", "#2a86ff", 2.0) + _l("M9 17 Q23 11 37 16", "#4be3ff", 1.8) + '<rect x="13" y="6" width="9" height="3.4" rx="1.2" transform="rotate(-16 17 8)" fill="#e6edf4" stroke="#1a1d24" stroke-width="1.2"/>' + _c(15, 7.6, 1, "#27a8ff", 0) + _l("M14 1 Q20 -1 28 1", "#7fb8ff", 1.4)
		16: return _p("M13 14 L24 -9 L34 13 Q23 10 13 14Z", "#38b4f0", 2.0) + _l("M18 4 L31 7 M16 10 L26 12", "#ffe27a", 2.6) + _c(24, -9, 3, "#ff4f8a")
	return ""

## The complete head as an SVG body in face coordinates.
static func head_svg(look: Dictionary) -> String:
	var face := _p("M9 24 Q8 12 22 12 Q37 12 36 26 Q35 39 22 39 Q10 39 9 24Z", "{s}", 2.4)
	face += '<path d="M10 28 Q13 38 24 38 Q17 36 15 27Z" fill="#000000" fill-opacity="0.14"/>'
	var eyes := '<ellipse cx="25" cy="25" rx="4" ry="4.6" fill="#fff" stroke="#1a1d24" stroke-width="1.2"/><ellipse cx="33" cy="25" rx="2.8" ry="4" fill="#fff" stroke="#1a1d24" stroke-width="1.2"/><circle cx="26.4" cy="25.6" r="2" fill="#1a1d24"/><circle cx="33.6" cy="25.6" r="1.6" fill="#1a1d24"/>'
	var brows := _l("M20 19.5 L29 21.5 M31.5 21.5 L36 20", "#4a2c1c", 2.2)
	var mouth := _l("M25 33 Q29 34.5 33 32", "#7a3d2c", 1.8)
	var ear := _c(13, 27, 3, "{s}", 1.2)
	var hat: int = look.hat
	var hair := _hair_front(look.hair) if hat == 3 or hat == 12 else _hair_under_hat(look.hair)
	if hat == 2 or hat == 17: # a headband or the beanie leaves the fringe showing
		hair = _hair_front(look.hair)
	return _hair_back(look.hair) + face + _beard(look.beard) + mouth + eyes + brows + ear + hair + _mask(look.mask) + _glasses(look.glasses) + _hat(hat)

# ---------------------------------------------------------------- body (30 x 28)

static func torso_svg(outfit: int) -> String:
	var shape := "M5 4 Q15 0 25 4 L27 21 Q15 27 3 21Z"
	var base := _p(shape, "{c}", 2.4) + '<path d="M5 5 Q8 3 11 3 L9 22 L4 20Z" fill="{d}"/>'
	var belt := '<rect x="3.5" y="18" width="23" height="5" fill="#33271c" stroke="#1a1d24" stroke-width="1.4"/><rect x="13" y="17.5" width="5" height="6" fill="#f2c94c" stroke="#1a1d24" stroke-width="1"/>'
	match outfit:
		0: return base + _l("M10 3 L14 12 L21 3", "{d}", 3.0) + _l("M8 6 L22 20", "#3a2c20", 3.6) + '<rect x="16" y="10" width="7" height="6" rx="1" fill="{b}" stroke="#1a1d24" stroke-width="1.2"/>' + belt + '<rect x="5" y="20" width="6" height="6" rx="1.5" fill="#5d6b45" stroke="#1a1d24" stroke-width="1.2"/>' + _l("M18 5 Q23 6 24 10", "{l}", 2.0)
		1: return base + _l("M11 3 Q16 8 21 3", "{d}", 2.4) + _c(17, 13, 3.6, "{l}", 1.2)
		2: return base + _p("M7 3 Q16 -1 24 4 Q19 11 15 9 Q9 9 7 3Z", "{d}", 1.6) + _l("M13 9 L12 15 M19 9 L20 15", "#f2f2f2", 1.4) + _p("M8 18 L22 18 L20 23 L10 23Z", "{d}", 1.4)
		3: return _p(shape, "#2b2f3a", 2.4) + _p("M11 3 L16 17 L21 3Z", "#f6f4ec", 1.2) + _p("M15 5 L17 5 L18.5 15 L16 19 L13.5 15Z", "{c}", 1.0) + _l("M10 3 L15 16 M22 3 L17 16", "#5a6070", 2.2) + _c(9, 15, 1.2, "#f2c94c", 0)
		4: return _p(shape, "#5a3a26", 2.4) + _p("M11 3 L16 11 L21 3Z", "{c}", 1.2) + _p("M7 4 L14 10 L10 12Z M25 4 L18 10 L22 12Z", "#7a5436", 1.2) + _l("M16 11 L16 24", "#d8dde4", 1.8) + _l("M6 17 L11 18 M21 18 L26 17", "#c3ccd6", 1.4)
		5: return base + _l("M5 8 L25 8", "#f6f4ec", 3.0) + _l("M13 13 L16 11 L16 21 M12.5 21 L19.5 21", "#f6f4ec", 2.2) + _l("M11 3 Q16 7 21 3", "#f6f4ec", 2.0)
		6: return _p(shape, "{s}", 2.4) + _p("M9 3 L11 3 Q16 12 20 3 L22 3 L24 22 Q15 26 6 22Z", "{c}", 1.6) + belt
		7: return base + _p("M6 6 Q15 3 24 6 L23 17 Q15 21 7 17Z", "#5a6573", 1.8) + _l("M15 5 L15 19 M8 11 L22 11", "#2c333d", 1.6) + '<rect x="9" y="7" width="4" height="2.5" fill="#c3ccd6"/>' + belt
		8: return base + _c(9, 10, 2.6, "#f6f4ec", 0) + _c(20, 8, 2.6, "#ffe27a", 0) + _c(17, 18, 2.8, "#f6f4ec", 0) + _c(8, 19, 2, "#ffe27a", 0) + _c(22, 17, 2, "#ff7aa8", 0) + _p("M10 3 L16 11 L22 3Z", "{s}", 1.2)
		9: return _p("M5 4 Q15 0 25 4 L28 24 Q15 28 2 24Z", "#f6f4ec", 2.4) + _p("M11 3 L16 13 L21 3Z", "{c}", 1.2) + _l("M16 13 L16 25", "#b8bec8", 1.6) + '<rect x="19" y="15" width="6" height="5" fill="none" stroke="#8a929e" stroke-width="1.2"/>' + _l("M22 15 L22 11", "#e8332b", 1.6)
		10: return _p(shape, "#6a7a44", 2.4) + '<path d="M6 6 Q12 5 11 11 Q7 14 5 11Z M17 12 Q23 9 25 15 Q21 19 18 17Z M9 18 Q15 16 15 22 L9 22Z" fill="#41532a"/><path d="M17 4 Q22 5 20 9 Q16 9 17 4Z M5 16 L9 15 L8 19Z" fill="#a89a66"/>' + belt
		11: return _p("M5 4 Q15 0 25 4 L28 25 Q15 28 2 25Z", "{c}", 2.4) + _l("M16 3 L16 16", "#f2c94c", 2.4) + _l("M11 3 Q16 7 21 3", "#f2c94c", 2.0) + _c(16, 7, 0.9, "#f6f4ec", 0) + _c(16, 11, 0.9, "#f6f4ec", 0) + _l("M4 23 Q15 27 26 23", "#f2c94c", 1.8)
		12: return base + _l("M5 11 L8 9 L11 12 L14 9 L17 12 L20 9 L23 12 L26 10", "#f6f4ec", 2.0) + _l("M5 17 L25 17", "{l}", 2.4) + _l("M10 3 Q16 8 22 3", "{d}", 3.0)
		13: return base + _l("M16 3 L16 24", "#f6f4ec", 2.0) + _l("M6 6 L8 22 M25 6 L23 22", "#f6f4ec", 2.0) + _l("M10 3 L16 8 L22 3", "{d}", 2.6)
		14: return _p(shape, "#262a33", 2.4) + _l("M9 3 L21 17 M23 3 L13 15", "{c}", 2.6) + '<rect x="3.5" y="17" width="23" height="5" fill="{c}" stroke="#1a1d24" stroke-width="1.4"/>' + _l("M20 22 L22 26 M17 22 L17 26", "{c}", 2.0)
		17: return _p(shape, "#2e9e4a", 2.4) + _p("M5 4 L11 3 L9 22 L3 21Z M25 4 L19 3 L21 22 L27 21Z", "#1d6d33", 1.8) + _l("M16 4 L16 24", "#d8f5c8", 1.8) + _l("M10 3 L16 11 L22 3", "#8cf0a0", 2.4) + '<rect x="3.5" y="18" width="23" height="4" fill="#ffd23f" stroke="#1a1d24" stroke-width="1.2"/>'
		16: return _p(shape, "#c9d2dc", 2.4) + _p("M5 4 L11 3 L9 22 L3 21Z M25 4 L19 3 L21 22 L27 21Z", "#16181e", 1.8) + _l("M7 8 L24 17 M9 17 L23 9", "#1f7cff", 3.0) + _l("M7 8 L24 17 M9 17 L23 9", "#8fefff", 0.9) + _l("M15 5 L15 17", "#4be3ff", 1.4) + _l("M9 3 L12 -1 L16 3 L19 -1 L22 3", "#16181e", 3.0) + _p("M4 3 L1.5 -3 L8 2Z M26 3 L28.5 -3 L22 2Z", "#e4eaf1", 1.2) + '<rect x="3.5" y="18" width="23" height="4.6" fill="#1f5fd0" stroke="#1a1d24" stroke-width="1.4"/><rect x="13" y="17.5" width="5" height="5.6" fill="#e4eaf1" stroke="#1a1d24" stroke-width="1"/>'
		15: return _p(shape, "#e9e2cf", 2.4) + _l("M6 9 L25 9 M5 14 L26 14", "{c}", 2.6) + _p("M5 4 L12 3 L11 22 L3 21Z M25 4 L20 3 L21 22 L27 21Z", "#4a2f22", 1.6) + belt
	return base

static func boot_svg(i: int) -> String:
	var boot := "M2 2 L10 2 L11 5 Q17 5 16.5 10 L2 10Z"
	var sole := _l("M2 9 L16 9", INK, 2.6)
	match i:
		1: return _p(boot, "#25272e") + sole + _l("M4 4 L9 4", "#5a6070", 1.4)
		2: return _p(boot, "#f2f4f8") + _l("M2 9 L16 9", "#8a929e", 2.4) + _l("M5 4 L9 7 M8 4 L11 6", "#38b4f0", 1.4)
		3: return _p(boot, "#e0352f") + _l("M2 9 L16 9", "#ffffff", 2.4) + _l("M4 6 Q9 8 13 5", "#ffffff", 1.6)
		4: return _p(boot, "#2f6fe0") + _l("M2 9 L16 9", "#ffffff", 2.4) + _l("M5 4 L9 7 M8 3 L11 6", "#ffffff", 1.4)
		5: return _p(boot, "#f2c022") + sole + _l("M4 4 L9 4 M12 7 L14 7", "#fff3b0", 1.6)
		6: return _p("M3 4 L10 4 Q16 6 16 9 L3 9Z", "{s}", 1.6) + _l("M2 10 L16 10", "#7a4a26", 2.6) + _l("M6 4 L9 9 M12 6 L10 9", "#7a4a26", 1.8)
		7: return _p("M2 2 L11 2 L11 5 Q17 5 17 11 L1 11Z", "#c98f52") + _l("M1 3 L12 3", "#f6f4ec", 3.6) + sole
		10: return _p(boot, "#1f8a3a") + sole + _l("M4 4 L9 4", "#8cf0a0", 1.4) + _l("M3 6.5 L14 6.5", "#ffd23f", 1.2)
		9: return _p(boot, "#16181e") + sole + _l("M5 4 L9 7 M8 3.5 L11 6", "#27a8ff", 2.0) + _l("M3 6.5 L14 6.5", "#9aa4b0", 1.2)
		8: return _p(boot, "#22252d") + _l("M3 11 L4 12 M7 11 L8 12 M11 11 L12 12 M15 11 L16 12", "#c3ccd6", 1.6) + _l("M5 4 L9 7", "#9aff5a", 1.8)
	return _p(boot, "#4a3526") + sole + _l("M4 4 L9 4", "#8a6a4c", 1.4)

## [leg colour, shorts (bare lower leg), side stripe, camo patches]
static func pants_style(i: int, tint: Color) -> Array:
	var none := Color(0, 0, 0, 0)
	match i:
		1: return [Color("#3d5f94"), false, none, false]
		2: return [Color("#2a2d36"), false, none, false]
		3: return [Color("#b09a6a"), false, none, false]
		4: return [Color("#66743f"), false, none, true]
		5: return [Color("#b8352f"), false, none, false]
		6: return [Color("#dfe3ea"), false, none, false]
		7: return [Color("#4a6a8a"), true, none, false]
		8: return [Color("#262a33"), false, Color("#f2f4f8"), false]
		9: return [Color("#6d6250"), false, Color("#453d30"), false]
		10: return [Color("#16181e"), false, Color("#27a8ff"), false]
	return [tint.darkened(0.45).lerp(Color("#4b5236"), 0.5), false, none, false]
