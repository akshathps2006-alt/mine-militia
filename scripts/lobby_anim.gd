extends RefCounted
## Lobby action animations: every hero plays a short signature move on the home
## and hero screens. `pose` gives the body pose for a moment in the loop, and
## `back` / `front` draw the props and effects behind and in front of the soldier.
##
## All coordinates are soldier pixels with (0, 0) at the middle of the body,
## facing right. Hands are [left, right] as seen on screen; the soldier's feet
## are at about y = 28 and the mouth is near (9, -22).

const Data := preload("res://scripts/data.gd")
const Art := preload("res://scripts/art.gd")

const REST_L := Vector2(-19, 7)
const REST_R := Vector2(19, 7)
const INK := Color("#1a1d24")

## Seconds per loop, by hero index (VIPER, TITAN, PHANTOM, MEDIC, WU, ORI, LUKE, INVI, GON, AVA, RISH).
const CYCLE := [7.0, 6.5, 5.5, 6.0, 5.5, 6.5, 6.5, 5.5, 6.5, 11.0, 8.0, 9.5, 7.0]

static func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)

## 0..1 progress of t between a and b.
static func _p(t: float, a: float, b: float) -> float:
	return clampf((t - a) / (b - a), 0.0, 1.0)

static func _e(t: float, a: float, b: float) -> float:
	return _ease(_p(t, a, b))

static func _wrap(hero: int, time: float) -> float:
	return fposmod(time, CYCLE[clampi(hero, 0, CYCLE.size() - 1)])

# ---------------------------------------------------------------- poses

