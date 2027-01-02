extends RefCounted
## Original cartoon art, written as small SVGs and rasterised at run time,
## so the project stays free of binary image assets.

const Data := preload("res://scripts/data.gd")
const Wardrobe := preload("res://scripts/wardrobe.gd")
const INK := Color("#1a1d24")
const SS := 3.0 # supersampling factor
const SKIN_BASE := 1000 # a weapon id plus this draws its equipped skin

static var _cache := {}
static var rot_extra := 0.0 # cut scenes tilt a soldier for dives and falls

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

## Laser sight: a black box with two bumps, a red dot and a red burst.
static func laser_icon() -> Texture2D:
	return svg("laser_icon", 100, 100, '<defs><radialGradient id="b"><stop offset="0" stop-color="#ff4a3a" stop-opacity="0.9"/><stop offset="1" stop-color="#ff1a10" stop-opacity="0"/></radialGradient></defs><circle cx="76" cy="58" r="22" fill="url(#b)"/><polygon points="76,30 80,50 98,44 84,58 98,72 80,66 76,86 72,66 54,72 68,58 54,44 72,50" fill="#ff3b2e" opacity="0.85"/><rect x="14" y="46" width="52" height="26" rx="5" fill="#15171c" stroke="#555a66" stroke-width="2"/><rect x="24" y="38" width="12" height="10" rx="3" fill="#15171c" stroke="#555a66" stroke-width="2"/><rect x="46" y="38" width="12" height="10" rx="3" fill="#15171c" stroke="#555a66" stroke-width="2"/><circle cx="66" cy="59" r="6" fill="#ff2a1a"/><circle cx="66" cy="59" r="2.5" fill="#fff"/>')

## Round lobby button icons: profile (ring and person) and add friend (person and circled plus).
static func icon_profile() -> Texture2D:
	return svg("icon_profile", 96, 96, '<circle cx="48" cy="48" r="38" fill="none" stroke="#f4f6fa" stroke-width="6"/><circle cx="48" cy="36" r="12" fill="#f4f6fa"/><path d="M24 70 Q24 52 48 52 Q72 52 72 70 Q60 78 48 78 Q36 78 24 70Z" fill="#f4f6fa"/>')

## Mailbox: an envelope with a seal.
static func icon_mail() -> Texture2D:
	return svg("icon_mail", 96, 96, '<rect x="12" y="24" width="72" height="50" rx="7" fill="#f4f6fa"/><path d="M12 30 L48 56 L84 30" fill="none" stroke="#11182b" stroke-width="5" stroke-linejoin="round"/><circle cx="48" cy="56" r="7" fill="#e8a33d" stroke="#11182b" stroke-width="3"/>')

static func icon_gift() -> Texture2D:
	return svg("icon_gift", 96, 96, '<rect x="14" y="40" width="68" height="44" rx="5" fill="#ff5f8a" stroke="#11182b" stroke-width="4"/><rect x="10" y="30" width="76" height="16" rx="5" fill="#ff86a8" stroke="#11182b" stroke-width="4"/><rect x="42" y="30" width="12" height="54" fill="#ffd23f" stroke="#11182b" stroke-width="3"/><path d="M48 30 Q30 6 24 20 Q22 30 48 30 Q74 30 72 20 Q66 6 48 30Z" fill="#ffd23f" stroke="#11182b" stroke-width="3.5" stroke-linejoin="round"/>')

static func icon_friends() -> Texture2D:
	return svg("icon_friends", 96, 96, '<circle cx="40" cy="30" r="14" fill="#f4f6fa"/><path d="M12 76 Q12 50 40 50 Q56 50 62 58 L62 76Z" fill="#f4f6fa"/><circle cx="70" cy="66" r="19" fill="#11182b" stroke="#f4f6fa" stroke-width="5"/><path d="M70 55 L70 77 M59 66 L81 66" stroke="#f4f6fa" stroke-width="6" stroke-linecap="round"/>')

static func _paint(body: String, tint: Color, band: Color) -> String:
	return body.replace("{c}", "#" + tint.to_html(false)).replace("{d}", "#" + tint.darkened(0.38).to_html(false)).replace("{l}", "#" + tint.lightened(0.35).to_html(false)).replace("{b}", "#" + band.to_html(false))

## The head is a 56x56 canvas with the neck anchor at (28, 37).
static func head(tint: Color, band: Color, look: Dictionary) -> Texture2D:
	var key := "head%d.%d.%d.%d.%d.%d.%d%s%s" % [look.hat, look.hair, look.hair_color, look.beard, look.glasses, look.mask, look.skin, tint.to_html(false), band.to_html(false)]
	if _cache.has(key):
		return _cache[key]
	var body := _paint('<g transform="translate(6 10)">' + Wardrobe.head_svg(look) + "</g>", tint, band)
	return svg(key, 56, 56, body.replace("{h}", "#" + Wardrobe.HAIR_COLORS[look.hair_color].to_html(false)).replace("{s}", "#" + Wardrobe.SKINS[look.skin].to_html(false)))

## The Arctic Blue beanie and ninja mask, drawn over any cat head (56 x 56).
static func _cat_bundle(id := 1) -> String:
	if id == 2: # the green hat: a green fedora with a gold band between the ears
		return '<g stroke="#1a1d24" stroke-width="2" stroke-linejoin="round"><path d="M9 17 Q28 22 47 16 L46 21 Q28 27 10 22Z" fill="#1d7a36"/><path d="M17 17 Q16 3 28 3 Q40 3 39 16 Q28 21 17 17Z" fill="#2fbf55"/><path d="M17 13 Q28 17 39 12" fill="none" stroke="#ffd23f" stroke-width="3"/></g>'
	return '<g stroke="#1a1d24" stroke-width="2" stroke-linejoin="round"><path d="M14 17 Q15 3 28 3 Q41 3 42 17Z" fill="#1e5fd6"/><path d="M12 15 Q28 8 44 15 L44 20 Q28 13 12 20Z" fill="#2a86ff"/><rect x="19" y="7" width="9" height="3.4" rx="1.2" transform="rotate(-12 23 9)" fill="#e6edf4" stroke-width="1.2"/><path d="M11 33 Q28 36 45 33 Q44 45 28 46 Q12 45 11 33Z" fill="#16181e"/><path d="M11 33 L2 37 M11 37 L3 45" fill="none" stroke-width="3"/></g><path d="M13 20 Q28 14 43 20" stroke="#4be3ff" stroke-width="1.6" fill="none"/><path d="M12.5 34.5 Q28 38 43.5 34.5" stroke="#37d6ff" stroke-width="1.3" fill="none"/>'

## Ava's head: an orange tabby with a pale ninja headband and a calm, half-lidded stare.
static func cat_head(bundle := 0) -> Texture2D:
	return svg("cathead" + ("_b%d" % bundle if bundle > 0 else ""), 56, 56, '<g stroke="#1a1d24" stroke-width="2" stroke-linejoin="round"><path d="M10 19 L11 2 L25 10Z" fill="#f08a24"/><path d="M13 15 L13.5 6.5 L21 11Z" fill="#f7b6a0" stroke="none"/><path d="M46 19 L45 2 L31 10Z" fill="#f08a24"/><path d="M43 15 L42.5 6.5 L35 11Z" fill="#f7b6a0" stroke="none"/><ellipse cx="28" cy="25" rx="19" ry="15" fill="#f08a24"/><ellipse cx="28" cy="32" rx="9" ry="6" fill="#fff1dc" stroke="none"/><path d="M23 10 L24 15 M28 9 L28 14.5 M33 10 L32 15" stroke="#c0601a" stroke-width="2" fill="none"/><path d="M9 18 L47 18 L47 24 L9 24Z" fill="#f4f0e6"/><path d="M9 19.5 L1 25 L4 28 L10 23" fill="#f4f0e6"/><ellipse cx="20" cy="28" rx="4.2" ry="3.2" fill="#ffd54a" stroke-width="1.4"/><ellipse cx="36" cy="28" rx="4.2" ry="3.2" fill="#ffd54a" stroke-width="1.4"/><rect x="19.3" y="25.4" width="1.5" height="5.2" fill="#1a1d24" stroke="none"/><rect x="35.3" y="25.4" width="1.5" height="5.2" fill="#1a1d24" stroke="none"/><path d="M14.5 25.8 L25 26.4 M31 26.4 L41.5 25.8" stroke-width="2.2" fill="none"/><path d="M26 32 L30 32 L28 34.2Z" fill="#ef8e8e" stroke-width="1.2"/><path d="M28 34.2 L28 36 M28 36 Q24.5 39 21.5 36 M28 36 Q31.5 39 34.5 36" fill="none" stroke-width="1.5"/></g><g stroke="#fff4dc" stroke-width="1.3" fill="none"><path d="M13 32 L1 30 M13 34 L2 36 M43 32 L55 30 M43 34 L54 36"/></g>' + (_cat_bundle(bundle) if bundle > 0 else ""))

## Gaba's head: a grey cat with an ice-blue band and pale blue eyes.
static func gaba_head(bundle := 0) -> Texture2D:
	return svg("gabahead" + ("_b%d" % bundle if bundle > 0 else ""), 56, 56, '<g stroke="#1a1d24" stroke-width="2" stroke-linejoin="round"><path d="M10 19 L11 2 L25 10Z" fill="#8f98a3"/><path d="M13 15 L13.5 6.5 L21 11Z" fill="#d9a5b3" stroke="none"/><path d="M46 19 L45 2 L31 10Z" fill="#8f98a3"/><path d="M43 15 L42.5 6.5 L35 11Z" fill="#d9a5b3" stroke="none"/><ellipse cx="28" cy="25" rx="19" ry="15" fill="#8f98a3"/><ellipse cx="28" cy="32" rx="9" ry="6" fill="#dfe5ea" stroke="none"/><path d="M23 10 L24 15 M28 9 L28 14.5 M33 10 L32 15" stroke="#586270" stroke-width="2" fill="none"/><path d="M9 18 L47 18 L47 24 L9 24Z" fill="#9fd8ff"/><path d="M9 19.5 L1 25 L4 28 L10 23" fill="#9fd8ff"/><ellipse cx="20" cy="28" rx="4.2" ry="3.2" fill="#6fd0ff" stroke-width="1.4"/><ellipse cx="36" cy="28" rx="4.2" ry="3.2" fill="#6fd0ff" stroke-width="1.4"/><rect x="19.3" y="25.4" width="1.5" height="5.2" fill="#1a1d24" stroke="none"/><rect x="35.3" y="25.4" width="1.5" height="5.2" fill="#1a1d24" stroke="none"/><path d="M14.5 25.8 L25 26.4 M31 26.4 L41.5 25.8" stroke-width="2.2" fill="none"/><path d="M26 32 L30 32 L28 34.2Z" fill="#ef8e8e" stroke-width="1.2"/><path d="M28 34.2 L28 36 M28 36 Q24.5 39 21.5 36 M28 36 Q31.5 39 34.5 36" fill="none" stroke-width="1.5"/></g><g stroke="#e8eef2" stroke-width="1.3" fill="none"><path d="M13 32 L1 30 M13 34 L2 36 M43 32 L55 30 M43 34 L54 36"/></g>' + (_cat_bundle(bundle) if bundle > 0 else ""))

