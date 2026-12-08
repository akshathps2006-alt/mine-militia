extends RefCounted
## Original cartoon art, written as small SVGs and rasterised at run time,
## so the project stays free of binary image assets.

const Data := preload("res://scripts/data.gd")
const INK := Color("#1a1d24")
const SS := 3.0 # supersampling factor

static var _cache := {}

static func svg(key: String, w: float, h: float, body: String) -> Texture2D:
	if not _cache.has(key):
		var img := Image.new()
		img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>' % [w, h, w, h, body], SS)
		img.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]

## Soft white disc, tinted when drawn: smoke, glows, fire.
static func puff() -> Texture2D:
	return svg("puff", 64, 64, '<defs><radialGradient id="g"><stop offset="0" stop-color="#fff" stop-opacity="1"/><stop offset="0.55" stop-color="#fff" stop-opacity="0.7"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient></defs><circle cx="32" cy="32" r="32" fill="url(#g)"/>')

static func _paint(body: String, tint: Color, band: Color) -> String:
	return body.replace("{c}", "#" + tint.to_html(false)).replace("{d}", "#" + tint.darkened(0.38).to_html(false)).replace("{l}", "#" + tint.lightened(0.35).to_html(false)).replace("{b}", "#" + band.to_html(false))

static func head(tint: Color, band: Color, helmet: int) -> Texture2D:
	var face := '<path d="M9 24 Q8 12 22 12 Q37 12 36 26 Q35 39 22 39 Q10 39 9 24Z" fill="#e8b48a" stroke="#1a1d24" stroke-width="2.4"/><path d="M10 28 Q13 38 24 38 Q17 36 15 27Z" fill="#c98f68"/><ellipse cx="25" cy="25" rx="4" ry="4.6" fill="#fff" stroke="#1a1d24" stroke-width="1.2"/><ellipse cx="33" cy="25" rx="2.8" ry="4" fill="#fff" stroke="#1a1d24" stroke-width="1.2"/><circle cx="26.4" cy="25.6" r="2" fill="#1a1d24"/><circle cx="33.6" cy="25.6" r="1.6" fill="#1a1d24"/><path d="M20 19.5 L29 21.5 M31.5 21.5 L36 20" stroke="#4a2c1c" stroke-width="2.2" stroke-linecap="round"/><path d="M25 33 Q29 34.5 33 32" fill="none" stroke="#7a3d2c" stroke-width="1.8" stroke-linecap="round"/><circle cx="13" cy="27" r="3" fill="#d89f78" stroke="#1a1d24" stroke-width="1.2"/>'
	var hats := [
		'<path d="M5 22 Q4 3 22 3 Q39 3 40 20 L41 22 Q24 16 5 24Z" fill="{c}" stroke="#1a1d24" stroke-width="2.4" stroke-linejoin="round"/><path d="M10 14 Q13 6 24 6 Q17 9 15 16Z" fill="{l}"/><path d="M6 19 Q22 12 39 18" fill="none" stroke="{b}" stroke-width="3.4"/><rect x="25" y="9" width="11" height="7" rx="3.5" fill="#8fe3ff" stroke="#1a1d24" stroke-width="1.8"/><path d="M27 11 l4 0" stroke="#fff" stroke-width="1.5"/>',
		'<path d="M8 19 Q9 5 23 5 Q36 5 36 18Z" fill="{b}" stroke="#1a1d24" stroke-width="2.4" stroke-linejoin="round"/><path d="M22 17 Q36 12 44 19 Q34 20 22 20Z" fill="{d}" stroke="#1a1d24" stroke-width="2" stroke-linejoin="round"/><circle cx="23" cy="11" r="3.4" fill="#ffe27a" stroke="#1a1d24" stroke-width="1.2"/><path d="M11 13 Q14 8 20 7" fill="none" stroke="#fff" stroke-opacity="0.5" stroke-width="2"/>',
		'<path d="M10 17 L8 8 L15 11 L17 2 L23 9 L28 3 L30 11 L37 9 L35 18Z" fill="#5a3825" stroke="#1a1d24" stroke-width="2.2" stroke-linejoin="round"/><path d="M8 16 Q22 11 37 17 L36 21.5 Q22 16 9 22Z" fill="{b}" stroke="#1a1d24" stroke-width="1.8"/><path d="M8 18 L1 15 L4 21 L0 26 L9 22Z" fill="{b}" stroke="#1a1d24" stroke-width="1.6"/><path d="M12 22 Q11 14 17 12" fill="none" stroke="#2b2f38" stroke-width="2.6"/><circle cx="13" cy="26" r="4" fill="#3b414d" stroke="#1a1d24" stroke-width="1.6"/>',
	]
	var h := helmet % 3
	return svg("head%d%s%s" % [h, tint.to_html(false), band.to_html(false)], 44, 42, _paint(face + hats[h], tint, band))