static func pose(hero: int, time: float) -> Dictionary:
	var t := _wrap(hero, time)
	var l := REST_L
	var r := REST_R
	var lean := 0.0
	var alpha := 1.0
	var shift := Vector2.ZERO
	var ghosts: Array = []
	match hero:
		Data.VIPER:
			var guard := _e(t, 0.4, 1.0) * (1.0 - _e(t, 5.4, 6.0))
			l = REST_L.lerp(Vector2(10, -6), guard)
			r = REST_R.lerp(Vector2(15, -8), guard)
			if t > 1.0 and t < 3.6:
				var beat := fposmod(t - 1.0, 0.7)
				var jab := sin(clampf(beat / 0.35, 0.0, 1.0) * PI)
				if beat < 0.35:
					r = Vector2(15, -8).lerp(Vector2(40, -9), jab)
				else:
					l = Vector2(10, -6).lerp(Vector2(34, -7), jab)
				lean = 0.08 * jab
			if t >= 3.6 and t < 5.6: # overdrive: leans into it with afterimages
				var o := _e(t, 3.6, 4.0) * (1.0 - _e(t, 5.0, 5.6))
				lean = 0.16 * o
				l = Vector2(-14, 2).lerp(Vector2(-24, 0), o)
				r = Vector2(18, 0).lerp(Vector2(26, -4), o)
				ghosts = [{"off": Vector2(-14, 0) * o, "a": 0.35 * o}, {"off": Vector2(-30, 0) * o, "a": 0.18 * o}]
		Data.TITAN:
			if t < 1.8: # double biceps flex
				var f := _e(t, 0.3, 1.0) * (1.0 - _e(t, 1.5, 1.8))
				l = REST_L.lerp(Vector2(-19, -26), f)
				r = REST_R.lerp(Vector2(19, -26), f)
				lean = -0.04 * f
			elif t < 3.2: # chest pounds
				var beat := fposmod(t - 1.8, 0.7)
				var pound := sin(clampf(beat / 0.35, 0.0, 1.0) * PI)
				l = Vector2(-19, 7).lerp(Vector2(-3, -9), 0.3 + 0.7 * pound)
				r = Vector2(19, 7).lerp(Vector2(9, -9), 0.3 + 0.7 * pound)
				if int((t - 1.8) / 0.7) % 2 == 1:
					l = REST_L
			else: # arms cross forward behind the shield
				var f := _e(t, 3.2, 3.8) * (1.0 - _e(t, 5.6, 6.2))
				l = REST_L.lerp(Vector2(24, -12), f)
				r = REST_R.lerp(Vector2(22, -4), f)
		Data.PHANTOM:
			if t < 1.0:
				pass
			elif t < 1.4: # blink out
				alpha = 1.0 - _p(t, 1.0, 1.4)
				l = Vector2(-8, 0)
				r = Vector2(12, 0)
			elif t < 1.8: # blink in a little further on
				alpha = _p(t, 1.4, 1.8)
				shift = Vector2(48, 0)
				l = Vector2(-8, 0)
				r = Vector2(12, 0)
			elif t < 3.2: # come at me
				shift = Vector2(48, 0)
				var wave := sin((t - 1.8) * 7.0)
				r = Vector2(30, -10 + wave * 4.0)
				l = Vector2(-14, 4)
				var trail := 1.0 - _p(t, 1.8, 2.4)
				ghosts = [{"off": Vector2(-24, 0) * trail, "a": 0.3 * trail}]
			elif t < 3.6:
				shift = Vector2(48, 0)
				alpha = 1.0 - _p(t, 3.2, 3.6)
			elif t < 4.0:
				alpha = _p(t, 3.6, 4.0)
				l = Vector2(-8, 0)
				r = Vector2(12, 0)
		Data.MEDIC:
			var up := _e(t, 0.4, 1.2) * (1.0 - _e(t, 5.0, 5.8))
			l = REST_L.lerp(Vector2(14, -2), up)
			r = REST_R.lerp(Vector2(22, -4), up)
			if t > 2.4 and t < 4.6: # taps the kit
				r = r + Vector2(0, -3.0 * sin((t - 2.4) * 9.0))
		Data.WU:
			var pray := _e(t, 0.3, 0.9) * (1.0 - _e(t, 4.2, 4.8))
			l = REST_L.lerp(Vector2(9, -9), pray)
			r = REST_R.lerp(Vector2(14, -9), pray)
			if t > 4.2 and t < 5.2: # waves after popping back out
				r = Vector2(22, -26 + sin((t - 4.2) * 14.0) * 5.0)
			if t > 1.3 and t < 4.2:
				alpha = lerpf(1.0, 0.0, _e(t, 1.3, 2.1)) if t < 3.6 else _e(t, 3.6, 4.2)
		Data.ORI:
			var f := _e(t, 0.4, 1.2) * (1.0 - _e(t, 5.4, 6.2))
			l = REST_L.lerp(Vector2(-24, -14), f)
			r = REST_R.lerp(Vector2(24, -14), f)
			lean = -0.05 * f
		Data.LUKE: # knuckle crack, charged ground slam, power aura, then a "come on" beckon
			if t < 0.8:
				var guard := _e(t, 0.2, 0.6)
				l = REST_L.lerp(Vector2(-6, -6), guard)
				r = REST_R.lerp(Vector2(14, -8), guard) + Vector2(0, sin(t * 30.0) * 1.2 * guard)
			elif t < 1.8:
				var charge := _e(t, 0.8, 1.4)
				l = Vector2(-6, -6).lerp(Vector2(-18, 6), charge)
				r = Vector2(14, -8).lerp(Vector2(18, -46), charge)
				lean = -0.12 * charge
			elif t < 2.1:
				var slam := _e(t, 1.8, 2.05)
				l = Vector2(-18, 6)
				r = Vector2(18, -46).lerp(Vector2(24, 27), slam)
				lean = -0.12 + 0.32 * slam
			elif t < 2.9:
				var rec := _e(t, 2.1, 2.9)
				l = Vector2(-18, 6).lerp(Vector2(-19, 2), rec)
				r = Vector2(24, 27).lerp(Vector2(19, 2), rec)
				lean = 0.2 * (1.0 - rec) + sin(t * 50.0) * 0.02 * (1.0 - _p(t, 2.1, 2.5))
			elif t < 4.8:
				l = Vector2(-19, 2 + sin(t * 5.0) * 1.0)
				r = Vector2(19, 2 - sin(t * 5.0) * 1.0)
			elif t < 6.0:
				var u := _e(t, 4.8, 5.2)
				l = Vector2(-19, 2).lerp(REST_L, u)
				r = Vector2(19, 2).lerp(Vector2(28, -12), u) + Vector2(0, sin((t - 5.0) * 10.0) * 5.0 * u)
			else:
				l = REST_L
				r = Vector2(28, -12).lerp(REST_R, _e(t, 6.0, 6.5))
		Data.INVI:
			var cross := _e(t, 0.3, 0.9) * (1.0 - _e(t, 3.3, 3.8))
			l = REST_L.lerp(Vector2(9, -9), cross)
			r = REST_R.lerp(Vector2(-4, -9), cross)
			if t > 1.0 and t < 4.0:
				alpha = lerpf(1.0, 0.12, _e(t, 1.0, 1.8)) if t < 2.9 else lerpf(0.12, 1.0, _e(t, 2.9, 3.6))
			if t > 3.7 and t < 5.0: # shh
				r = Vector2(11, -20)
				l = Vector2(-4, -4) if t < 4.0 else REST_L
		Data.GON:
			if t < 1.8:
				var rub := sin(t * 22.0) * 2.5 * _e(t, 0.2, 0.5)
				l = REST_L.lerp(Vector2(12 + rub, -7), _e(t, 0.2, 0.6))
				r = REST_R.lerp(Vector2(17 - rub, -7), _e(t, 0.2, 0.6))
			elif t < 3.6:
				var spread := _e(t, 1.8, 3.0)
				l = Vector2(12, -7).lerp(Vector2(4, -14), spread)
				r = Vector2(17, -7).lerp(Vector2(30, -14), spread)
			elif t < 5.4:
				var up := _e(t, 3.6, 4.1)
				l = Vector2(4, -14).lerp(Vector2(-12, -42), up)
				r = Vector2(30, -14).lerp(Vector2(14, -42), up)
				if t > 5.0:
					var back := _e(t, 5.0, 5.4)
					l = l.lerp(REST_L, back)
					r = r.lerp(REST_R, back)
			else:
				var s := sin(t * 40.0) * 3.0 * (1.0 - _p(t, 5.4, 6.4))
				l = REST_L + Vector2(0, s)
				r = REST_R + Vector2(0, -s)
		Data.AVA:
			r = _ava_right(t)
			if t > 6.6 and t < 10.4:
				var up := _e(t, 6.6, 7.4)
				var down := _e(t, 9.4, 10.4)
				var forward := _e(t, 8.8, 9.0) * (1.0 - _e(t, 9.3, 10.4))
				l = REST_L.lerp(Vector2(-16, -34), up).lerp(Vector2(26, -14), forward).lerp(REST_L, down)
				r = r.lerp(Vector2(16, -34), up).lerp(Vector2(30, -10), forward).lerp(REST_R, down)
				if up >= 1.0 and t < 8.8:
					l += Vector2(0, sin(t * 7.0) * 1.5)
					r += Vector2(0, cos(t * 7.0) * 1.5)
				if t > 6.6 and t < 7.4:
					r = _ava_right(t).lerp(Vector2(16, -34), up)
			if t > 4.0 and t < 4.8:
				lean = -0.12 * (1.0 - _p(t, 4.0, 4.8))
			elif t > 2.4 and t <= 4.0:
				lean = -0.12 * _e(t, 2.4, 3.0)
			if t > 5.8 and t < 6.4:
				lean = 0.14 * sin(_p(t, 5.8, 6.4) * PI)
	if hero == Data.RISH:
		var rp := _rish_pose(t)
		l = rp[0]
		r = rp[1]
		lean = rp[2]
	if hero == Data.GABA: # raises a paw, the freeze spreads, then the paw comes down
		var up := _e(t, 0.8, 1.6) - _e(t, 4.4, 5.2)
		r = REST_R.lerp(Vector2(17, -32), up)
		l = REST_L.lerp(Vector2(-13, -6), up * 0.6)
		lean = -0.08 * up
	if hero == Data.SG:
		var sp := _sg_pose(t)
		l = sp[0]
		r = sp[1]
		lean = sp[2]
	return {"hands": PackedVector2Array([l, r]), "lean": lean, "alpha": alpha, "shift": shift, "ghosts": ghosts}