## Rish's head: a white kitten with big ears tipped orange, a small orange patch and pale green eyes.
static func rish_head(bundle := 0) -> Texture2D:
	return svg("rishhead" + ("_b%d" % bundle if bundle > 0 else ""), 56, 56, '<g stroke="#1a1d24" stroke-width="2" stroke-linejoin="round"><path d="M8 21 L9 0 L26 10Z" fill="#fbf6ee"/><path d="M9.4 3.5 L10.4 11.5 L17 7.8Z" fill="#f2a45a" stroke="none"/><path d="M12.5 16 L12.8 7.5 L20.5 11.5Z" fill="#f7b6a0" stroke="none"/><path d="M48 21 L47 0 L30 10Z" fill="#fbf6ee"/><path d="M46.6 3.5 L45.6 11.5 L39 7.8Z" fill="#f2a45a" stroke="none"/><path d="M43.5 16 L43.2 7.5 L35.5 11.5Z" fill="#f7b6a0" stroke="none"/><ellipse cx="28" cy="26" rx="20" ry="15" fill="#fbf6ee"/><path d="M20 13 Q28 8 36 13 Q32 18 28 16 Q24 18 20 13Z" fill="#f2a45a" stroke="none"/><path d="M24.5 11.5 L25.5 15.5 M28 10.5 L28 15 M31.5 11.5 L30.5 15.5" stroke="#d9823a" stroke-width="1.6" fill="none"/><ellipse cx="28" cy="33" rx="9" ry="6" fill="#fffaf2" stroke="none"/><ellipse cx="20" cy="28" rx="4.4" ry="3.4" fill="#b9e6b2" stroke-width="1.4"/><ellipse cx="36" cy="28" rx="4.4" ry="3.4" fill="#b9e6b2" stroke-width="1.4"/><rect x="19.4" y="25.4" width="1.5" height="5.4" fill="#1a1d24" stroke="none"/><rect x="35.4" y="25.4" width="1.5" height="5.4" fill="#1a1d24" stroke="none"/><path d="M14.5 25.6 L25 26.4 M31 26.4 L41.5 25.6" stroke-width="2.2" fill="none"/><path d="M26 32 L30 32 L28 34.3Z" fill="#f08a9a" stroke-width="1.2"/><path d="M28 34.3 L28 36 M28 36 Q24.5 39 21.5 36 M28 36 Q31.5 39 34.5 36" fill="none" stroke-width="1.5"/></g><g stroke="#e9e2d4" stroke-width="1.3" fill="none"><path d="M13 32 L1 30 M13 34 L2 36 M43 32 L55 30 M43 34 L54 36"/></g>' + (_cat_bundle(bundle) if bundle > 0 else ""))

## The look dictionary a cat hero is drawn with (Ava orange, Rish white); other heroes keep their own look.
static func cat_look(look: Dictionary, hero: int) -> Dictionary:
	if hero == Data.SG: # white spiky hair, a black blindfold and a dark uniform
		var sg: Dictionary = look.duplicate()
		sg.hair = 2
		sg.hair_color = 5
		sg.hat = 3
		sg.beard = 0
		sg.glasses = 12
		sg.mask = 0
		sg.outfit = 14
		sg.color = 9
		sg.pants = 2
		sg.shoes = 1
		return sg
	if hero != Data.AVA and hero != Data.RISH and hero != Data.GABA:
		return look
	var cat: Dictionary = look.duplicate()
	cat.cat = true
	cat.skin = 6 if hero == Data.RISH else (7 if hero == Data.GABA else 5)
	cat.rish = hero == Data.RISH
	cat.gaba = hero == Data.GABA
	return cat

static func torso(tint: Color, band: Color, outfit := 0, skin := 1) -> Texture2D:
	var key := "torso%d.%d%s%s" % [outfit, skin, tint.to_html(false), band.to_html(false)]
	if _cache.has(key):
		return _cache[key]
	return svg(key, 30, 28, _paint(Wardrobe.torso_svg(outfit), tint, band).replace("{s}", "#" + Wardrobe.SKINS[skin].to_html(false)))

static func pack() -> Texture2D:
	return svg("pack", 20, 34, '<defs><linearGradient id="m" x1="0" x2="1"><stop offset="0" stop-color="#5b6672"/><stop offset="0.4" stop-color="#d5dee6"/><stop offset="1" stop-color="#4a535e"/></linearGradient></defs><rect x="2" y="3" width="9" height="24" rx="4.5" fill="url(#m)" stroke="#1a1d24" stroke-width="2"/><rect x="9" y="5" width="9" height="22" rx="4.5" fill="url(#m)" stroke="#1a1d24" stroke-width="2"/><rect x="2" y="12" width="16" height="4" fill="#d9573f" stroke="#1a1d24" stroke-width="1.2"/><path d="M4 27 L3 32 L10 32 L9 27Z M11 27 L10 32 L17 32 L16 27Z" fill="#39404a" stroke="#1a1d24" stroke-width="1.4"/>')

static func boot(style := 0, skin := 1) -> Texture2D:
	return svg("boot%d.%d" % [style, skin], 18, 13, Wardrobe.boot_svg(style).replace("{s}", "#" + Wardrobe.SKINS[skin].to_html(false)))

## Bare fist drawn pointing right, used by the punch button.
static func fist_icon() -> Texture2D:
	return svg("fist", 48, 48, '<g fill="#f4f6f8" stroke="#1a1d24" stroke-width="2.6" stroke-linejoin="round"><path d="M10 12 Q10 6 15 7 L19 8 L22 6 Q28 5 29 10 L33 11 Q38 13 37 20 L42 31 L30 42 L21 31 Q12 30 11 24Z"/><path d="M11 14 L24 17 M12 19 L23 22 M19 8 L24 12" fill="none"/></g>')

## Guns are 60x26 with the grip at (14, 13), pointing right.
static func gun_texture(w: int) -> Texture2D:
	return svg("gun%d" % w, 60, 26, gun_svg(w))