static func torso(tint: Color, band: Color) -> Texture2D:
	return svg("torso" + tint.to_html(false) + band.to_html(false), 30, 28, _paint('<path d="M5 4 Q15 0 25 4 L27 21 Q15 27 3 21Z" fill="{c}" stroke="#1a1d24" stroke-width="2.4" stroke-linejoin="round"/><path d="M5 5 Q8 3 11 3 L9 22 L4 20Z" fill="{d}"/><path d="M10 3 L14 12 L21 3" fill="none" stroke="{d}" stroke-width="3"/><path d="M8 6 L22 20" stroke="#3a2c20" stroke-width="3.6"/><rect x="16" y="10" width="7" height="6" rx="1" fill="{b}" stroke="#1a1d24" stroke-width="1.2"/><rect x="3.5" y="18" width="23" height="5" fill="#33271c" stroke="#1a1d24" stroke-width="1.4"/><rect x="13" y="17.5" width="5" height="6" fill="#f2c94c" stroke="#1a1d24" stroke-width="1"/><rect x="5" y="20" width="6" height="6" rx="1.5" fill="#5d6b45" stroke="#1a1d24" stroke-width="1.2"/><path d="M18 5 Q23 6 24 10" fill="none" stroke="{l}" stroke-width="2"/>', tint, band))

static func pack() -> Texture2D:
	return svg("pack", 20, 34, '<defs><linearGradient id="m" x1="0" x2="1"><stop offset="0" stop-color="#5b6672"/><stop offset="0.4" stop-color="#d5dee6"/><stop offset="1" stop-color="#4a535e"/></linearGradient></defs><rect x="2" y="3" width="9" height="24" rx="4.5" fill="url(#m)" stroke="#1a1d24" stroke-width="2"/><rect x="9" y="5" width="9" height="22" rx="4.5" fill="url(#m)" stroke="#1a1d24" stroke-width="2"/><rect x="2" y="12" width="16" height="4" fill="#d9573f" stroke="#1a1d24" stroke-width="1.2"/><path d="M4 27 L3 32 L10 32 L9 27Z M11 27 L10 32 L17 32 L16 27Z" fill="#39404a" stroke="#1a1d24" stroke-width="1.4"/>')

static func boot() -> Texture2D:
	return svg("boot", 18, 12, '<path d="M2 2 L10 2 L11 5 Q17 5 16.5 10 L2 10Z" fill="#4a3526" stroke="#1a1d24" stroke-width="2" stroke-linejoin="round"/><path d="M2 9 L16 9" stroke="#1a1d24" stroke-width="2.6"/><path d="M4 4 L9 4" stroke="#8a6a4c" stroke-width="1.4"/>')

## Guns are 60x26 with the grip at (14, 13), pointing right.
static func gun_texture(w: int) -> Texture2D:
	var defs := '<defs><linearGradient id="m" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#aab6c2"/><stop offset="0.45" stop-color="#5a6573"/><stop offset="1" stop-color="#2c333d"/></linearGradient><linearGradient id="w" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#c98a4b"/><stop offset="1" stop-color="#6e4322"/></linearGradient><linearGradient id="o" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#9bb45f"/><stop offset="1" stop-color="#475a2b"/></linearGradient></defs><g stroke="#1a1d24" stroke-width="1.8" stroke-linejoin="round">'
	var parts := [
		'<path d="M12 13 L19 13 L17 23 L11 22Z" fill="url(#w)"/><rect x="10" y="7" width="23" height="8" rx="2" fill="url(#m)"/><rect x="31" y="8.5" width="4" height="4" fill="#2c333d"/><path d="M14 9 L26 9" stroke="#e8f0f8" stroke-width="1"/>',
		'<path d="M1 9 L12 9 L12 15 L6 19 L1 18Z" fill="url(#w)"/><path d="M26 14 L33 14 L37 24 L30 25Z" fill="#2c333d"/><path d="M13 14 L18 14 L17 21 L12 20Z" fill="url(#w)"/><rect x="10" y="7" width="29" height="9" rx="2" fill="url(#m)"/><rect x="39" y="8" width="9" height="6" fill="url(#o)"/><rect x="47" y="9.5" width="9" height="3" fill="#2c333d"/><path d="M18 7 L19 3 L29 3 L30 7" fill="none"/>',
		'<path d="M0 8 L13 9 L13 15 L3 20 L0 18Z" fill="url(#w)"/><rect x="10" y="7" width="17" height="9" rx="2" fill="url(#m)"/><rect x="26" y="7" width="29" height="4.5" fill="url(#m)"/><rect x="26" y="12" width="25" height="3.5" fill="#39414c"/><rect x="29" y="11" width="14" height="7" rx="2" fill="url(#w)"/><path d="M32 12 L32 17 M36 12 L36 17 M40 12 L40 17" stroke-width="1"/>',
		'<path d="M0 9 L14 9 L14 16 L8 16 L2 21 L0 19Z" fill="url(#o)"/><rect x="12" y="9" width="23" height="7" rx="2" fill="url(#m)"/><rect x="34" y="10.5" width="24" height="3.4" fill="#4a535e"/><rect x="55" y="9.5" width="4" height="5.4" fill="#2c333d"/><path d="M20 16 L25 16 L24 22 L20 22Z" fill="#2c333d"/><rect x="16" y="2" width="21" height="6" rx="3" fill="#2f3742"/><circle cx="36" cy="5" r="2" fill="#8ee6ff" stroke-width="1"/>',
		'<path d="M17 15 L23 15 L22 24 L16 23Z" fill="url(#w)"/><rect x="4" y="5" width="45" height="12" rx="3" fill="url(#o)"/><path d="M2 3 L8 5 L8 17 L2 19Z" fill="#39414c"/><rect x="44" y="3" width="7" height="16" rx="2" fill="#39414c"/><path d="M51 6 Q60 11 51 16Z" fill="#e8613a"/><rect x="24" y="1" width="9" height="5" rx="1" fill="#2c333d"/><path d="M12 6 L12 16 M38 6 L38 16" stroke="#e8c14c" stroke-width="2.4"/>',
	]
	return svg("gun%d" % w, 60, 26, defs + parts[w] + "</g>")