## SG: a yellow ball in one hand and a red one in the other come together into the supreme orange, then the T-pose.
static func _sg_pose(t: float) -> Array:
	var l := REST_L
	var r := REST_R
	var lean := 0.0
	const OUT_L := Vector2(-34, -12)
	const OUT_R := Vector2(34, -12)
	const MID_L := Vector2(10, -16)
	const MID_R := Vector2(24, -16)
	if t < 0.8:
		pass
	elif t < 2.2: # arms spread, a ball grows in each hand
		var u := _e(t, 0.8, 1.6)
		l = REST_L.lerp(OUT_L, u)
		r = REST_R.lerp(OUT_R, u)
	elif t < 3.8: # the hands draw together
		var u := _e(t, 2.2, 3.8)
		l = OUT_L.lerp(MID_L, u)
		r = OUT_R.lerp(MID_R, u)
		lean = 0.05 * u
	elif t < 6.0: # holding the orange ball
		l = MID_L + Vector2(sin(t * 20.0) * 0.8, 0)
		r = MID_R + Vector2(0, sin(t * 20.0) * 0.8)
		lean = 0.07
	elif t < 7.2: # the ball bursts and the arms fly out into a T-pose
		var u := _e(t, 6.0, 6.7)
		l = MID_L.lerp(OUT_L, u)
		r = MID_R.lerp(OUT_R, u)
		lean = 0.07 * (1.0 - u)
	elif t < 8.8:
		l = OUT_L
		r = OUT_R
	else:
		var u := _e(t, 8.8, 9.5)
		l = OUT_L.lerp(REST_L, u)
		r = OUT_R.lerp(REST_R, u)
	return [l, r, lean]

## Rish: takes a gun in each hand, the guns turn to green flame, a snap, and "HP +" bursts out.
static func _rish_pose(t: float) -> Array:
	var l := REST_L
	var r := REST_R
	var lean := 0.0
	if t < 0.6:
		pass
	elif t < 1.5: # both hands draw a pistol
		var u := _e(t, 0.6, 1.3)
		l = REST_L.lerp(Vector2(8, -6), u)
		r = REST_R.lerp(Vector2(26, -9), u)
	elif t < 2.7: # the guns burn away in his hands
		l = Vector2(8, -6).lerp(Vector2(-6, -12), _e(t, 1.6, 2.4))
		r = Vector2(26, -9).lerp(Vector2(28, -12), _e(t, 1.6, 2.4))
	elif t < 3.7: # flames held out
		var wob := sin(t * 8.0) * 1.2
		l = Vector2(-6, -12 + wob)
		r = Vector2(28, -12 - wob)
	elif t < 4.3: # hands draw together
		var u := _e(t, 3.7, 4.2)
		l = Vector2(-6, -12).lerp(Vector2(12, -14), u)
		r = Vector2(28, -12).lerp(Vector2(22, -14), u)
		lean = 0.05 * u
	elif t < 4.7: # the snap
		var u := _e(t, 4.3, 4.45)
		l = Vector2(12, -14)
		r = Vector2(22, -14).lerp(Vector2(24, -22), u) + Vector2(0, sin((t - 4.3) * 40.0) * 2.0)
		lean = 0.08
	elif t < 6.3:
		var u := _e(t, 4.7, 5.5)
		l = Vector2(12, -14).lerp(REST_L, u)
		r = Vector2(24, -22).lerp(Vector2(26, -4), u)
	elif t < 7.2:
		var u := _e(t, 6.3, 7.2)
		l = REST_L
		r = Vector2(26, -4).lerp(REST_R, u)
	return [l, r, lean]

## Ava's bottle hand (before the fireball part): reach, drink, wind up and smash.
static func _ava_right(t: float) -> Vector2:
	var r := REST_R
	if t < 0.8:
		return r
	if t < 1.6:
		return r.lerp(Vector2(21, 12), _e(t, 0.8, 1.3))
	if t < 2.6:
		return Vector2(21, 12).lerp(Vector2(14, -21), _e(t, 1.6, 2.6))
	if t < 4.4:
		return Vector2(14, -21) + Vector2(0, sin(t * 6.0) * 0.6)
	if t < 5.2:
		return Vector2(14, -21).lerp(Vector2(21, 12), _e(t, 4.4, 5.2))
	if t < 5.9:
		return Vector2(21, 12).lerp(Vector2(20, -40), _e(t, 5.2, 5.9))
	if t < 6.15:
		return Vector2(20, -40).lerp(Vector2(24, 26), _e(t, 5.9, 6.15))
	if t < 6.7:
		return Vector2(24, 26).lerp(REST_R, _e(t, 6.3, 6.7))
	return REST_R

# ---------------------------------------------------------------- effects

static func _xf(c: CanvasItem, at: Vector2, k: float, p := Vector2.ZERO, angle := 0.0) -> void:
	c.draw_set_transform_matrix(Transform2D(angle, Vector2(k, k), 0.0, at + p * k))

static func _reset(c: CanvasItem) -> void:
	c.draw_set_transform_matrix(Transform2D.IDENTITY)

## A flickering flame ball centred on p.
static func _fire(c: CanvasItem, p: Vector2, r: float, t: float, hue := 0) -> void:
	if r <= 0.4:
		return
	var outer := Color("#ff6a1a")
	var mid := Color("#ffb12e")
	var core := Color("#fff3b0")
	if hue == 3:
		outer = Color("#1fae4a")
		mid = Color("#6be26a")
		core = Color("#eaffd0")
	if hue == 2:
		outer = Color("#ff2f8a")
		mid = Color("#ff74b5")
		core = Color("#ffe6f2")
	if hue == 1:
		outer = Color("#1f55ff")
		mid = Color("#46a8ff")
		core = Color("#e4f6ff")
	c.draw_texture_rect(Art.puff(), Rect2(p - Vector2.ONE * r * 2.6, Vector2.ONE * r * 5.2), false, Color(outer, 0.55))
	for layer in range(3):
		var colour: Color = [outer, mid, core][layer]
		var rr: float = r * [1.0, 0.72, 0.4][layer]
		var pts := PackedVector2Array()
		for i in range(14):
			var a := i * TAU / 14.0
			var wob := 1.0 + 0.13 * sin(t * 17.0 + i * 1.9 + layer)
			var tongue := 1.0
			if sin(a) < -0.55: # upper side stretches into a tongue
				tongue = 1.0 + 0.7 * (-sin(a) - 0.55) * (0.8 + 0.4 * sin(t * 13.0 + layer * 2.0))
			pts.append(p + Vector2(cos(a) * rr * wob, sin(a) * rr * wob * tongue))
		c.draw_colored_polygon(pts, colour)