## The svg body of gun w (a 60x26 box). Skins recolour it (see skin_svg).
static func gun_svg(w: int) -> String:
	var defs := '<defs><linearGradient id="m" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#aab6c2"/><stop offset="0.45" stop-color="#5a6573"/><stop offset="1" stop-color="#2c333d"/></linearGradient><linearGradient id="w" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#c98a4b"/><stop offset="1" stop-color="#6e4322"/></linearGradient><linearGradient id="o" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#9bb45f"/><stop offset="1" stop-color="#475a2b"/></linearGradient></defs><g stroke="#1a1d24" stroke-width="1.8" stroke-linejoin="round">'
	var parts := [
		'<path d="M12 13 L19 13 L17 23 L11 22Z" fill="url(#w)"/><rect x="10" y="7" width="23" height="8" rx="2" fill="url(#m)"/><rect x="31" y="8.5" width="4" height="4" fill="#2c333d"/><path d="M14 9 L26 9" stroke="#e8f0f8" stroke-width="1"/>',
		'<path d="M1 9 L12 9 L12 15 L6 19 L1 18Z" fill="url(#w)"/><path d="M26 14 L33 14 L37 24 L30 25Z" fill="#2c333d"/><path d="M13 14 L18 14 L17 21 L12 20Z" fill="url(#w)"/><rect x="10" y="7" width="29" height="9" rx="2" fill="url(#m)"/><rect x="39" y="8" width="9" height="6" fill="url(#o)"/><rect x="47" y="9.5" width="9" height="3" fill="#2c333d"/><path d="M18 7 L19 3 L29 3 L30 7" fill="none"/>',
		'<path d="M0 8 L13 9 L13 15 L3 20 L0 18Z" fill="url(#w)"/><rect x="10" y="7" width="17" height="9" rx="2" fill="url(#m)"/><rect x="26" y="7" width="29" height="4.5" fill="url(#m)"/><rect x="26" y="12" width="25" height="3.5" fill="#39414c"/><rect x="29" y="11" width="14" height="7" rx="2" fill="url(#w)"/><path d="M32 12 L32 17 M36 12 L36 17 M40 12 L40 17" stroke-width="1"/>',
		'<path d="M0 9 L14 9 L14 16 L8 16 L2 21 L0 19Z" fill="url(#o)"/><rect x="12" y="9" width="23" height="7" rx="2" fill="url(#m)"/><rect x="34" y="10.5" width="24" height="3.4" fill="#4a535e"/><rect x="55" y="9.5" width="4" height="5.4" fill="#2c333d"/><path d="M20 16 L25 16 L24 22 L20 22Z" fill="#2c333d"/><rect x="16" y="2" width="21" height="6" rx="3" fill="#2f3742"/><circle cx="36" cy="5" r="2" fill="#8ee6ff" stroke-width="1"/>',
		'<path d="M17 15 L23 15 L22 24 L16 23Z" fill="url(#w)"/><rect x="4" y="5" width="45" height="12" rx="3" fill="url(#o)"/><path d="M2 3 L8 5 L8 17 L2 19Z" fill="#39414c"/><rect x="44" y="3" width="7" height="16" rx="2" fill="#39414c"/><path d="M51 6 Q60 11 51 16Z" fill="#e8613a"/><rect x="24" y="1" width="9" height="5" rx="1" fill="#2c333d"/><path d="M12 6 L12 16 M38 6 L38 16" stroke="#e8c14c" stroke-width="2.4"/>',
		# AWM: long bolt-action rifle with a big scope and a muzzle brake
		'<path d="M0 8 L13 9 L13 16 L7 17 L0 20Z" fill="#2f3a2a"/><rect x="11" y="8.5" width="26" height="7" rx="2" fill="#3f5a3a"/><rect x="35" y="10.4" width="21" height="3.2" fill="#4a535e"/><rect x="55" y="9" width="5" height="6" fill="#2c333d"/><path d="M21 15 L26 15 L25 23 L21 23Z" fill="#2c333d"/><rect x="14" y="1.5" width="24" height="6" rx="3" fill="#2f3742"/><circle cx="38" cy="4.5" r="3" fill="#8ee6ff" stroke-width="1"/><path d="M42 15 L47 21 M44 14 L50 21" stroke-width="1.6" fill="none"/><path d="M26 6 L26 8.5" stroke-width="1.6"/>',
		# flamethrower: tank, hose and a nozzle with a pilot flame
		'<path d="M10 14 L17 14 L16 23 L10 22Z" fill="url(#w)"/><rect x="2" y="3" width="17" height="11" rx="5" fill="#c4322b"/><rect x="4" y="5" width="4" height="7" rx="2" fill="#ff9d94" stroke-width="0"/><rect x="18" y="9" width="24" height="7" rx="2" fill="url(#m)"/><rect x="41" y="7.5" width="12" height="10" rx="3" fill="#39414c"/><rect x="52" y="9" width="5" height="7" fill="#2c333d"/><path d="M57 12.5 Q60 8 59 5 Q61 10 60 13Z" fill="#ffb03a" stroke-width="0.8"/><path d="M10 7 Q10 -1 20 2 Q30 4 30 10" fill="none" stroke-width="2.2"/>',
		# laser rifle: sleek body, glowing red lens and a power cell
		'<path d="M3 9 L12 9 L12 16 L6 18 L3 17Z" fill="#3a4a62"/><path d="M14 15 L19 15 L18 23 L13 22Z" fill="#2c333d"/><rect x="10" y="6.5" width="30" height="9.5" rx="4" fill="#d9e4f2"/><rect x="38" y="9" width="16" height="5" rx="2" fill="#4a5a76"/><rect x="53" y="8" width="5" height="7" rx="2" fill="#ff3d6a"/><rect x="16" y="9" width="14" height="3.5" rx="1.7" fill="#ff3d6a" stroke-width="0"/><rect x="21" y="1.5" width="12" height="5" rx="2" fill="#2f3742"/><circle cx="33" cy="4" r="2" fill="#ff8aa6" stroke-width="1"/>',
		# ARC GUN: a coil gun with a glowing blue core
		'<path d="M12 14 L18 14 L17 23 L11 22Z" fill="url(#w)"/><rect x="6" y="6" width="30" height="10" rx="4" fill="#3a4a62"/><rect x="35" y="8" width="19" height="6" rx="2" fill="#4a5a76"/><path d="M38 6 L38 16 M43 6 L43 16 M48 6 L48 16" stroke="#7fe8ff" stroke-width="2"/><circle cx="53" cy="11" r="4" fill="#bff4ff"/><path d="M10 11 L14 8 L17 13 L21 8 L25 12" stroke="#7fe8ff" stroke-width="1.6" fill="none"/>',
		# MINIGUN: six barrels, a big feed box
		'<path d="M10 14 L17 14 L16 23 L10 22Z" fill="url(#w)"/><rect x="4" y="9" width="16" height="12" rx="2" fill="url(#o)"/><rect x="10" y="5" width="20" height="10" rx="3" fill="url(#m)"/><rect x="29" y="5" width="26" height="3.2" fill="#4a535e"/><rect x="29" y="9" width="28" height="3.2" fill="#39414c"/><rect x="29" y="13" width="26" height="3.2" fill="#4a535e"/><rect x="53" y="4" width="5" height="14" rx="1" fill="#2c333d"/><path d="M20 12 L40 12" stroke="#e8c14c" stroke-width="1.2"/>',
		# SPAS-12: black combat shotgun with a pistol grip and a folded stock
		'<path d="M1 9 L10 8 L10 15 L1 17Z" fill="#2c333d"/><path d="M14 15 L20 15 L19 23 L13 22Z" fill="#2c333d"/><rect x="9" y="6.5" width="22" height="9" rx="2" fill="url(#m)"/><rect x="30" y="6.5" width="26" height="4.5" fill="#39414c"/><rect x="30" y="12" width="22" height="3.5" fill="#2c333d"/><rect x="32" y="11" width="14" height="6" rx="2" fill="#4a535e"/><rect x="55" y="6" width="3" height="6" fill="#1a1d24"/>',
		# UZI: short boxy submachine gun with a long magazine
		'<path d="M10 14 L17 14 L16 22 L10 21Z" fill="#2c333d"/><path d="M24 15 L30 15 L29 27 L23 27Z" fill="#2c333d"/><rect x="8" y="6" width="28" height="9" rx="2" fill="url(#m)"/><rect x="35" y="8" width="10" height="4" fill="#2c333d"/><path d="M12 8.5 L30 8.5" stroke="#e8f0f8" stroke-width="1"/><path d="M8 7 L2 9 L2 12 L8 13" fill="#4a535e"/>',
		# MP5: submachine gun with a curved magazine and a handguard
		'<path d="M0 8 L9 8 L9 15 L2 16Z" fill="#2c333d"/><path d="M12 15 L18 15 L17 23 L11 22Z" fill="#2c333d"/><path d="M24 15 L30 15 L32 25 L26 26Z" fill="#2c333d"/><rect x="8" y="6" width="26" height="9" rx="2" fill="url(#m)"/><rect x="33" y="7" width="15" height="7.5" rx="2" fill="#39414c"/><rect x="47" y="9" width="9" height="3.4" fill="#2c333d"/><circle cx="55" cy="10.7" r="2" fill="#1a1d24"/>',
		# DESERT EAGLE: a big chrome pistol
		'<path d="M12 13 L19 13 L17 23 L11 22Z" fill="url(#w)"/><rect x="9" y="6" width="30" height="9" rx="2" fill="#c9d3dc"/><rect x="36" y="8" width="8" height="5.5" fill="#8fa0b0"/><path d="M13 8 L33 8" stroke="#ffffff" stroke-width="1.4"/><path d="M26 6 L26 15" stroke="#6b7a89" stroke-width="1.2"/><rect x="43" y="9.5" width="3" height="3" fill="#2c333d"/>',
		# AK-47: wooden stock and handguard, curved magazine, gas tube
		'<path d="M0 8 L11 9 L11 16 L5 17 L0 21Z" fill="url(#w)"/><path d="M15 15 L20 15 L19 23 L14 22Z" fill="url(#w)"/><path d="M24 15 L31 15 Q35 20 32 25 L27 24 Q27 19 24 15Z" fill="#39414c"/><rect x="10" y="7" width="22" height="8" rx="1.5" fill="url(#m)"/><rect x="31" y="9" width="14" height="6" rx="1.5" fill="url(#w)"/><rect x="31" y="6" width="17" height="2.6" fill="#4a535e"/><rect x="44" y="9.8" width="14" height="2.8" fill="#4a535e"/><path d="M55 6.5 L55 10" stroke-width="1.6"/><path d="M14 9 L28 9" stroke="#e8f0f8" stroke-width="1"/>',
		# P90: bullpup with a thumbhole grip, a see-through magazine on top and a red-dot sight
		'<rect x="2" y="7" width="43" height="11" rx="5" fill="#39414c"/><rect x="7" y="2.6" width="31" height="4.6" rx="2" fill="#7b8794"/><rect x="14" y="0.6" width="9" height="3" rx="1" fill="#2c333d"/><circle cx="19" cy="2" r="1" fill="#ff4a4a" stroke-width="0"/><ellipse cx="25" cy="14" rx="6" ry="3.2" fill="#1a1d24" stroke-width="0"/><path d="M20 18 L31 18 L29 23 L22 23Z" fill="#2c333d"/><rect x="44" y="9.6" width="13" height="3.4" fill="#2c333d"/><rect x="54" y="8.6" width="4" height="5.4" fill="#1a1d24"/>',
		# MP40: skeleton stock, long straight magazine, perforated barrel jacket
		'<path d="M9 8 L1 5.5 L1 17 L9 14" fill="none" stroke-width="1.8"/><rect x="8" y="7" width="20" height="8" rx="1.5" fill="url(#m)"/><path d="M12 15 L17 15 L16 22 L11 21Z" fill="#2c333d"/><rect x="22" y="15" width="5" height="10.5" fill="#2c333d"/><rect x="27" y="8" width="27" height="5.6" fill="#4a535e"/><path d="M31 9.2 L31 12.4 M35 9.2 L35 12.4 M39 9.2 L39 12.4 M43 9.2 L43 12.4" stroke="#1a1d24" stroke-width="1.2"/><rect x="53" y="9" width="5" height="3.6" fill="#2c333d"/><path d="M52 6 L52 9" stroke-width="1.6"/>',
		# M1887: lever-action shotgun, long wood stock, two stacked barrels and a lever loop
		'<path d="M0 8 L11 8.5 L11 16 L5 17 L0 20Z" fill="url(#w)"/><rect x="10" y="7" width="20" height="9" rx="2" fill="url(#m)"/><rect x="29" y="7" width="29" height="3.6" fill="#4a535e"/><rect x="29" y="11.2" width="26" height="3.6" fill="#39414c"/><rect x="31" y="14.5" width="16" height="5" rx="2" fill="url(#w)"/><path d="M17 16 Q19 24 26 20 L24 16" fill="none" stroke-width="1.8"/><rect x="56" y="6.5" width="3" height="5" fill="#1a1d24"/>',
	]
	return defs + parts[w] + "</g>"