static func medkit() -> Texture2D:
	return svg("medkit", 32, 30, '<path d="M11 7 L11 3 L21 3 L21 7" fill="none" stroke="#1a1d24" stroke-width="2.4"/><rect x="2" y="6" width="28" height="22" rx="4" fill="#f6f4ec" stroke="#1a1d24" stroke-width="2.4"/><rect x="2" y="21" width="28" height="7" fill="#cfd2cf"/><path d="M13 10 h6 v4 h4 v6 h-4 v4 h-6 v-4 h-4 v-6 h4Z" fill="#e2453c" stroke="#9c231d" stroke-width="1"/>')

static func grenade_texture() -> Texture2D:
	return svg("grenade", 20, 24, '<ellipse cx="9" cy="15" rx="8" ry="8.5" fill="#5f7a3c" stroke="#1a1d24" stroke-width="2"/><path d="M2 12 Q9 16 16 12 M2 18 Q9 22 16 18 M9 7 L9 23" fill="none" stroke="#374a20" stroke-width="1.4"/><rect x="6" y="3" width="7" height="5" fill="#9aa4ad" stroke="#1a1d24" stroke-width="1.4"/><path d="M12 4 Q18 4 17 13" fill="none" stroke="#c9d1d8" stroke-width="2.4"/><circle cx="6" cy="12" r="2" fill="#b9d58a"/>')

## Pickup and projectile sprite for each grenade type.
static func nade_texture(type: int) -> Texture2D:
	if type == Data.SMOKE:
		return svg("smokenade", 18, 26, '<rect x="2" y="7" width="14" height="17" rx="3" fill="#d6332b" stroke="#1a1d24" stroke-width="2"/><rect x="2" y="12" width="14" height="5" fill="#f4e9e2" stroke="#1a1d24" stroke-width="1"/><rect x="5" y="3" width="8" height="5" fill="#9aa4ad" stroke="#1a1d24" stroke-width="1.4"/><path d="M12 4 Q18 4 16 13" fill="none" stroke="#c9d1d8" stroke-width="2.2"/><path d="M5 9 L5 22" stroke="#ff8a7a" stroke-width="2"/>')
	if type == Data.HOLE:
		return svg("holenade", 24, 24, '<defs><radialGradient id="h"><stop offset="0" stop-color="#000"/><stop offset="0.6" stop-color="#2a0a4a"/><stop offset="1" stop-color="#a45cff"/></radialGradient></defs><circle cx="12" cy="13" r="9.5" fill="url(#h)" stroke="#1a1d24" stroke-width="2"/><ellipse cx="12" cy="13" rx="11.5" ry="3.6" fill="none" stroke="#e3c2ff" stroke-width="1.6" transform="rotate(-18 12 13)"/><rect x="9" y="1" width="6" height="4" fill="#9aa4ad" stroke="#1a1d24" stroke-width="1.2"/>')
	return grenade_texture()