static func _bottle(c: CanvasItem, at: Vector2, k: float, p: Vector2, angle: float, level: float, scale := 1.0) -> void:
	_xf(c, at, k * scale, p, angle)
	c.draw_rect(Rect2(-6.2, -9.2, 12.4, 22.4), INK)
	c.draw_rect(Rect2(-3.4, -19, 6.8, 11), INK)
	c.draw_rect(Rect2(-5, -8, 10, 20), Color("#d9a64a", 0.9))
	if level > 0.0:
		c.draw_rect(Rect2(-4.2, 12.0 - 19.0 * level, 8.4, 19.0 * level), Color("#ffb63a"))
	c.draw_rect(Rect2(-2.2, -18, 4.4, 10), Color("#d9a64a", 0.9))
	c.draw_rect(Rect2(-3.4, -21, 6.8, 3.4), Color("#7a3a1a"))
	c.draw_rect(Rect2(-5, -3, 10, 8), Color("#f4efe2"))
	c.draw_rect(Rect2(-3, -1, 6, 4), Color("#d93a34"))
	c.draw_rect(Rect2(-3.6, -7, 2, 16), Color(1, 1, 1, 0.45))
	_reset(c)

static func back(c: CanvasItem, hero: int, time: float, at: Vector2, k: float) -> void:
	var t := _wrap(hero, time)
	match hero:
		Data.TITAN:
			if t > 3.2 and t < 6.2: # shield bubble
				var f := _e(t, 3.2, 3.9) * (1.0 - _e(t, 5.6, 6.2))
				_xf(c, at, k, Vector2(0, 0))
				c.draw_circle(Vector2.ZERO, 46.0, Color("#eb9e38", 0.16 * f))
				for i in range(6):
					var a := i * TAU / 6.0 + t * 0.5
					c.draw_line(Vector2(cos(a), sin(a)) * 46.0, Vector2(cos(a + 1.05), sin(a + 1.05)) * 46.0, Color("#ffd27a", 0.8 * f), 2.0)
				c.draw_arc(Vector2.ZERO, 46.0, 0.0, TAU, 40, Color("#ffd27a", 0.7 * f), 2.5)
				_reset(c)
		Data.ORI:
			if t > 0.5 and t < 6.4: # ring of blue fire behind
				var f := _e(t, 0.5, 1.6) * (1.0 - _e(t, 5.5, 6.4))
				_xf(c, at, k)
				for i in range(12):
					var a := i * TAU / 12.0 + t * 1.6
					if sin(a) < 0.0:
						_fire(c, Vector2(cos(a) * 42.0, 14.0 + sin(a) * 9.0), 7.0 * f, t + i, 1)
				_reset(c)
		Data.LUKE:
			var aura := _e(t, 0.8, 1.6) * (1.0 - _e(t, 4.4, 5.2))
			if t > 2.1 and t < 3.2:
				aura = minf(aura * 1.5, 1.4)
			_xf(c, at, k)
			var pulse := 0.5 + 0.5 * sin(t * 6.0)
			c.draw_texture_rect(Art.puff(), Rect2(-60, 10, 120, 38), false, Color("#ff3d94", (0.15 + 0.3 * pulse) * aura))
			if aura > 0.02:
				for i in range(9):
					var a := i * TAU / 9.0 + t * 1.2
					var wob := sin(t * 9.0 + i * 1.7)
					_fire(c, Vector2(cos(a) * 24.0, 4.0 + sin(a) * 30.0 + wob * 3.0), (6.5 + wob) * aura, t + i, 2)
			_reset(c)
		Data.GON:
			if t > 3.9 and t < 4.5: # sky bolt
				_xf(c, at, k)
				var top := Vector2(2, -140)
				var pts := PackedVector2Array([top, Vector2(-8, -105), Vector2(6, -90), Vector2(-6, -60), Vector2(2, -44)])
				c.draw_polyline(pts, Color("#fff6a0"), 7.0, true)
				c.draw_polyline(pts, Color.WHITE, 3.0, true)
				_reset(c)
		Data.PHANTOM:
			if (t > 1.0 and t < 1.8) or (t > 3.2 and t < 4.0):
				var f := sin(_p(t, 1.0, 1.8) * PI) if t < 1.8 else sin(_p(t, 3.2, 4.0) * PI)
				_xf(c, at, k)
				for i in range(10):
					var a := i * 2.4 + t * 3.0
					c.draw_circle(Vector2(cos(a) * 20.0, -20.0 + sin(a * 1.3) * 28.0), 2.5 * f, Color("#d9b3ff", 0.8))
				_reset(c)
		Data.VIPER:
			if t > 3.6 and t < 5.6: # speed streaks
				var o := _e(t, 3.6, 4.0) * (1.0 - _e(t, 5.0, 5.6))
				_xf(c, at, k)
				for i in range(7):
					var y := -34.0 + i * 11.0
					var x0 := -30.0 - fposmod(t * 160.0 + i * 37.0, 60.0)
					c.draw_line(Vector2(x0, y), Vector2(x0 - 34.0, y), Color("#7fe6ff", 0.55 * o), 2.5)
				_reset(c)