## Winterland pistol: an icy pistol with frost, a snowflake and icicles. Same 60x26 box as the other guns.
const WINTER_PISTOL := '<defs><linearGradient id="i" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f6fdff"/><stop offset="0.5" stop-color="#a8dcf5"/><stop offset="1" stop-color="#4e92c8"/></linearGradient><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#e9f7ff"/><stop offset="1" stop-color="#6fb0dc"/></linearGradient></defs><g stroke="#1a1d24" stroke-width="1.8" stroke-linejoin="round"><path d="M12 13 L19 13 L17 23 L11 22Z" fill="url(#g)"/><path d="M13 16.5 L18 16.5 M12.6 19 L17 19" stroke="#3c82bd" stroke-width="1"/><path d="M29 15 L30.2 20 L31.4 15Z M32.6 15 L33.4 18.5 L34.2 15Z M25.6 15 L26.4 18 L27.2 15Z" fill="#e6f8ff" stroke-width="0.9"/><rect x="10" y="7" width="23" height="8" rx="2" fill="url(#i)"/><rect x="31" y="8.5" width="4" height="4" fill="#2f6d9f"/><path d="M12 12.6 L31 12.6" stroke="#3b86c4" stroke-width="1.2"/><g stroke="#2d7fc0" stroke-width="0.9" fill="none"><path d="M21 8.4 L21 12.2 M19.2 9.3 L22.8 11.3 M19.2 11.3 L22.8 9.3"/></g><path d="M14 8.6 L18 8.6" stroke="#ffffff" stroke-width="1.1"/><path d="M26 8.6 L30 8.6" stroke="#ffffff" stroke-width="0.8"/></g><g fill="#ffffff" stroke="none"><circle cx="35" cy="6" r="1"/><circle cx="9" cy="9" r="0.8"/><circle cx="24" cy="5.5" r="0.7"/></g>'

## Winterland AK-47: the same rifle shape in glittering ice.
const WINTER_AK := '<defs><linearGradient id="i" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f6fdff"/><stop offset="0.5" stop-color="#a8dcf5"/><stop offset="1" stop-color="#4e92c8"/></linearGradient><linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#e9f7ff"/><stop offset="1" stop-color="#6fb0dc"/></linearGradient></defs><g stroke="#1a1d24" stroke-width="1.8" stroke-linejoin="round"><path d="M0 8 L11 9 L11 16 L5 17 L0 21Z" fill="url(#g)"/><path d="M15 15 L20 15 L19 23 L14 22Z" fill="url(#g)"/><path d="M24 15 L31 15 Q35 20 32 25 L27 24 Q27 19 24 15Z" fill="#3c82bd"/><rect x="10" y="7" width="22" height="8" rx="1.5" fill="url(#i)"/><rect x="31" y="9" width="14" height="6" rx="1.5" fill="url(#g)"/><rect x="31" y="6" width="17" height="2.6" fill="#8cc3e6"/><rect x="44" y="9.8" width="14" height="2.8" fill="#9ccfee"/><path d="M55 6.5 L55 10" stroke-width="1.6"/><path d="M14 9 L28 9" stroke="#ffffff" stroke-width="1"/></g><path d="M34 15 L35 19.5 L36 15Z M38 15 L38.8 18.5 L39.6 15Z M42 15 L42.8 19 L43.6 15Z" fill="#e6f8ff" stroke="#1a1d24" stroke-width="0.8"/><g fill="#ffffff"><circle cx="48" cy="5" r="1"/><circle cx="4" cy="7" r="0.8"/><circle cx="24" cy="5" r="0.7"/></g>'
## Legendary Inferno MP5: charred black steel with molten gold cracks. Its flames are drawn live by mp5_flames().
const INFERNO_MP5 := '<defs><linearGradient id="f" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff2a8"/><stop offset="0.5" stop-color="#ffb81f"/><stop offset="1" stop-color="#d9480f"/></linearGradient><linearGradient id="k" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#5b4a3a"/><stop offset="1" stop-color="#16110d"/></linearGradient></defs><g stroke="#140c06" stroke-width="1.8" stroke-linejoin="round"><path d="M0 8 L9 8 L9 15 L2 16Z" fill="url(#k)"/><path d="M12 15 L18 15 L17 23 L11 22Z" fill="url(#f)"/><path d="M24 15 L30 15 L32 25 L26 26Z" fill="url(#k)"/><rect x="8" y="6" width="26" height="9" rx="2" fill="url(#k)"/><rect x="33" y="7" width="15" height="7.5" rx="2" fill="url(#f)"/><rect x="47" y="9" width="9" height="3.4" fill="#2a1a0c"/><circle cx="55" cy="10.7" r="2" fill="#ffcf40"/></g><path d="M11 9 L17 11 L21 8 L27 12 L31 9" stroke="#ffd23f" stroke-width="1.2" fill="none" stroke-linecap="round"/><path d="M36 9.5 L46 9.5 M36 12 L46 12" stroke="#fff6c8" stroke-width="0.8"/>'
const SKIN_ART := {0: WINTER_PISTOL, 14: WINTER_AK, 12: INFERNO_MP5}

## One curved flame tongue rising from `at`: w = half width at the root, h = height, bend = sideways lean at the tip.
## Teardrop width profile: round at the root, a thin licking tip.
static func _flame_w(t: float) -> float:
	return pow(sin(PI * pow(t, 0.55)), 0.85) * (1.0 - 0.25 * t)