static func _part(c: CanvasItem, base: Transform2D, offset: Vector2, rot: float, flip: float, tex: Texture2D, anchor: Vector2, modulate: Color) -> void:
	c.draw_set_transform_matrix(base * Transform2D(rot, Vector2(1, 1), 0.0, offset) * Transform2D(0.0, Vector2(flip, 1), 0.0, Vector2.ZERO))
	c.draw_texture_rect(tex, Rect2(-anchor, tex.get_size() / SS), false, modulate)

static func _limb(c: CanvasItem, a: Vector2, knee: Vector2, b: Vector2, color: Color, width: float) -> void:
	var points := PackedVector2Array([a, knee, b])
	c.draw_polyline(points, INK, width + 3.5, true)
	c.draw_circle(knee, (width + 3.5) * 0.5, INK)
	c.draw_polyline(points, color, width, true)
	c.draw_circle(knee, width * 0.5, color)

## pos is the centre of the soldier's collision box (feet at pos.y + 28).
static func soldier(c: CanvasItem, pos: Vector2, aim: Vector2, tint: Color, band: Color, weapon: int, helmet: int, walk: float, jet: bool, clock: float, size := 1.0, lean := 0.0, airborne := false, recoil := 0.0, flash := Color.WHITE) -> void:
	var f := 1.0 if aim.x >= 0.0 else -1.0
	var base := Transform2D(0.0, Vector2(size, size), 0.0, pos)
	var bob := absf(sin(walk)) * -2.0 if walk != 0.0 else sin(clock * 2.6 + pos.x * 0.02) * 0.9
	var trousers := tint.darkened(0.45).lerp(Color("#4b5236"), 0.5) * flash
	var sleeve := tint * flash
	if jet:
		c.draw_set_transform_matrix(base)
		var flick := 14.0 + absf(sin(clock * 37.0)) * 12.0
		var nozzle := Vector2(-f * 13, 10 + bob)
		c.draw_colored_polygon(PackedVector2Array([nozzle + Vector2(-7, 0), nozzle + Vector2(7, 0), nozzle + Vector2(0, flick)]), Color("#ff8a2a"))
		c.draw_colored_polygon(PackedVector2Array([nozzle + Vector2(-3.5, 0), nozzle + Vector2(3.5, 0), nozzle + Vector2(0, flick * 0.6)]), Color("#fff2a8"))
	_part(c, base, Vector2(-f * 13, -4 + bob), lean * 0.6, f, pack(), Vector2(10, 17), flash)
	# legs: stride on the ground, trail behind in the air
	for i in [0, 1]:
		var hip := Vector2(-5 + i * 10, 8 + bob)
		var foot := Vector2(-6 + i * 12, 23)
		if airborne:
			foot = Vector2(-6 + i * 12 - lean * 40.0 - f * 3, 19 + i * 3 + sin(clock * 5.0 + i) * 1.5)
		elif walk != 0.0:
			var phase: float = walk + i * PI
			foot = Vector2(sin(phase) * 10.0, 23 - maxf(0.0, cos(phase)) * 6.0)
		var knee := (hip + foot) * 0.5 + Vector2(f * 3.5, 0)
		c.draw_set_transform_matrix(base)
		_limb(c, hip, knee, foot, trousers.darkened(0.15 * (1 - i)), 6.0)
		_part(c, base, foot, 0.0, f, boot(), Vector2(7, 6), flash)
	_part(c, base, Vector2(0, -1 + bob), lean, f, torso(tint, band), Vector2(15, 14), flash)
	_part(c, base, Vector2(f * 1.5 + lean * 10.0, -21 + bob), clampf(aim.y * 0.22, -0.25, 0.25) * f, f, head(tint, band, helmet), Vector2(22, 27), flash)
	# gun and arms follow the aim
	var shoulder := Vector2(-f * 3, -7 + bob)
	var hold := shoulder + aim * (11.0 - recoil * 60.0) + Vector2(0, 3)
	var front := hold + aim * (6.0 if weapon == Data.PISTOL else 19.0)
	c.draw_set_transform_matrix(base)
	_limb(c, Vector2(f * 8, -8 + bob), Vector2(f * 8, 3 + bob), front, sleeve.darkened(0.25), 5.0)
	c.draw_set_transform_matrix(base * Transform2D(aim.angle(), Vector2(1, f), 0.0, hold))
	c.draw_texture_rect(gun_texture(weapon), Rect2(-14, -13, 60, 26), false, flash)
	c.draw_set_transform_matrix(base)
	_limb(c, shoulder + Vector2(-f * 4, 0), shoulder + Vector2(-f * 3, 11), hold, sleeve, 5.5)
	for hand in [hold, front]:
		c.draw_circle(hand, 4.8, INK)
		c.draw_circle(hand, 3.4, Color("#7a5538") * flash)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