static func front(c: CanvasItem, hero: int, time: float, at: Vector2, k: float, shift: Vector2, hands: PackedVector2Array) -> void:
	var t := _wrap(hero, time)
	var origin := at + shift * k
	match hero:
		Data.VIPER:
			if t > 1.0 and t < 3.6:
				var beat := fposmod(t - 1.0, 0.7)
				if beat > 0.14 and beat < 0.4:
					var tip: Vector2 = hands[1] if beat < 0.35 else hands[0]
					_xf(c, origin, k, tip)
					c.draw_circle(Vector2.ZERO, 5.0 * (1.0 - absf(beat - 0.27) * 5.0), Color("#8ef0ff", 0.8))
					_reset(c)
			if t > 3.6 and t < 5.6:
				var o := _e(t, 3.6, 4.0) * (1.0 - _e(t, 5.0, 5.6))
				_xf(c, origin, k)
				for h in [hands[0], hands[1]]:
					_fire_spark(c, h, t, Color("#7fe6ff"), o)
				_reset(c)
		Data.TITAN:
			if t > 1.8 and t < 3.2:
				var beat := fposmod(t - 1.8, 0.7)
				if beat < 0.5 and int((t - 1.8) / 0.7) % 2 == 0:
					_xf(c, origin, k, Vector2(4, -9))
					c.draw_arc(Vector2.ZERO, 8.0 + beat * 36.0, 0.0, TAU, 24, Color("#ffd27a", 0.8 * (1.0 - beat * 2.0)), 2.5)
					_reset(c)
			if t > 3.2 and t < 6.2:
				var f := _e(t, 3.2, 3.9) * (1.0 - _e(t, 5.6, 6.2))
				_xf(c, origin, k)
				for i in range(5):
					var a := i * 1.3 + t * 2.0
					c.draw_circle(Vector2(cos(a) * 46.0, sin(a) * 46.0), 2.2, Color("#fff0b0", 0.9 * f))
				_reset(c)
		Data.MEDIC:
			var up := _e(t, 0.4, 1.2) * (1.0 - _e(t, 5.0, 5.8))
			if up > 0.0:
				_xf(c, origin, k, hands[1] + Vector2(6, -2), 0.0)
				var kit := Art.medkit()
				c.draw_texture_rect(kit, Rect2(Vector2(-12, -11) * up, Vector2(24, 22) * up), false)
				_reset(c)
			if t > 2.0 and t < 5.0:
				var f := _e(t, 2.0, 2.5) * (1.0 - _e(t, 4.4, 5.0))
				_xf(c, origin, k)
				for i in range(8):
					var ph := fposmod(t * 0.7 + i * 0.125, 1.0)
					var x := -26.0 + (i % 4) * 17.0 + sin(ph * 6.0 + i) * 4.0
					var y := 20.0 - ph * 64.0
					var s := 4.0 * (1.0 - ph * 0.5)
					c.draw_rect(Rect2(x - s, y - s * 0.3, s * 2.0, s * 0.6), Color("#7dff9d", 0.85 * f))
					c.draw_rect(Rect2(x - s * 0.3, y - s, s * 0.6, s * 2.0), Color("#7dff9d", 0.85 * f))
				c.draw_arc(Vector2(0, 8), 40.0 + sin(t * 4.0) * 3.0, 0.0, TAU, 40, Color("#47db7a", 0.45 * f), 2.5)
				_reset(c)
		Data.WU:
			if t > 1.3 and t < 4.4:
				var grow := _e(t, 1.3, 2.1) * (1.0 - _e(t, 3.7, 4.4))
				_xf(c, origin, k, Vector2(0, 0))
				var blobs := [Vector3(-17, 14, 15), Vector3(0, 6, 20), Vector3(18, 14, 14), Vector3(-6, 16, 13), Vector3(10, 4, 15), Vector3(0, 20, 12)]
				for b: Vector3 in blobs:
					c.draw_circle(Vector2(b.x, b.y) * grow, b.z * grow + 1.5, Color("#1f4426"))
				for b: Vector3 in blobs:
					c.draw_circle(Vector2(b.x, b.y) * grow, b.z * grow, Color("#5fae3c"))
					c.draw_circle(Vector2(b.x - 4, b.y - 5) * grow, b.z * grow * 0.45, Color("#8ed05a"))
				if grow > 0.9 and fposmod(t, 1.2) < 0.15: # eyes peek out
					c.draw_rect(Rect2(-8, 2, 4, 5), Color("#fff6c0"))
					c.draw_rect(Rect2(5, 2, 4, 5), Color("#fff6c0"))
				_reset(c)
			if (t > 0.8 and t < 3.0) or (t > 3.6 and t < 4.8):
				_xf(c, origin, k)
				for i in range(9):
					var a := t * 2.6 + i * 0.7
					var rr := 34.0 + sin(t * 3.0 + i) * 6.0
					var lp := Vector2(cos(a) * rr, sin(a) * rr * 0.9 - 4.0)
					c.draw_set_transform_matrix(Transform2D(a * 2.0, Vector2(k, k), 0.0, origin + lp * k))
					c.draw_colored_polygon(PackedVector2Array([Vector2(-5, 0), Vector2(0, -3), Vector2(5, 0), Vector2(0, 3)]), Color("#7ccf47"))
				_reset(c)
		Data.ORI:
			if t > 0.5 and t < 6.4:
				var f := _e(t, 0.5, 1.6) * (1.0 - _e(t, 5.5, 6.4))
				_xf(c, origin, k)
				for i in range(12):
					var a := i * TAU / 12.0 + t * 1.6
					if sin(a) >= 0.0:
						_fire(c, Vector2(cos(a) * 42.0, 14.0 + sin(a) * 9.0), 7.0 * f, t + i, 1)
				for h in [hands[0], hands[1]]:
					_fire(c, h + Vector2(0, -6), 8.0 * f, t * 1.3, 1)
				_reset(c)
		Data.LUKE:
			if t > 0.8 and t < 1.8: # energy gathers in the raised fist
				var g := _e(t, 0.8, 1.4)
				_xf(c, origin, k, hands[1])
				for i in range(6):
					var a := t * 8.0 + i * 1.05
					var rr := (22.0 - fposmod(t * 30.0 + i * 5.0, 22.0)) * g
					c.draw_circle(Vector2(cos(a), sin(a)) * rr, 2.0, Color("#ffd0e6", 0.9))
				_fire(c, Vector2(0, -4), 6.0 * g, t, 2)
				_reset(c)
			if t > 2.05 and t < 3.6: # the slam: shockwave rings, cracks, light pillar and flying rock
				var u := t - 2.05
				c.draw_set_transform_matrix(Transform2D(0.0, Vector2(k, k * 0.22), 0.0, origin + Vector2(24, 28) * k))
				for ring in range(3):
					var rad := u * 230.0 - ring * 32.0
					if rad > 2.0:
						c.draw_arc(Vector2.ZERO, rad, 0.0, TAU, 44, Color("#ff4fa0", maxf(0.0, 0.9 - u * 0.7)), 5.0)
						c.draw_arc(Vector2.ZERO, rad, 0.0, TAU, 44, Color("#ffe6f2", maxf(0.0, 0.7 - u * 0.6)), 2.0)
				var rng := RandomNumberGenerator.new()
				rng.seed = 5
				for i in range(8):
					var dir := -1.0 if i % 2 == 0 else 1.0
					var length := minf(u * 260.0, 55.0 + rng.randf_range(0.0, 40.0))
					var pts := PackedVector2Array([Vector2.ZERO])
					var y := 0.0
					for j in range(1, 5):
						y += rng.randf_range(-9.0, 9.0)
						pts.append(Vector2(dir * length * j / 4.0, y))
					c.draw_polyline(pts, Color("#ffd0e6", maxf(0.0, 1.0 - u * 0.5)), 3.0)
				_reset(c)
				_xf(c, origin, k, Vector2(24, 28))
				if u < 0.8:
					var wdt := 20.0 * (1.0 - u / 0.8)
					c.draw_rect(Rect2(-wdt, -170.0, wdt * 2.0, 170.0), Color("#ff4fa0", 0.45))
					c.draw_rect(Rect2(-wdt * 0.4, -170.0, wdt * 0.8, 170.0), Color(1, 1, 1, 0.8))
					c.draw_texture_rect(Art.puff(), Rect2(-50, -40, 100, 60), false, Color(1, 0.9, 0.95, 0.8 * (1.0 - u / 0.8)))
				var rng2 := RandomNumberGenerator.new()
				rng2.seed = 31
				for i in range(9):
					var v := Vector2(rng2.randf_range(-90, 90), rng2.randf_range(-130, -50))
					var pp := v * u + Vector2(0, 220.0 * u * u)
					if pp.y < 0.0:
						var sz := rng2.randf_range(2.5, 5.0)
						c.draw_colored_polygon(PackedVector2Array([pp + Vector2(-sz, 0), pp + Vector2(0, -sz), pp + Vector2(sz, sz * 0.3)]), Color("#6a6270", maxf(0.0, 1.0 - u * 0.65)))
				_reset(c)
			if t > 2.9 and t < 4.9: # sparks rising off him
				var f := _e(t, 2.9, 3.3) * (1.0 - _e(t, 4.4, 4.9))
				_xf(c, origin, k)
				for i in range(10):
					var ph := fposmod(t * 0.9 + i * 0.1, 1.0)
					var sx := -26.0 + fposmod(i * 17.0, 52.0)
					c.draw_rect(Rect2(sx - 2.0, 26.0 - ph * 80.0 - 2.0, 4.0, 4.0), Color("#ffb0d6", (1.0 - ph) * f))
				_reset(c)
		Data.INVI:
			if t > 1.0 and t < 3.6:
				var f := _e(t, 1.0, 1.4) * (1.0 - _e(t, 3.0, 3.6))
				_xf(c, origin, k)
				var sweep := fposmod(t * 1.4, 1.0) * 70.0 - 40.0
				c.draw_rect(Rect2(-24, sweep, 48, 3), Color("#e8f4ff", 0.55 * f))
				for i in range(6):
					var gx := -22.0 + fposmod(i * 37.0 + t * 20.0, 44.0)
					var gy := -34.0 + fposmod(i * 29.0 + t * 12.0, 66.0)
					c.draw_circle(Vector2(gx, gy), 1.6, Color("#ffffff", 0.9 * f))
				if t > 1.9 and t < 2.9: # two glinting eyes
					c.draw_rect(Rect2(3, -26, 4, 3), Color("#e8f4ff", 0.9))
					c.draw_rect(Rect2(12, -26, 4, 3), Color("#e8f4ff", 0.9))
				_reset(c)
		Data.GON:
			if t > 1.6 and t < 3.9:
				var f := _e(t, 1.6, 2.6)
				_xf(c, origin, k)
				_bolt(c, hands[0], hands[1], t, f)
				_reset(c)
			if t > 3.6 and t < 5.4:
				var f := _e(t, 3.6, 4.1) * (1.0 - _e(t, 4.6, 5.4))
				_xf(c, origin, k)
				c.draw_texture_rect(Art.puff(), Rect2(-44, -60, 88, 100), false, Color("#ffe84a", 0.5 * f))
				for h in [hands[0], hands[1]]:
					_bolt(c, h, h + Vector2(0, -26), t, f)
				_reset(c)
			if t > 4.0 and t < 4.5:
				_xf(c, origin, k)
				c.draw_texture_rect(Art.puff(), Rect2(-60, -70, 120, 120), false, Color(1, 1, 0.8, 0.6 * (1.0 - _p(t, 4.0, 4.5))))
				_reset(c)
		Data.PHANTOM:
			pass
		Data.AVA:
			_ava_front(c, t, origin, k, hands)
		Data.RISH:
			_rish_front(c, t, origin, k, hands)
		Data.SG:
			_sg_front(c, t, origin, k, hands)
		Data.GABA:
			_gaba_front(c, time, origin, k)