static func tongue(c: CanvasItem, at: Vector2, w: float, h: float, bend: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var n := 9
	for i in range(n + 1):
		var t := float(i) / n
		pts.append(at + Vector2(-w * _flame_w(t) + bend * t * t * (1.0 + 0.5 * sin(t * 5.0)), -h * t))
	for i in range(n - 1, 0, -1):
		var t := float(i) / n
		pts.append(at + Vector2(w * _flame_w(t) + bend * t * t * (1.0 + 0.5 * sin(t * 5.0)), -h * t))
	c.draw_colored_polygon(pts, col)

## A hot blue flame hugging a soldier (local space, feet at y = 28, head top at y = -30).
static func blue_flame(c: CanvasItem, clock: float) -> void:
	var cols := [Color(0.05, 0.25, 0.95, 0.55), Color(0.2, 0.62, 1.0, 0.7), Color(0.65, 0.95, 1.0, 0.85), Color(0.95, 1.0, 1.0, 0.9)]
	var spots := [Vector2(-19, 24), Vector2(-10, 27), Vector2(0, 28), Vector2(10, 27), Vector2(19, 24), Vector2(-20, 8), Vector2(20, 8), Vector2(-18, -8), Vector2(18, -8), Vector2(-10, -24), Vector2(0, -28), Vector2(10, -24)]
	for i in range(spots.size()):
		var sp: Vector2 = spots[i]
		var fl := 0.5 + 0.5 * sin(clock * (8.0 + (i % 4) * 2.1) + i * 1.7)
		var fl2 := sin(clock * (4.5 + (i % 3) * 1.6) + i * 0.9)
		var tall := (30.0 if sp.y > 20.0 else 22.0) * (0.7 + 0.6 * fl)
		var side := signf(sp.x) * (3.0 + 3.0 * fl) + fl2 * 3.0
		for layer in range(4):
			tongue(c, sp, 7.5 - layer * 1.6, tall * (1.0 - layer * 0.2), side * (1.0 - layer * 0.15), cols[layer])
	for i in range(10): # blue embers drifting up
		var life := fposmod(clock * (0.7 + (i % 4) * 0.25) + i * 0.31, 1.0)
		var ex := -18.0 + float(i) * 4.0 + sin(clock * 2.5 + i * 2.0) * 5.0
		c.draw_circle(Vector2(ex, 24.0 - life * 62.0), 1.5 * (1.0 - life) + 0.4, Color(0.6, 0.95, 1.0, 1.0 - life))

## Yellow flame licking along the gun, in the gun's own coordinates (the gun is the box x -14..46, y -13..13).
## Layered teardrops that flicker, a hot core, rising embers and a muzzle glow, like a real fire.
static func mp5_flames(c: CanvasItem, clock: float, k := 1.0) -> void:
	c.draw_texture_rect(puff(), Rect2(-24, -36, 100, 72), false, Color(1.0, 0.55, 0.08, 0.26 + 0.1 * sin(clock * 9.0)))
	c.draw_texture_rect(puff(), Rect2(38, -18, 40, 36), false, Color(1.0, 0.85, 0.3, 0.45 + 0.15 * sin(clock * 13.0)))
	var cols := [Color(0.9, 0.2, 0.02, 0.6), Color(1.0, 0.5, 0.06, 0.75), Color(1.0, 0.8, 0.2, 0.88), Color(1.0, 0.98, 0.75, 0.92)]
	for i in range(9):
		var x := -4.0 + float(i) * 6.0
		var fl := 0.5 + 0.5 * sin(clock * (9.0 + (i % 4) * 2.3) + i * 1.9)
		var fl2 := sin(clock * (5.0 + (i % 3) * 2.1) + i * 0.7)
		var hgt := (11.0 + 14.0 * fl) * (1.25 if i % 3 == 0 else 1.0)
		for layer in range(4):
			tongue(c, Vector2(x, -7.0), (6.0 - layer * 1.3), hgt * (1.0 - layer * 0.2), (3.0 + 3.0 * fl) * fl2 * (1.0 - layer * 0.15), cols[layer])
	for i in range(12): # embers
		var life := fposmod(clock * (0.9 + (i % 3) * 0.3) + i * 0.37, 1.0)
		var ex := -6.0 + float(i) * 4.6 + sin(clock * 3.0 + i * 2.0) * 4.0
		c.draw_circle(Vector2(ex, -14.0 - life * 30.0), 1.3 * (1.0 - life) + 0.3, Color(1.0, 0.8, 0.25, 1.0 - life))
	# the muzzle breathes a little fire forward
	var m := 0.5 + 0.5 * sin(clock * 15.0)
	c.draw_colored_polygon(PackedVector2Array([Vector2(46, 2), Vector2(50 + 8.0 * m, -3), Vector2(60 + 6.0 * m, 0), Vector2(50 + 8.0 * m, 3), Vector2(46, 6)]), Color(1.0, 0.7, 0.1, 0.75))
	c.draw_colored_polygon(PackedVector2Array([Vector2(47, 2.5), Vector2(52 + 5.0 * m, 0), Vector2(47, 5.5)]), Color(1.0, 0.96, 0.7, 0.9))


## Skin colour variants (the "v" of a skin in Data.SKINS): 0 is the Winterland art, 1 is gold, 2 is jungle.
## Crimson Frost, the day-5 login skin: red stock and magazine, blue body, a winged star on the receiver.
const CRIMSON_COLORS := {"#aab6c2": "#8fbcff", "#5a6573": "#2f6fe0", "#2c333d": "#0d1f4d", "#c98a4b": "#ff7a7a", "#6e4322": "#a01626", "#9bb45f": "#6aa8ff", "#475a2b": "#1d4fa8"}
const CRIMSON_EXTRA := '<path d="M26 14 L33 14 L37 24 L30 25Z" fill="#d2283a"/><path d="M10 8 L22 7.5 L19 16 L10 16Z" fill="#e0303f" fill-opacity="0.85" stroke="none"/><path d="M24 8.4 L25.1 10.6 L27.5 10.9 L25.7 12.5 L26.2 14.9 L24 13.7 L21.8 14.9 L22.3 12.5 L20.5 10.9 L22.9 10.6Z" fill="#ffffff" stroke="none"/><path d="M19.5 11 L15 10 M19.5 12.6 L15.5 13 M28.5 11 L33 10 M28.5 12.6 L32.5 13" stroke="#ffffff" stroke-width="1" fill="none"/><rect x="31" y="12.2" width="2" height="1" fill="#37d6ff" stroke="none"/><rect x="34" y="12.2" width="2" height="1" fill="#37d6ff" stroke="none"/></g>'

const RECOLOR := {
	1: {"#aab6c2": "#fff0a0", "#5a6573": "#f2c230", "#2c333d": "#6e4a00", "#c98a4b": "#ffe27a", "#6e4322": "#b8860b", "#39414c": "#c99410", "#9bb45f": "#ffd84d", "#475a2b": "#c58a00", "#7b8794": "#ffe680", "#4a535e": "#d9a514"},
	3: {"#c9d3dc": "#b6ff3a", "#8fa0b0": "#5fd400", "#6b7a89": "#2a8a00", "#2c333d": "#0d2a00", "#c98a4b": "#39ff14", "#6e4322": "#0a6a00"},
	2: {"#aab6c2": "#6fb868", "#5a6573": "#2f6a31", "#2c333d": "#0b0e0b", "#c98a4b": "#3f7d3c", "#6e4322": "#16301a", "#39414c": "#1a1e1a", "#9bb45f": "#4a8a3a", "#475a2b": "#1d3a1d", "#7b8794": "#35783a", "#4a535e": "#202620"},
}

## A little dancing figure with music notes (the DANCE emote). at = the middle of the picture.
static func dancer(c: CanvasItem, at: Vector2, t: float, a := 1.0, k := 1.0) -> void:
	var ink := Color(0.1, 0.1, 0.15, a)
	var skin := Color(0.95, 0.76, 0.55, a)
	var beat := sin(t * 9.0)
	var hip := at + Vector2(sin(t * 4.5) * 5.0 * k, 8.0 * k - absf(beat) * 5.0 * k)
	var chest := hip + Vector2(sin(t * 4.5 + 1.0) * 3.0 * k, -15.0 * k)
	var head := chest + Vector2(0, -9.0 * k)
	var limbs: Array = [
		[chest, chest + Vector2(-13.0 * k, -5.0 * k + beat * 9.0 * k)],
		[chest, chest + Vector2(13.0 * k, -5.0 * k - beat * 9.0 * k)],
		[hip, hip + Vector2(-8.0 * k + beat * 5.0 * k, 15.0 * k)],
		[hip, hip + Vector2(8.0 * k + beat * 5.0 * k, 15.0 * k)],
		[hip, chest],
	]
	for l: Array in limbs:
		c.draw_line(l[0], l[1], ink, 5.0 * k)
	for l: Array in limbs:
		c.draw_line(l[0], l[1], Color("#ffd23f", a), 3.0 * k)
	c.draw_circle(head, 7.5 * k, ink)
	c.draw_circle(head, 6.0 * k, skin)
	c.draw_circle(head + Vector2(-2.0 * k, -1.0 * k), 0.9 * k, ink)
	c.draw_circle(head + Vector2(2.0 * k, -1.0 * k), 0.9 * k, ink)
	for i in range(3): # music notes drifting up
		var life := fposmod(t * 0.9 + i * 0.33, 1.0)
		var np := at + Vector2((-26.0 + i * 26.0) * k + sin(life * 6.0) * 4.0 * k, (-8.0 - life * 18.0) * k)
		var nc := Color(0.15, 0.2, 0.5, a * (1.0 - life))
		c.draw_circle(np, 3.0 * k, nc)
		c.draw_line(np + Vector2(2.6 * k, 0), np + Vector2(2.6 * k, -10.0 * k), nc, 1.6 * k)
		c.draw_line(np + Vector2(2.6 * k, -10.0 * k), np + Vector2(7.0 * k, -7.0 * k), nc, 1.6 * k)

## The Ice AWM: the same long rifle in glittering ice with frost and icicles.
const ICE_AWM_COLORS := {"#2f3a2a": "#6fb4de", "#3f5a3a": "#bfe6fa", "#4a535e": "#8fd0f2", "#2c333d": "#2e6a96", "#2f3742": "#3f86b8", "#8ee6ff": "#ffffff"}
const ICE_AWM_EXTRA := '<g fill="none" stroke="#ffffff" stroke-width="0.9" stroke-linecap="round"><path d="M14 11 L34 11 M18 9.6 L30 9.6"/><path d="M45 3 L45 8 M42.5 5.5 L47.5 5.5 M43.2 3.7 L46.8 7.3 M46.8 3.7 L43.2 7.3"/></g><path d="M38 16 L39.5 21 L41 16Z M47 14 L48.2 18 L49.4 14Z M3 17 L4.4 21 L5.8 17Z" fill="#e8f8ff" stroke="#3f86b8" stroke-width="0.6"/>'

static func skin_svg(w: int, v := 0) -> String:
	if w == Data.AWM and v == 0:
		var ice := gun_svg(w)
		for k: String in ICE_AWM_COLORS:
			ice = ice.replace(k, ICE_AWM_COLORS[k])
		return ice.substr(0, ice.length() - 4) + "</g>" + ICE_AWM_EXTRA
	if w == Data.ASSAULT and v == 4:
		var cf := gun_svg(w)
		for k: String in CRIMSON_COLORS:
			cf = cf.replace(k, CRIMSON_COLORS[k])
		return cf.substr(0, cf.length() - 4) + CRIMSON_EXTRA
	if v > 0 and RECOLOR.has(v):
		var out := gun_svg(w)
		for k: String in RECOLOR[v]:
			out = out.replace(k, RECOLOR[v][k])
		return out
	return SKIN_ART.get(w, WINTER_PISTOL)

static func skin_texture(w: int, v := 0) -> Texture2D:
	return svg("skin_v%d_%d" % [v, w], 60, 26, skin_svg(w, v))

## A big crisp copy of a skinned gun for the skin screen and the store.
static func skin_big(w := 0, v := 0) -> Texture2D:
	var key := "skin_big_v%d_%d" % [v, w]
	if not _cache.has(key):
		var img := Image.new()
		img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="480" height="208" viewBox="0 0 60 26">%s</svg>' % skin_svg(w, v), 1.0)
		img.generate_mipmaps()
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]

## Melee weapons, drawn pointing right with the grip at the left end.
static func melee_texture(index: int) -> Texture2D:
	var bodies := [
		"",
		'<g stroke="#1a1d24" stroke-width="2" stroke-linejoin="round"><path d="M0 7 L18 6 L50 2.5 Q62 6 50 9.5 L18 8Z" fill="#c98a4b"/><rect x="0" y="5.5" width="14" height="3.6" rx="1.5" fill="#3b2a1d"/><path d="M30 4 L30 8 M38 3.4 L38 8.6" stroke="#8a5a2e" stroke-width="1.2"/></g>',
		'<g stroke="#1a1d24" stroke-width="2" stroke-linejoin="round"><rect x="0" y="5" width="12" height="4" rx="1.5" fill="#5a3b24"/><rect x="11" y="1.5" width="4" height="11" rx="1.5" fill="#d9a441"/><path d="M15 4.5 L56 5.2 L62 7 L56 8.8 L15 9.5Z" fill="#dfe8f2"/><path d="M17 7 L56 7" stroke="#9fb3c8" stroke-width="1.3"/></g>',
		'<g stroke="#1a1d24" stroke-width="2" stroke-linejoin="round"><rect x="0" y="5.2" width="15" height="3.8" rx="1.5" fill="#a82a35"/><path d="M3 5.4 L5 9 M7 5.4 L9 9 M11 5.4 L13 9" stroke="#f2d7d9" stroke-width="1"/><ellipse cx="16.5" cy="7" rx="2" ry="4.6" fill="#d9a441"/><path d="M18 5.8 L58 3.2 Q66 3.6 64 5.6 L58 8.2 L18 8.6Z" fill="#eef4fb"/><path d="M20 7.2 L60 4.8" stroke="#8fb0cc" stroke-width="1.1" fill="none"/></g>',
	]
	return svg("melee%d" % index, 68, 14, bodies[clampi(index, 1, 3)])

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
	if type == Data.SENSOR:
		return svg("sensornade", 26, 20, '<path d="M2 15 Q13 5 24 15 L24 18 L2 18Z" fill="#5a6573" stroke="#1a1d24" stroke-width="2" stroke-linejoin="round"/><rect x="9" y="3" width="8" height="6" rx="3" fill="#2c333d" stroke="#1a1d24" stroke-width="1.6"/><circle cx="13" cy="6" r="2" fill="#ff3d3d"/><path d="M5 15 L21 15" stroke="#ffd34a" stroke-width="2"/>')
	if type == Data.WEB:
		return svg("webnade", 24, 24, '<circle cx="12" cy="13" r="9.5" fill="#e8ecf2" stroke="#1a1d24" stroke-width="2"/><path d="M12 4 L12 22 M3 13 L21 13 M5.5 6.5 L18.5 19.5 M18.5 6.5 L5.5 19.5" stroke="#6b7685" stroke-width="1.2"/><circle cx="12" cy="13" r="3.6" fill="none" stroke="#6b7685" stroke-width="1.2"/><circle cx="12" cy="13" r="7" fill="none" stroke="#6b7685" stroke-width="1.2"/><rect x="9" y="1" width="6" height="4" fill="#9aa4ad" stroke="#1a1d24" stroke-width="1.2"/>')
	if type == Data.SPIDER:
		return svg("spidernade", 26, 22, '<g stroke="#1a1d24" stroke-width="2" fill="none" stroke-linecap="round"><path d="M13 11 L3 4 L1 10 M13 11 L3 12 L2 18 M13 11 L23 4 L25 10 M13 11 L23 12 L24 18"/></g><ellipse cx="13" cy="12" rx="6.5" ry="6" fill="#3b2a52" stroke="#1a1d24" stroke-width="2"/><circle cx="10.5" cy="10" r="1.6" fill="#ff5a5a"/><circle cx="15.5" cy="10" r="1.6" fill="#ff5a5a"/><path d="M10 14 L16 14" stroke="#b78cff" stroke-width="1.6"/>')
	if type == Data.ICE:
		return svg("icenade", 24, 26, '<path d="M5 24 L2 10 L8 3 L16 3 L22 10 L19 24Z" fill="#aee6ff" stroke="#1a1d24" stroke-width="2" stroke-linejoin="round"/><path d="M8 5 L7 20 M14 5 L16 18" stroke="#ffffff" stroke-width="2"/><path d="M5 12 L19 12" stroke="#5aaee0" stroke-width="1.4"/>')
	return grenade_texture()

