extends RefCounted
## The RED BRUTE hulk: one drawing used in matches and in story cut scenes.

const Art := preload("res://scripts/art.gd")

static func draw(c: CanvasItem, o: Vector2, dir: float, ph: float, punch_vis: float, slam_vis: float, rage: bool, hurt: bool, scale: float, clock: float, frozen := false, charging := false) -> void:
	var foot := o.y + 28.0
	if scale != 1.0:
		c.draw_set_transform(Vector2(o.x, foot) * (1.0 - scale), 0.0, Vector2(scale, scale))
	var red := Color("#d2231f") if not rage else Color("#ff2a1c")
	var dark := Color("#8f1512")
	var hi := Color("#f0483c")
	var ink := Art.INK
	if rage or charging:
		c.draw_texture_rect(Art.puff(), Rect2(o + Vector2(-110, -130), Vector2(220, 240)), false, Color(1.0, 0.15, 0.1, 0.4 + 0.15 * sin(clock * 12.0)))
	c.draw_texture_rect(Art.puff(), Rect2(o.x - 46.0, foot - 8.0, 92.0, 16.0), false, Color(0, 0, 0, 0.35))
	if hurt:
		red = red.lightened(0.35)
	# legs
	for side in [-1.0, 1.0]:
		var sw := sin(ph + (0.0 if side < 0.0 else PI)) * 12.0
		var hip := Vector2(o.x + side * 15.0, o.y - 2.0)
		var kn := Vector2(o.x + side * 17.0 + sw * 0.6, o.y + 14.0)
		var ft := Vector2(o.x + side * 17.0 + sw, foot - 5.0)
		c.draw_line(hip, kn, ink, 27.0, true)
		c.draw_line(kn, ft, ink, 25.0, true)
		c.draw_line(hip, kn, Color("#26242e"), 23.0, true)
		c.draw_line(kn, ft, Color("#26242e"), 21.0, true)
		c.draw_line(kn + Vector2(-4, 2), kn + Vector2(5, 7), red, 5.0, true)
		c.draw_rect(Rect2(ft.x - 15.0 + dir * 3.0, foot - 13.0, 30.0, 13.0), ink)
		c.draw_rect(Rect2(ft.x - 13.0 + dir * 3.0, foot - 11.0, 26.0, 9.0), Color("#1a1a20"))
	# torso
	var top := o.y - 74.0
	var body := PackedVector2Array([Vector2(o.x - 46.0, top), Vector2(o.x + 46.0, top), Vector2(o.x + 27.0, o.y - 2.0), Vector2(o.x - 27.0, o.y - 2.0)])
	c.draw_colored_polygon(body, ink)
	var inner := PackedVector2Array([Vector2(o.x - 43.0, top + 3.0), Vector2(o.x + 43.0, top + 3.0), Vector2(o.x + 25.0, o.y - 5.0), Vector2(o.x - 25.0, o.y - 5.0)])
	c.draw_colored_polygon(inner, red)
	c.draw_colored_polygon(PackedVector2Array([Vector2(o.x - 40.0, top + 5.0), Vector2(o.x - 2.0, top + 5.0), Vector2(o.x - 4.0, top + 30.0), Vector2(o.x - 34.0, top + 24.0)]), hi)
	c.draw_colored_polygon(PackedVector2Array([Vector2(o.x + 2.0, top + 5.0), Vector2(o.x + 40.0, top + 5.0), Vector2(o.x + 34.0, top + 24.0), Vector2(o.x + 4.0, top + 30.0)]), hi)
	c.draw_line(Vector2(o.x, top + 8.0), Vector2(o.x, o.y - 8.0), dark, 3.0)
	for k in range(3):
		c.draw_line(Vector2(o.x - 14.0 + k * 2.0, top + 38.0 + k * 9.0), Vector2(o.x + 14.0 - k * 2.0, top + 38.0 + k * 9.0), dark, 2.5)
	c.draw_line(Vector2(o.x - 30.0, top + 12.0), Vector2(o.x - 20.0, top + 24.0), Color("#c8c8d0"), 3.0) # scar
	c.draw_rect(Rect2(o.x - 28.0, o.y - 16.0, 56.0, 14.0), ink)
	c.draw_rect(Rect2(o.x - 26.0, o.y - 14.0, 52.0, 10.0), Color("#1d1d24"))
	c.draw_circle(Vector2(o.x, o.y - 9.0), 7.0, Color("#d9dce6"))
	# arms: swing while walking, punch forward, raise for the slam
	for side in [-1.0, 1.0]:
		var sh := Vector2(o.x + side * 46.0, top + 10.0)
		var fist := Vector2(o.x + side * 58.0, o.y - 8.0 + sin(ph + (PI if side < 0.0 else 0.0)) * 8.0)
		if side == dir and punch_vis > 0.0:
			fist = Vector2(o.x + dir * (40.0 + 62.0 * punch_vis), top + 30.0)
		if slam_vis > 0.0:
			fist = Vector2(o.x + side * 34.0, top - 26.0 + (1.0 - slam_vis) * 90.0)
		var el := sh.lerp(fist, 0.5) + Vector2(side * 12.0, 8.0)
		c.draw_line(sh, el, ink, 30.0, true)
		c.draw_line(el, fist, ink, 27.0, true)
		c.draw_line(sh, el, red, 26.0, true)
		c.draw_line(el, fist, red, 23.0, true)
		c.draw_line(sh + Vector2(-3, -5), el + Vector2(-2, -4), hi, 6.0, true)
		c.draw_line(el.lerp(fist, 0.55) + Vector2(-9, 0), el.lerp(fist, 0.55) + Vector2(9, 0), Color("#26242e"), 7.0, true)
		c.draw_circle(fist, 17.0, ink)
		c.draw_circle(fist, 14.5, red)
		c.draw_circle(fist + Vector2(-4, -4), 5.0, hi)
		c.draw_circle(sh, 20.0, ink)
		c.draw_circle(sh, 17.0, red)
	# head
	var hd := Vector2(o.x + dir * 4.0, top - 13.0)
	c.draw_circle(hd, 21.0, ink)
	c.draw_circle(hd, 18.5, red)
	c.draw_colored_polygon(PackedVector2Array([hd + Vector2(-19, -4), hd + Vector2(-14, -22), hd + Vector2(0, -26), hd + Vector2(14, -22), hd + Vector2(19, -4), hd + Vector2(8, -13), hd + Vector2(-8, -12)]), Color("#15131a"))
	c.draw_line(hd + Vector2(dir * 2.0, -8.0), hd + Vector2(dir * 17.0, -4.0), ink, 4.0, true)
	c.draw_line(hd + Vector2(dir * 2.0, -8.0), hd + Vector2(dir * -13.0, -4.0), ink, 4.0, true)
	c.draw_circle(hd + Vector2(dir * 10.0, -1.0), 3.6, Color("#fff2a0"))
	c.draw_circle(hd + Vector2(dir * -3.0, -1.0), 3.6, Color("#fff2a0"))
	c.draw_rect(Rect2(hd.x + dir * 3.0 - 9.0, hd.y + 8.0, 18.0, 5.0), Color("#f2f2f2"))
	c.draw_line(Vector2(hd.x + dir * 3.0 - 9.0, hd.y + 10.5), Vector2(hd.x + dir * 3.0 + 9.0, hd.y + 10.5), ink, 1.5)
	if frozen:
		c.draw_rect(Rect2(o.x - 62.0, top - 42.0, 124.0, foot - top + 46.0), Color(0.55, 0.85, 1.0, 0.42))
		c.draw_rect(Rect2(o.x - 62.0, top - 42.0, 124.0, foot - top + 46.0), Color(0.85, 0.96, 1.0, 0.9), false, 4.0)
		for k in range(6):
			var ix := o.x - 50.0 + k * 20.0
			c.draw_colored_polygon(PackedVector2Array([Vector2(ix, top - 42.0), Vector2(ix + 12.0, top - 42.0), Vector2(ix + 6.0, top - 64.0 + (k % 3) * 8.0)]), Color(0.8, 0.95, 1.0, 0.85))
	if scale != 1.0:
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