## Gaba: an icy ring sweeps out from the raised paw, ice shards and snowflakes hang in the air, then melt away.
static func _gaba_front(c: CanvasItem, time: float, origin: Vector2, k: float) -> void:
	var t := fposmod(time, 7.0)
	var ice := Color(0.6, 0.88, 1.0)
	if t > 1.6 and t < 6.2:
		for ring in range(3):
			var p := _p(t, 1.6 + ring * 0.3, 3.6 + ring * 0.3)
			if p <= 0.0 or p >= 1.0:
				continue
			var r := p * (70.0 + ring * 14.0) * k
			c.draw_arc(origin, r, 0.0, TAU, 48, Color(ice, (1.0 - p) * 0.9), 3.0 * k)
			c.draw_arc(origin, r * 0.94, 0.0, TAU, 48, Color(1, 1, 1, (1.0 - p) * 0.5), 1.5 * k)
		var hold := _p(t, 2.6, 3.4) * (1.0 - _p(t, 5.2, 6.2))
		for i in range(14): # shards standing in a ring
			var a := TAU * i / 14.0 + 0.2
			var d := Vector2(cos(a) * 62.0, sin(a) * 18.0 + 10.0) * k
			var hgt := (10.0 + float(i % 3) * 6.0) * k * hold
			var base := origin + d
			c.draw_colored_polygon(PackedVector2Array([base + Vector2(-3.0 * k, 0), base + Vector2(0, -hgt), base + Vector2(3.0 * k, 0)]), Color(ice, 0.85 * hold))
		for i in range(10):
			var life := fposmod(time * 0.35 + i * 0.1, 1.0)
			var sp := origin + Vector2(sin(i * 2.3) * 54.0 * k, (28.0 - life * 70.0) * k)
			var g := 3.0 * k
			c.draw_line(sp - Vector2(g, 0), sp + Vector2(g, 0), Color(1, 1, 1, (1.0 - life) * 0.9 * hold), 1.2)
			c.draw_line(sp - Vector2(0, g), sp + Vector2(0, g), Color(1, 1, 1, (1.0 - life) * 0.9 * hold), 1.2)

static func _fire_spark(c: CanvasItem, p: Vector2, t: float, col: Color, f: float) -> void:
	for i in range(3):
		var a := t * 9.0 + i * 2.1
		c.draw_line(p, p + Vector2(cos(a), sin(a)) * 9.0 * f, col, 2.0)