## An ice wall of the given pixel size.
static func ice_wall(w: float, h: float, damage: float) -> Texture2D:
	var cracks := '' if damage < 0.34 else '<path d="M%d 6 L%d 30 L%d 42" stroke="#2a6a96" stroke-width="2" fill="none"/>' % [w * 0.3, w * 0.5, w * 0.35]
	if damage > 0.67:
		cracks += '<path d="M%d %d L%d %d L%d %d M%d 8 L%d 50" stroke="#2a6a96" stroke-width="2" fill="none"/>' % [w * 0.8, h * 0.4, w * 0.4, h * 0.6, w * 0.7, h * 0.8, w * 0.6, w * 0.2]
	return svg("icewall%d_%d_%d" % [w, h, int(damage * 3.0)], w, h, '<rect x="1.5" y="1.5" width="%s" height="%s" rx="5" fill="#bdeaff" stroke="#1a1d24" stroke-width="3"/><rect x="5" y="5" width="%s" height="%s" rx="3" fill="#e4f7ff" fill-opacity="0.55"/><path d="M6 %d L%d 6 M6 %d L%d 6" stroke="#ffffff" stroke-width="3" fill="none" stroke-linecap="round"/>%s' % [w - 3, h - 3, w - 10, h - 10, h * 0.35, w * 0.75, h * 0.7, w * 0.75, cracks])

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
## A weapon of -1 leaves the hands empty, so the wardrobe can show clothes.
static func soldier(c: CanvasItem, pos: Vector2, aim: Vector2, tint: Color, band: Color, weapon: int, look: Dictionary, walk: float, jet: bool, clock: float, size := 1.0, lean := 0.0, airborne := false, recoil := 0.0, flash := Color.WHITE, punch := 0.0, punch_dir := Vector2.RIGHT, dual := false, hands := PackedVector2Array()) -> void:
	var f := 1.0 if aim.x >= 0.0 else -1.0
	var base := Transform2D(rot_extra, Vector2(size, size), 0.0, pos)
	var bundled := int(look.get("bundle", 0))
	if bundled == 2: # the green hat bundle: a soft green shimmer
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		c.draw_texture_rect(puff(), Rect2(pos + Vector2(-40, -54) * size, Vector2(80, 92) * size), false, Color(0.2, 0.9, 0.4, 0.14 + 0.08 * sin(clock * 3.0)))
	if bundled == 1: # the Arctic Blue bundle: a living blue flame wrapped round the soldier
		var pulse := 0.5 + 0.5 * sin(clock * 3.0)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		c.draw_texture_rect(puff(), Rect2(pos + Vector2(-48, -62) * size, Vector2(96, 108) * size), false, Color(0.15, 0.5, 1.0, 0.2 + 0.14 * pulse))
		c.draw_set_transform_matrix(base)
		blue_flame(c, clock + pos.x * 0.013)
	look = Wardrobe.worn(look)
	var bob := absf(sin(walk)) * -2.0 if walk != 0.0 else sin(clock * 2.6 + pos.x * 0.02) * 0.9
	var style := Wardrobe.pants_style(look.pants, tint)
	var trousers: Color = style[0] * flash
	var skin: Color = Wardrobe.SKINS[look.skin] * flash
	var cat: bool = look.get("cat", false)
	var sleeve := tint * flash
	if jet:
		c.draw_set_transform_matrix(base)
		var flick := 14.0 + absf(sin(clock * 37.0)) * 12.0
		var nozzle := Vector2(-f * 13, 10 + bob)
		if int(look.get("jetfx", 0)) == 1: # the store's blue flame jetpack: layered tongues and sparks
			c.draw_texture_rect(puff(), Rect2(nozzle + Vector2(-16, -2), Vector2(32, flick + 24)), false, Color(0.2, 0.55, 1.0, 0.35))
			var jc := [Color(0.05, 0.25, 0.95, 0.7), Color(0.2, 0.62, 1.0, 0.85), Color(0.65, 0.95, 1.0, 0.92), Color(1, 1, 1, 0.95)]
			for k in range(3):
				var off := (k - 1) * 4.0
				var kh := (flick + 10.0) * (1.0 if k == 1 else 0.7) * (0.85 + 0.3 * sin(clock * (31.0 + k * 7.0)))
				for layer in range(4):
					tongue(c, nozzle + Vector2(off, 0), 5.0 - layer * 1.1, -kh * (1.0 - layer * 0.2), sin(clock * 19.0 + k) * 2.5, jc[layer])
			for k in range(4):
				var life := fposmod(clock * 2.2 + k * 0.27, 1.0)
				c.draw_circle(nozzle + Vector2(sin(clock * 9.0 + k * 2.0) * 6.0, 6.0 + life * 34.0), 1.6 * (1.0 - life) + 0.3, Color(0.7, 0.95, 1.0, 1.0 - life))
		else:
			c.draw_colored_polygon(PackedVector2Array([nozzle + Vector2(-7, 0), nozzle + Vector2(7, 0), nozzle + Vector2(0, flick)]), Color("#ff8a2a"))
			c.draw_colored_polygon(PackedVector2Array([nozzle + Vector2(-3.5, 0), nozzle + Vector2(3.5, 0), nozzle + Vector2(0, flick * 0.6)]), Color("#fff2a8"))
	if cat: # a swishing tail behind the pack
		c.draw_set_transform_matrix(base)
		var sway := sin(clock * 3.0 + pos.x * 0.01) * 5.0
		var tail := PackedVector2Array([Vector2(-f * 6, 12 + bob), Vector2(-f * 19, 14 + bob), Vector2(-f * 31, 4 + bob + sway * 0.3), Vector2(-f * 30 - sway * f, -12 + bob)])
		c.draw_polyline(tail, INK, 8.5, true)
		var rish: bool = look.get("rish", false)
		var gaba: bool = look.get("gaba", false)
		c.draw_polyline(tail, (Color("#fbf6ee") if rish else (Color("#8f98a3") if gaba else Color("#f0903a"))) * flash, 5.5, true)
		c.draw_circle(tail[3], 3.4, (Color("#f2a45a") if rish else (Color("#b9c2cc") if gaba else Color("#fff1dc"))) * flash)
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
		var leg := trousers.darkened(0.15 * (1 - i))
		_limb(c, hip, knee, foot, leg, 6.0)
		if style[1]: # shorts: bare shin
			c.draw_line(knee, foot, skin.darkened(0.12 * (1 - i)), 5.0, true)
		if style[2].a > 0.0:
			c.draw_polyline(PackedVector2Array([hip, knee, foot]), style[2] * flash, 1.6, true)
		if style[3]:
			c.draw_circle(hip.lerp(knee, 0.6), 2.0, Color("#33401f") * flash)
			c.draw_circle(knee.lerp(foot, 0.45), 1.8, Color("#a89a66") * flash)
		_part(c, base, foot, 0.0, f, boot(look.shoes, look.skin), Vector2(7, 6), flash)
	_part(c, base, Vector2(0, -1 + bob), lean, f, torso(tint, band, look.outfit, look.skin), Vector2(15, 14), flash)
	_part(c, base, Vector2(f * 1.5 + lean * 10.0, -21 + bob), clampf(aim.y * 0.22, -0.25, 0.25) * f, f, (gaba_head(bundled) if look.get("gaba", false) else (rish_head(bundled) if look.get("rish", false) else cat_head(bundled))) if cat else head(tint, band, look), Vector2(28, 37), flash)
	# gun and arms follow the aim
	var skinned := weapon >= SKIN_BASE
	var variant := 0
	if skinned:
		weapon -= SKIN_BASE
		variant = weapon / 100 # skin colour variant rides along as hundreds
		weapon = weapon % 100
	if weapon < 0:
		c.draw_set_transform_matrix(base)
		for side in [-1.0, 1.0]:
			var top := Vector2(side * 10, -7 + bob)
			var hand := Vector2(side * 19, 7 + bob)
			var elbow := Vector2(side * 16, -1 + bob)
			if hands.size() == 2: # a posed arm: the elbow bends down and out
				hand = hands[0 if side < 0.0 else 1] + Vector2(0, bob)
				elbow = top.lerp(hand, 0.5) + Vector2(side * 5.0, 5.0)
			_limb(c, top, elbow, hand, sleeve.darkened(0.12), 5.5)
			c.draw_circle(hand, 4.8, INK)
			c.draw_circle(hand, 3.4, skin)
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	var shoulder := Vector2(-f * 3, -7 + bob)
	var hold := shoulder + aim * (11.0 - recoil * 60.0) + Vector2(0, 3)
	var front := hold + aim * (6.0 if weapon in Data.SMALL_GUNS else 19.0)
	c.draw_set_transform_matrix(base)
	_limb(c, Vector2(f * 8, -8 + bob), Vector2(f * 8, 3 + bob), front, sleeve.darkened(0.25), 5.0)
	c.draw_set_transform_matrix(base * Transform2D(aim.angle(), Vector2(1, f), 0.0, hold))
	var flame_gun := skinned and weapon == Data.MP5 # the legendary yellow-flame MP5
	var neon := skinned and variant == 3 # the fluorescent green Desert Eagle
	var ice := skinned and variant == 0 and not flame_gun # only the Winterland skins glow and snow
	if neon:
		var glow := 0.5 + 0.5 * sin(clock * 5.0)
		c.draw_texture_rect(puff(), Rect2(-10, -24, 70, 48), false, Color(0.3, 1.0, 0.1, 0.16 + 0.3 * glow))
		c.draw_texture_rect(skin_texture(weapon, variant), Rect2(-17, -16, 66, 32), false, Color(0.5, 1.0, 0.3, 0.08 + 0.3 * glow))
	if ice: # glow in, glow out
		var pulse := 0.5 + 0.5 * sin(clock * 2.6)
		c.draw_texture_rect(puff(), Rect2(-10, -26, 76, 52), false, Color(0.55, 0.88, 1.0, 0.18 + 0.4 * pulse))
		c.draw_texture_rect(skin_texture(weapon, variant), Rect2(-17, -16, 66, 32), false, Color(0.6, 0.92, 1.0, 0.1 + 0.34 * pulse))
	c.draw_texture_rect(skin_texture(weapon, variant) if skinned else gun_texture(weapon), Rect2(-14, -13, 60, 26), false, flash)
	if flame_gun:
		mp5_flames(c, clock)
	elif ice: # snowfall around the gun
		for i in range(6):
			var fall := fposmod(clock * (14.0 + i * 3.0) + i * 9.0, 30.0)
			c.draw_circle(Vector2(2.0 + i * 9.0 + sin(clock * 1.7 + i) * 3.0, -16.0 + fall), 1.1 + float(i % 2) * 0.5, Color(1, 1, 1, 0.9 * (1.0 - fall / 34.0)))
	if dual: # second pistol in the other hand
		c.draw_set_transform_matrix(base * Transform2D(aim.angle() - 0.12 * f, Vector2(1, f), 0.0, hold + Vector2(-f * 4.0, 7.0)))
		c.draw_texture_rect(skin_texture(weapon, variant) if skinned else gun_texture(weapon), Rect2(-14, -13, 60, 26), false, flash.darkened(0.12))
	c.draw_set_transform_matrix(base)
	var near_hand := hold
	var shoulder_back := shoulder + Vector2(-f * 4, 0)
	var elbow := shoulder + Vector2(-f * 3, 11)
	if punch > 0.0: # the near arm swings out and back
		var reach := sin((1.0 - punch) * PI)
		near_hand = Vector2(0, -6 + bob) + punch_dir * (12.0 + 30.0 * reach)
		elbow = shoulder_back.lerp(near_hand, 0.5) + Vector2(0, 5.0 * (1.0 - reach))
	_limb(c, shoulder_back, elbow, near_hand, sleeve, 5.5)
	for hand in [near_hand, front]:
		c.draw_circle(hand, 4.8, INK)
		c.draw_circle(hand, 3.4, Color("#7a5538") * flash)
	if punch > 0.0:
		c.draw_circle(near_hand, 8.0, INK)
		c.draw_circle(near_hand, 6.3, skin)
		for k in range(3):
			var side := punch_dir.orthogonal() * (k - 1) * 3.4
			c.draw_line(near_hand + side, near_hand + side + punch_dir * 5.5, INK, 1.4)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

