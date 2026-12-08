extends RefCounted
## Procedural cartoon art. Everything is drawn in code, no image assets.

const Data := preload("res://scripts/data.gd")
const INK := Color("#1d2226")
const SKIN := Color("#d6a47e")

static func soldier(c: CanvasItem, pos: Vector2, aim: Vector2, tint: Color, band: Color, weapon: int, helmet: int, stride: float, jet: bool, clock: float, scale := 1.0) -> void:
	var f := 1.0 if aim.x >= 0.0 else -1.0
	var cloth := tint.lerp(Color("#59644b"), 0.3)
	c.draw_set_transform(pos, 0.0, Vector2(scale, scale))
	# jetpack
	c.draw_rect(Rect2(-f * 15 - 7, -15, 14, 28), INK)
	c.draw_rect(Rect2(-f * 15 - 5, -13, 10, 24), Color("#76827a"))
	if jet:
		var flick := 12.0 + absf(sin(clock * 31.0)) * 10.0
		c.draw_colored_polygon(PackedVector2Array([Vector2(-f * 15 - 6, 13), Vector2(-f * 15 + 6, 13), Vector2(-f * 15, 13 + flick)]), Color("#f6963c"))
		c.draw_colored_polygon(PackedVector2Array([Vector2(-f * 15 - 3, 13), Vector2(-f * 15 + 3, 13), Vector2(-f * 15, 13 + flick * 0.6)]), Color("#fff0a0"))
	# legs and boots
	for side in [-1.0, 1.0]:
		var foot := Vector2(side * 7 + side * stride, 23)
		c.draw_line(Vector2(side * 6, 8), foot, INK, 10)
		c.draw_line(Vector2(side * 6, 8), foot, cloth.darkened(0.25), 6)
		c.draw_rect(Rect2(foot.x - 6 + f * 2, 20, 12, 7), INK)
	# torso
	c.draw_colored_polygon(PackedVector2Array([Vector2(-13, -13), Vector2(13, -13), Vector2(12, 11), Vector2(-12, 11)]), INK)
	c.draw_colored_polygon(PackedVector2Array([Vector2(-10, -11), Vector2(10, -11), Vector2(9, 9), Vector2(-9, 9)]), cloth)
	c.draw_rect(Rect2(-10, 3, 20, 4), INK)
	c.draw_rect(Rect2(-4, -7, 8, 6), band)
	# head
	c.draw_circle(Vector2(0, -23), 14, INK)
	c.draw_circle(Vector2(0, -23), 11.5, SKIN)
	c.draw_circle(Vector2(f * 5, -23), 2.2, INK)
	c.draw_line(Vector2(f * 2, -16), Vector2(f * 8, -17), Color("#704b3d"), 1.5)
	match helmet % 3:
		0: # combat helmet
			c.draw_colored_polygon(PackedVector2Array([Vector2(-15, -26), Vector2(-11, -36), Vector2(0, -40), Vector2(11, -36), Vector2(15, -26)]), cloth.darkened(0.15))
			c.draw_line(Vector2(-15, -26), Vector2(15, -26), INK, 3)
			c.draw_rect(Rect2(-5, -38, 10, 4), band)
		1: # cap
			c.draw_colored_polygon(PackedVector2Array([Vector2(-12, -27), Vector2(-9, -37), Vector2(9, -37), Vector2(12, -27)]), band)
			c.draw_line(Vector2(0, -28), Vector2(f * 19, -28), INK, 4)
		2: # bandana
			c.draw_rect(Rect2(-12, -33, 24, 7), band)
			c.draw_line(Vector2(-f * 11, -30), Vector2(-f * 22, -25 + sin(clock * 9.0) * 3.0), band, 4)
	# gun and hands rotate with the aim
	var angle := aim.angle()
	c.draw_set_transform(pos + Vector2(0, -6) * scale, angle, Vector2(scale, scale * f))
	gun(c, weapon)
	c.draw_line(Vector2(-3, 0), Vector2(9, 4), INK, 8)
	c.draw_line(Vector2(-3, 0), Vector2(9, 4), cloth, 5)
	c.draw_circle(Vector2(10, 4), 4, SKIN)
	c.draw_set_transform(Vector2.ZERO)

## Draws a weapon pointing along +x at the current transform.
static func gun(c: CanvasItem, weapon: int) -> void:
	var length: float = Data.WEAPONS[weapon].len
	var metal := Color("#8b958f")
	match weapon:
		Data.ROCKET:
			c.draw_rect(Rect2(-4, -7, length + 4, 12), INK)
			c.draw_rect(Rect2(-2, -5, length, 8), Color("#5f7a4c"))
			c.draw_rect(Rect2(length - 3, -8, 5, 14), Color("#e0643c"))
		Data.SHOTGUN:
			c.draw_rect(Rect2(2, -5, length, 8), INK)
			c.draw_rect(Rect2(4, -4, length - 4, 3), metal)
			c.draw_rect(Rect2(14, 2, 11, 5), Color("#8a5a36"))
		Data.SNIPER:
			c.draw_rect(Rect2(0, -4, length, 5), INK)
			c.draw_rect(Rect2(3, -3, length - 6, 2), metal)
			c.draw_rect(Rect2(10, -10, 14, 5), INK)
			c.draw_circle(Vector2(24, -8), 2, Color("#8ed8ff"))
		Data.ASSAULT:
			c.draw_rect(Rect2(1, -5, length - 6, 8), INK)
			c.draw_rect(Rect2(length - 8, -4, 9, 4), INK)
			c.draw_rect(Rect2(4, -4, 17, 3), metal)
			c.draw_rect(Rect2(13, 2, 6, 10), INK)
		_:
			c.draw_rect(Rect2(7, -5, length, 6), INK)
			c.draw_rect(Rect2(9, -4, length - 5, 2), metal)
			c.draw_rect(Rect2(8, 0, 6, 8), INK)