static func _bolt(c: CanvasItem, a: Vector2, b: Vector2, t: float, f: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(t * 14.0)
	for strand in range(2):
		var pts := PackedVector2Array([a])
		var segs := 6
		for i in range(1, segs):
			var u := float(i) / segs
			var perp := (b - a).orthogonal().normalized()
			pts.append(a.lerp(b, u) + perp * rng.randf_range(-7.0, 7.0) * f)
		pts.append(b)
		c.draw_polyline(pts, Color("#fff27a", 0.9 * f), 3.0 - strand, true)
		c.draw_polyline(pts, Color(1, 1, 1, f), 1.2, true)

static func _heart(c: CanvasItem, r: float, col: Color) -> void:
	c.draw_circle(Vector2(-r * 0.5, -r * 0.3), r * 0.55, col)
	c.draw_circle(Vector2(r * 0.5, -r * 0.3), r * 0.55, col)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-r * 1.02, -r * 0.05), Vector2(r * 1.02, -r * 0.05), Vector2(0, r * 1.15)]), col)

static func _ava_front(c: CanvasItem, t: float, origin: Vector2, k: float, hands: PackedVector2Array) -> void:
	var r: Vector2 = hands[1]
	var l: Vector2 = hands[0]
	# the bottle, from the moment she pulls it out until it smashes
	if t > 1.3 and t < 6.15:
		var grow := _e(t, 1.3, 1.7)
		var ang := 0.0
		var level := 1.0
		if t > 1.6 and t < 2.6:
			ang = lerpf(0.0, -1.9, _e(t, 1.6, 2.6))
		elif t >= 2.6 and t < 4.4:
			var d := _p(t, 2.6, 4.4)
			ang = -1.9 - 0.35 * d
			level = 1.0 - 0.72 * d
		elif t >= 4.4 and t < 5.2:
			ang = lerpf(-2.25, 0.0, _e(t, 4.4, 5.2))
			level = 0.28
		elif t >= 5.2:
			ang = lerpf(0.0, -0.5, _e(t, 5.2, 5.9)) if t < 5.9 else lerpf(-0.5, 0.7, _e(t, 5.9, 6.15))
			level = 0.28
		_bottle(c, origin, k, r + Vector2(0, -2), ang, level, grow)
		if t > 2.7 and t < 4.4: # bubbles in the bottle and gulps
			_xf(c, origin, k, r)
			var bub := fposmod(t * 3.0, 1.0)
			c.draw_circle(Vector2(5 + bub * 4.0, 4.0 - bub * 8.0), 1.4, Color(1, 1, 1, 0.7))
			_reset(c)
			_xf(c, origin, k, Vector2(6, -14))
			var gulp := sin(t * 7.0)
			if gulp > 0.6:
				c.draw_circle(Vector2.ZERO, 1.8, Color("#ffd89a", 0.8))
			_reset(c)
	# smash: shards, droplets and a short flare on the ground
	if t > 6.15 and t < 7.4:
		var u := t - 6.15
		_xf(c, origin, k, Vector2(24, 28))
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		for i in range(12):
			var v := Vector2(rng.randf_range(-70, 70), rng.randf_range(-95, -30))
			var p := v * u + Vector2(0, 150.0 * u * u)
			if p.y > 0.0:
				p.y = 0.0
			var fade := 1.0 - _p(t, 6.4, 7.4)
			if i % 3 == 0:
				c.draw_circle(p, 1.8, Color("#ffb63a", fade))
			else:
				var s := rng.randf_range(2.0, 3.6)
				c.draw_colored_polygon(PackedVector2Array([p + Vector2(-s, 0), p + Vector2(0, -s * 1.4), p + Vector2(s, s * 0.2)]), Color("#e8c36a", fade))
		if u < 0.7:
			_fire(c, Vector2(0, -4), 6.0 * (1.0 - u / 0.7), t, 0)
			c.draw_arc(Vector2.ZERO, u * 40.0, PI, TAU, 14, Color("#ffd27a", 0.7 * (1.0 - u / 0.7)), 2.5)
		_reset(c)
	# two fireballs rise into her hands, then she throws them
	if t > 6.9 and t < 11.0:
		var grow := _e(t, 6.9, 7.9)
		if t < 9.0:
			_xf(c, origin, k)
			_fire(c, l + Vector2(0, -10), 14.0 * grow, t, 0)
			_fire(c, r + Vector2(0, -10), 14.0 * grow, t + 1.3, 0)
			_reset(c)
		else:
			var u := t - 9.0
			var life := _p(t, 9.0, 10.4)
			if life < 1.0:
				_xf(c, origin, k)
				var starts := [Vector2(26, -24), Vector2(30, -20)]
				var vels := [Vector2(250, -150), Vector2(300, 10)]
				for i in range(2):
					var p0: Vector2 = starts[i]
					var v: Vector2 = vels[i]
					for trail in range(5, -1, -1):
						var uu := maxf(0.0, u - trail * 0.045)
						var pp := p0 + v * uu + Vector2(0, 90.0 * uu * uu)
						var rr := lerpf(14.0, 5.0, uu / 1.4) * (1.0 - trail * 0.12)
						_fire(c, pp, rr * (1.0 - life * 0.6), t + i * 1.1 + trail * 0.3, 0)
				_reset(c)