## A parachute canopy above `top`, lines down to `anchor`.
## Style 0: canopy in the hero colour. Style 1: standard red and white stripes. Style 2: winterland, icy with a snowfall aura.
const CHUTE_COLORS := [
	[Color("#19e6ff"), Color("#ff3df2")], # neon pulse
	[Color("#ff4a1c"), Color("#ffb12a")], # flame
	[Color("#1b1450"), Color("#4a2a9a")], # galaxy
	[Color("#ffcf3a"), Color("#fff0a0")], # golden king
	[Color("#1faa6b"), Color("#ffd23f")], # dragon jade
]

## Glow and particles behind the fancy parachutes.
static func _chute_aura(c: CanvasItem, top: Vector2, anchor: Vector2, style: int, t: float) -> void:
	var mid := (top + anchor) * 0.5
	var pulse := 0.5 + 0.5 * sin(t * 3.0)
	var glow: Color = [Color(0.3, 0.9, 1.0), Color(1.0, 0.45, 0.1), Color(0.55, 0.4, 1.0), Color(1.0, 0.85, 0.3), Color(0.3, 0.95, 0.6)][style - 3]
	c.draw_circle(mid + Vector2(0, -8), 70.0, Color(glow, 0.06 + 0.07 * pulse))
	c.draw_circle(mid + Vector2(0, -8), 48.0, Color(glow, 0.08 + 0.08 * pulse))
	for i in range(18):
		var life := fposmod(t * (0.5 + (i % 4) * 0.12) + i * 0.137, 1.0)
		var x := mid.x + (float(i % 9) - 4.0) * 12.0 + sin(t * 2.0 + i) * 5.0
		var dot := Color(glow.lightened(0.4), 1.0 - life)
		match style:
			4: # embers rise
				c.draw_circle(Vector2(x, top.y + 30.0 - life * 70.0), 1.6 + (i % 3) * 0.6, dot)
			5: # stars twinkle on the canopy
				var sx := top.x + (float(i) - 9.0) * 4.2
				var sy := top.y - 8.0 + float(i % 5) * 4.0
				var tw := 0.5 + 0.5 * sin(t * 5.0 + i * 2.1)
				c.draw_circle(Vector2(sx, sy), 1.0 + tw, Color(1, 1, 1, 0.4 + 0.6 * tw))
			6: # gold sparkles
				var sp := Vector2(top.x + (float(i) - 9.0) * 4.6, top.y - 10.0 + sin(t * 3.0 + i) * 8.0 + (i % 3) * 6.0)
				var a2 := 0.5 + 0.5 * sin(t * 6.0 + i)
				c.draw_line(sp - Vector2(3, 0), sp + Vector2(3, 0), Color(1, 0.95, 0.6, a2), 1.2)
				c.draw_line(sp - Vector2(0, 3), sp + Vector2(0, 3), Color(1, 0.95, 0.6, a2), 1.2)
			7: # green mist drifting down
				c.draw_circle(Vector2(x, top.y + 6.0 + life * 80.0), 3.0 + life * 5.0, Color(glow, 0.35 * (1.0 - life)))
			_:
				c.draw_circle(Vector2(x, top.y + life * 60.0), 1.6, dot)

static func chute(c: CanvasItem, top: Vector2, anchor: Vector2, tint: Color, style := 0) -> void:
	var t := Time.get_ticks_msec() * 0.001
	if style == 2: # snowfall aura: a cold glow and flakes drifting down around the canopy
		var mid := (top + anchor) * 0.5
		c.draw_circle(mid + Vector2(0, -8), 74.0, Color(0.62, 0.86, 1.0, 0.10))
		c.draw_circle(mid + Vector2(0, -8), 52.0, Color(0.8, 0.94, 1.0, 0.10))
		for i in range(22):
			var fall := fposmod(t * (26.0 + (i % 4) * 9.0) + i * 31.0, 150.0)
			var fx := mid.x + sin(t * 0.9 + i * 1.7) * 14.0 + (float(i % 9) - 4.0) * 17.0
			var fy := top.y - 34.0 + fall
			var size := 1.6 + float(i % 3) * 0.7
			c.draw_circle(Vector2(fx, fy), size, Color(1, 1, 1, 0.9))
			if i % 4 == 0:
				c.draw_line(Vector2(fx - size * 2.2, fy), Vector2(fx + size * 2.2, fy), Color(1, 1, 1, 0.8), 1.0)
				c.draw_line(Vector2(fx, fy - size * 2.2), Vector2(fx, fy + size * 2.2), Color(1, 1, 1, 0.8), 1.0)
	if style >= 3:
		_chute_aura(c, top, anchor, style, t)
	var line := Color(0.1, 0.1, 0.1, 0.7)
	c.draw_line(top + Vector2(-34, 8), anchor + Vector2(-5, 0), line, 1.6)
	c.draw_line(top + Vector2(34, 8), anchor + Vector2(5, 0), line, 1.6)
	c.draw_line(top, anchor, line, 1.6)
	var canopy := PackedVector2Array()
	for i in range(13):
		var a := PI + i * PI / 12.0
		canopy.append(top + Vector2(cos(a) * 42.0, sin(a) * 30.0 + 6.0))
	if style == 0:
		c.draw_colored_polygon(canopy, tint.lightened(0.15))
	else:
		var hub := top + Vector2(0, 6)
		var even := Color("#e8453c") if style == 1 else Color("#bfe6fb")
		var odd := Color("#fbfbf6") if style == 1 else Color("#ffffff")
		if style >= 3:
			var pal: Array = CHUTE_COLORS[style - 3]
			even = pal[0]
			odd = pal[1]
		for k in range(6):
			c.draw_colored_polygon(PackedVector2Array([hub, canopy[k * 2], canopy[k * 2 + 1], canopy[k * 2 + 2]]), even if k % 2 == 0 else odd)
		if style == 2: # frosty rim and a snowflake on the middle panel
			c.draw_polyline(canopy, Color("#7fc4ee"), 5.0, true)
			var fc := top + Vector2(0, -12)
			for ang in [0.0, PI / 3.0, 2.0 * PI / 3.0]:
				var d := Vector2(cos(ang), sin(ang)) * 7.0
				c.draw_line(fc - d, fc + d, Color("#3b86c4"), 1.6)
	c.draw_polyline(canopy, INK, 3.0, true)
	for k in range(1, 4):
		c.draw_line(canopy[k * 3], top + Vector2(0, 8), INK, 1.5)

## The leader cat's flying robot suit. pos is its centre; k 2.0 is about 200 px tall. punch 0..1 swings the fist.
static func robot(c: CanvasItem, pos: Vector2, k: float, clock: float, facing_right := true, punch := 0.0, flying := true, burnt := false) -> void:
	var f := 1.0 if facing_right else -1.0
	c.draw_set_transform_matrix(Transform2D(0.0, Vector2(k * f, k), 0.0, pos))
	var steel := Color("#5d6370") if not burnt else Color("#2a2a2e")
	var dark := Color("#3b3f49") if not burnt else Color("#17171a")
	var orange := Color("#e07b2a") if not burnt else Color("#5a2c10")
	if flying:
		for x in [-12.0, 12.0]:
			var flick := 14.0 + absf(sin(clock * 30.0 + x)) * 10.0
			c.draw_colored_polygon(PackedVector2Array([Vector2(x - 6, 50), Vector2(x + 6, 50), Vector2(x, 50 + flick)]), Color("#ffb347"))
			c.draw_colored_polygon(PackedVector2Array([Vector2(x - 3, 50), Vector2(x + 3, 50), Vector2(x, 50 + flick * 0.55)]), Color("#fff3b0"))
	for x in [-12.0, 12.0]: # legs
		var leg := PackedVector2Array([Vector2(x - 8, 16), Vector2(x + 8, 16), Vector2(x + 7, 50), Vector2(x - 7, 50)])
		c.draw_colored_polygon(leg, dark)
		c.draw_polyline(leg + PackedVector2Array([leg[0]]), INK, 1.6)
		c.draw_rect(Rect2(x - 6, 26, 12, 8), orange)
	var torso := PackedVector2Array([Vector2(-24, -22), Vector2(24, -22), Vector2(20, 22), Vector2(-20, 22)])
	c.draw_colored_polygon(torso, steel)
	c.draw_polyline(torso + PackedVector2Array([torso[0]]), INK, 2.0)
	c.draw_rect(Rect2(-22, -20, 8, 38), orange)
	c.draw_rect(Rect2(14, -20, 8, 38), orange)
	c.draw_circle(Vector2(0, -2), 8.0, INK)
	c.draw_circle(Vector2(0, -2), 6.0, Color("#b35cff") if not burnt else Color("#3a2050"))
	c.draw_circle(Vector2(0, -2), 2.5 + sin(clock * 6.0), Color("#ffffff", 0.6))
	for sx in [-1.0, 1.0]: # shoulder missile pods
		var pod := Rect2(sx * 33 - 10, -34, 20, 18)
		c.draw_rect(pod, Color("#7a8aa8") if not burnt else Color("#26262c"))
		c.draw_rect(pod, INK, false, 1.6)
		for hx in range(3):
			for hy in range(2):
				c.draw_circle(pod.position + Vector2(4 + hx * 6, 5 + hy * 8), 2.0, INK)
	c.draw_rect(Rect2(-40, -14, 9, 32), dark) # back arm
	c.draw_circle(Vector2(-35, 22), 8.0, dark)
	var reach := 22.0 * punch
	c.draw_rect(Rect2(31 + reach * 0.4, -14, 9, 32), dark) # front arm swings forward
	c.draw_circle(Vector2(36 + reach, 22 - punch * 12.0), 9.0, steel)
	c.draw_circle(Vector2(36 + reach, 22 - punch * 12.0), 9.0, INK, false, 1.8)
	var ears := PackedVector2Array([Vector2(-14, -40), Vector2(-9, -62), Vector2(-2, -44)])
	c.draw_colored_polygon(ears, Color("#8a5a3a") if not burnt else dark)
	c.draw_polyline(ears + PackedVector2Array([ears[0]]), INK, 1.6)
	var ears2 := PackedVector2Array([Vector2(14, -40), Vector2(9, -62), Vector2(2, -44)])
	c.draw_colored_polygon(ears2, Color("#8a5a3a") if not burnt else dark)
	c.draw_polyline(ears2 + PackedVector2Array([ears2[0]]), INK, 1.6)
	c.draw_circle(Vector2(0, -36), 15.0, Color("#8a5a3a") if not burnt else dark)
	c.draw_circle(Vector2(0, -36), 15.0, INK, false, 2.0)
	c.draw_rect(Rect2(-12, -41, 24, 9), Color("#9b4fd0") if not burnt else Color("#2e1d3d")) # visor
	c.draw_rect(Rect2(-12, -41, 24, 9), INK, false, 1.5)
	for wy in [-31.0, -27.0]:
		c.draw_line(Vector2(10, wy), Vector2(22, wy - 2), INK, 1.2)
		c.draw_line(Vector2(-10, wy), Vector2(-22, wy - 2), INK, 1.2)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

## The bank-robber leader from the comic: brown cat, purple visor, one huge muscle arm, curly tail and a big green money bag.
## pos is the middle of the body; k 1.0 is about 85 px tall.
static func leader(c: CanvasItem, pos: Vector2, k: float, clock: float, facing_right := true, with_bag := true) -> void:
	var f := 1.0 if facing_right else -1.0
	c.draw_set_transform_matrix(Transform2D(0.0, Vector2(k * f, k), 0.0, pos))
	var fur := Color("#a56d45")
	var light := Color("#d9b48c")
	# curly tail
	var tail := PackedVector2Array()
	for i in range(18):
		var a := 0.3 + i * 0.28
		var r := 22.0 - i * 0.9
		tail.append(Vector2(-22.0 - cos(a) * r * 0.9, 6.0 - sin(a) * r))
	c.draw_polyline(tail, INK, 9.0)
	c.draw_polyline(tail, fur, 6.0)
	for x in [-11.0, 3.0]: # legs
		c.draw_rect(Rect2(x, 20, 9, 22), INK)
		c.draw_rect(Rect2(x + 1.5, 20, 6, 20), fur)
		c.draw_rect(Rect2(x - 1, 38, 12, 5), Color("#3a2a20"))
	if with_bag: # the sack behind the arm
		c.draw_circle(Vector2(64, -22), 25.0, INK)
		c.draw_circle(Vector2(64, -22), 23.0, Color("#6fbf62"))
		c.draw_circle(Vector2(58, -29), 9.0, Color("#9be08a", 0.6))
		c.draw_string(ThemeDB.fallback_font, Vector2(52, -12), "$", HORIZONTAL_ALIGNMENT_CENTER, 26, 30, Color("#1d4a1d"))
		c.draw_line(Vector2(62, -50), Vector2(70, -42), Color("#b5a642"), 3.0)
	var torso := PackedVector2Array([Vector2(-22, -16), Vector2(30, -18), Vector2(15, 24), Vector2(-15, 24)])
	c.draw_colored_polygon(torso, fur)
	c.draw_polyline(torso + PackedVector2Array([torso[0]]), INK, 2.2)
	c.draw_circle(Vector2(0, 6), 11.0, light)
	# pistol arm
	c.draw_line(Vector2(-18, -10), Vector2(-26, 14), INK, 9.0)
	c.draw_line(Vector2(-18, -10), Vector2(-26, 14), fur, 6.0)
	c.draw_rect(Rect2(-36, 12, 18, 7), Color("#2a2d34"))
	c.draw_rect(Rect2(-36, 12, 18, 7), INK, false, 1.5)
	# chest: big pecs under the fur
	c.draw_arc(Vector2(-4, -2), 11.0, 0.15, PI - 0.15, 12, Color("#7a4a2a"), 2.0)
	c.draw_arc(Vector2(10, -2), 11.0, 0.15, PI - 0.15, 12, Color("#7a4a2a"), 2.0)
	# the huge muscle arm: deltoid, bulging bicep, thick forearm, big fist
	var dark := Color("#6e4126")
	c.draw_circle(Vector2(24, -13), 17.0, INK) # deltoid
	c.draw_circle(Vector2(24, -13), 15.0, fur)
	c.draw_circle(Vector2(37, -4), 19.0, INK) # bicep
	c.draw_circle(Vector2(37, -4), 17.0, fur)
	c.draw_circle(Vector2(53, 0), 15.0, INK) # forearm
	c.draw_circle(Vector2(53, 0), 13.0, fur)
	c.draw_line(Vector2(40, 8), Vector2(52, 10), INK, 17.0) # underside joins elbow to wrist
	c.draw_line(Vector2(40, 8), Vector2(52, 10), fur, 14.0)
	c.draw_arc(Vector2(37, -4), 14.0, 0.2, 2.2, 10, dark, 3.0) # shading under the bicep
	c.draw_arc(Vector2(53, 0), 10.0, 0.2, 2.4, 10, dark, 2.5)
	c.draw_circle(Vector2(33, -12), 7.0, fur.lightened(0.3)) # light on the peak
	c.draw_circle(Vector2(50, -6), 4.5, fur.lightened(0.25))
	c.draw_line(Vector2(30, -2), Vector2(44, 2), dark, 1.6) # muscle lines and veins
	c.draw_line(Vector2(46, -8), Vector2(58, -2), dark, 1.4)
	c.draw_line(Vector2(36, 8), Vector2(46, 6), dark, 1.4)
	c.draw_circle(Vector2(69, -8), 10.0, INK) # fist around the bag handle
	c.draw_circle(Vector2(69, -8), 8.5, fur)
	for fx in range(3):
		c.draw_line(Vector2(65 + fx * 3.5, -12), Vector2(65 + fx * 3.5, -4), dark, 1.2)
	# head with the purple visor
	for sx in [-1.0, 1.0]:
		var ear := PackedVector2Array([Vector2(sx * 15, -40), Vector2(sx * 12, -62), Vector2(sx * 3, -45)])
		c.draw_colored_polygon(ear, Color("#7a4a2a"))
		c.draw_polyline(ear + PackedVector2Array([ear[0]]), INK, 1.8)
	c.draw_circle(Vector2(0, -33), 17.0, fur)
	c.draw_circle(Vector2(0, -33), 17.0, INK, false, 2.2)
	c.draw_circle(Vector2(1, -27), 9.0, light)
	var visor := PackedVector2Array([Vector2(-17, -41), Vector2(17, -41), Vector2(15, -30), Vector2(-15, -30)])
	c.draw_colored_polygon(visor, Color("#9b4fd0"))
	c.draw_polyline(visor + PackedVector2Array([visor[0]]), INK, 2.0)
	c.draw_line(Vector2(-12, -36), Vector2(-4, -34), Color("#a52a3a"), 2.5)
	c.draw_line(Vector2(12, -36), Vector2(4, -34), Color("#a52a3a"), 2.5)
	c.draw_circle(Vector2(1, -25), 1.8, Color("#e08a8a"))
	c.draw_line(Vector2(8, -24), Vector2(22, -26), INK, 1.1)
	c.draw_line(Vector2(8, -22), Vector2(22, -20), INK, 1.1)
	c.draw_set_transform_matrix(Transform2D.IDENTITY)