static func _rish_front(c: CanvasItem, t: float, origin: Vector2, k: float, hands: PackedVector2Array) -> void:
	var l: Vector2 = hands[0]
	var r: Vector2 = hands[1]
	# a pistol in each hand, then it dissolves into green flame
	if t > 0.8 and t < 2.4:
		var show := _e(t, 0.8, 1.2) * (1.0 - _e(t, 1.6, 2.4))
		var tex := Art.gun_texture(Data.PISTOL)
		for hand in [l, r]:
			c.draw_set_transform_matrix(Transform2D(-0.12, Vector2(k, k) * (0.75 * show + 0.05), 0.0, origin + (hand + Vector2(2, -2)) * k))
			c.draw_texture_rect(tex, Rect2(-14, -13, 60, 26), false, Color(1, 1, 1, show))
		_reset(c)
	var burn := _e(t, 1.5, 2.2)
	if t > 1.5 and t < 4.3:
		var fade := 1.0 - _e(t, 4.0, 4.3)
		_xf(c, origin, k)
		_fire(c, l + Vector2(2, -8), 11.0 * burn * fade, t, 3)
		_fire(c, r + Vector2(2, -8), 11.0 * burn * fade, t + 1.1, 3)
		_reset(c)
	if t > 4.3 and t < 4.5: # last bit of flame between the hands before the snap
		_xf(c, origin, k)
		_fire(c, (l + r) * 0.5 + Vector2(0, -8), 12.0 * (1.0 - _p(t, 4.3, 4.5)), t, 3)
		_reset(c)
	if t > 4.45 and t < 7.0: # the burst and the green flaming label
		var u := t - 4.45
		var at := Vector2(24, -26)
		_xf(c, origin, k, at)
		if u < 0.5:
			var f := u / 0.5
			c.draw_arc(Vector2.ZERO, 6.0 + f * 40.0, 0.0, TAU, 28, Color("#6bff9a", 1.0 - f), 4.0)
			c.draw_arc(Vector2.ZERO, 3.0 + f * 24.0, 0.0, TAU, 24, Color("#eaffd0", 1.0 - f), 2.0)
			for i in range(8):
				var a := i * TAU / 8.0 + 0.3
				_fire(c, Vector2(cos(a), sin(a)) * (6.0 + f * 36.0), 5.0 * (1.0 - f), t + i, 3)
		_reset(c)
		var rise := minf(u * 40.0, 34.0)
		var alpha := 1.0 - _e(t, 6.2, 7.0)
		var pop := minf(1.0, u * 5.0)
		var label_at := origin + (at + Vector2(10, -16 - rise)) * k
		var font := ThemeDB.fallback_font
		var size := int(15.0 * k * (0.6 + 0.4 * pop))
		c.draw_set_transform_matrix(Transform2D.IDENTITY)
		c.draw_string_outline(font, label_at + Vector2(-size * 1.1, 0), "HP +", HORIZONTAL_ALIGNMENT_LEFT, -1, size, int(size * 0.28), Color("#0e3a1c", alpha))
		c.draw_string(font, label_at + Vector2(-size * 1.1, 0), "HP +", HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("#7dff9d", alpha))
		_xf(c, origin, k)
		for i in range(5): # green flames licking the label
			var fx := at.x + 10.0 - 22.0 + i * 11.0
			var wob := sin(t * 12.0 + i * 1.7)
			_fire(c, Vector2(fx, at.y - 16.0 - rise - 11.0 + wob), (3.6 + wob * 0.6) * alpha * pop, t + i, 3)
		_reset(c)

static func _sg_ball(c: CanvasItem, p: Vector2, r: float, col: Color, t: float) -> void:
	c.draw_texture_rect(Art.puff(), Rect2(p - Vector2(r, r) * 2.2, Vector2(r, r) * 4.4), false, Color(col, 0.5))
	c.draw_circle(p, r, col)
	c.draw_circle(p, r * 0.55, Color(1, 1, 0.9))
	c.draw_arc(p, r * 1.3, t * 5.0, t * 5.0 + 2.2, 12, Color(col, 0.9), 1.6)

static func _sg_front(c: CanvasItem, t: float, origin: Vector2, k: float, hands: PackedVector2Array) -> void:
	var l: Vector2 = hands[0]
	var r: Vector2 = hands[1]
	_xf(c, origin, k)
	var red := Color("#ff3b30")
	var yellow := Color("#ffd23f")
	var orange := Color("#ff8a1f")
	if t > 0.9 and t < 3.6: # yellow in the left hand, red in the right, growing then drawing together
		var grow := _e(t, 0.9, 2.0)
		_sg_ball(c, l + Vector2(0, -12), 3.0 + 7.0 * grow, yellow, t)
		_sg_ball(c, r + Vector2(0, -12), 3.0 + 7.0 * grow, red, t)
	elif t >= 3.6 and t < 4.4: # they spiral into each other
		var u := _e(t, 3.6, 4.4)
		var mid := (l + r) * 0.5 + Vector2(0, -14)
		var a := t * 18.0
		_sg_ball(c, mid + Vector2.from_angle(a) * 9.0 * (1.0 - u), 10.0 - 3.0 * u, yellow, t)
		_sg_ball(c, mid - Vector2.from_angle(a) * 9.0 * (1.0 - u), 10.0 - 3.0 * u, red, t)
	if t > 4.2 and t < 4.6: # the merge flash
		c.draw_texture_rect(Art.puff(), Rect2(Vector2(5, -40), Vector2(60, 60)), false, Color(1, 0.95, 0.7, 0.9 * (1.0 - _p(t, 4.2, 4.6))))
	if t >= 4.4 and t < 6.2: # supreme orange with a little lightning
		var big := 12.0 + 5.0 * _e(t, 4.4, 5.2) + 2.0 * sin(t * 14.0)
		var at := (l + r) * 0.5 + Vector2(0, -16)
		_sg_ball(c, at, big, orange, t)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(t * 16.0)
		for i in range(5):
			var a := rng.randf() * TAU
			var pts := PackedVector2Array([at, at + Vector2.from_angle(a) * big * 1.1 + Vector2(rng.randf_range(-3, 3), rng.randf_range(-3, 3)), at + Vector2.from_angle(a + rng.randf_range(-0.6, 0.6)) * big * 1.9])
			c.draw_polyline(pts, Color("#fff0a0"), 1.8)
	if t >= 6.0 and t < 6.7: # burst
		var u := _p(t, 6.0, 6.7)
		var at := Vector2(17, -32)
		c.draw_arc(at, 10.0 + u * 70.0, 0.0, TAU, 32, Color(orange, 1.0 - u), 5.0)
		c.draw_arc(at, 6.0 + u * 44.0, 0.0, TAU, 28, Color("#fff0a0", 1.0 - u), 2.5)
		c.draw_texture_rect(Art.puff(), Rect2(at - Vector2(50, 50), Vector2(100, 100)), false, Color(1, 0.8, 0.4, 0.6 * (1.0 - u)))
	if t >= 6.7 and t < 8.8: # T-pose with a glowing orange aura and a tiny orb in each hand
		var f := _e(t, 6.7, 7.2) * (1.0 - _e(t, 8.4, 8.8))
		c.draw_texture_rect(Art.puff(), Rect2(Vector2(-48, -62), Vector2(96, 100)), false, Color(1, 0.6, 0.2, 0.28 * f))
		_sg_ball(c, l + Vector2(0, -3), 3.0 * f, yellow, t)
		_sg_ball(c, r + Vector2(0, -3), 3.0 * f, red, t)
	_reset(c)
