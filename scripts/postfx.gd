extends CanvasLayer
## Bloom + colour grading, faked with one full-screen shader (the compatibility renderer has no glow).
## Bright, saturated things (flames, ice glow, snow sparkle, lasers) bleed light; the picture gets a
## slightly cooler, punchier grade. quality 0 = off, 1 = grading + light bloom, 2 = full.

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength = 0.9;
uniform float threshold = 0.62;
uniform float radius = 7.0;
uniform float contrast = 1.08;
uniform float saturation = 1.15;
uniform vec3 tint = vec3(0.96, 1.0, 1.06);
uniform int taps = 12;

vec3 bright(vec2 uv) {
	vec3 c = texture(screen_tex, uv).rgb;
	float l = max(c.r, max(c.g, c.b));
	float k = clamp((l - threshold) / (1.0 - threshold), 0.0, 1.0);
	return c * k;
}

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 base = texture(screen_tex, SCREEN_UV).rgb;
	vec3 glow = vec3(0.0);
	float total = 0.0;
	for (int i = 0; i < 12; i++) {
		if (i >= taps) { break; }
		float a = float(i) * 2.399963;
		float r = sqrt((float(i) + 0.5) / float(taps));
		vec2 o = vec2(cos(a), sin(a)) * r * radius;
		float w = 1.0 - r * 0.6;
		glow += bright(SCREEN_UV + o * px * 2.0) * w;
		total += w;
	}
	glow /= max(total, 0.001);
	vec3 c = base + glow * strength;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(lum), c, saturation);
	c = (c - 0.5) * contrast + 0.5;
	c *= tint;
	COLOR = vec4(c, 1.0);
}
"""

static func make_material(quality: int) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	apply_quality(m, quality)
	return m

static func apply_quality(m: ShaderMaterial, quality: int) -> void:
	m.set_shader_parameter("taps", 6 if quality <= 1 else (12 if quality == 2 else 16))
	m.set_shader_parameter("radius", 5.0 if quality <= 1 else (7.0 if quality == 2 else 9.0))
	m.set_shader_parameter("strength", 0.6 if quality <= 1 else (0.95 if quality == 2 else 1.2))

## A full-screen rect that applies the effect to whatever is drawn under it.
static func make_rect(quality: int, soft := false) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.material = make_material(quality)
	if soft: # bright pictures: only the very brightest bleeds, so the picture does not wash out
		(r.material as ShaderMaterial).set_shader_parameter("threshold", 0.9)
		(r.material as ShaderMaterial).set_shader_parameter("strength", 0.4)
	return r

var rect: ColorRect
var want := true

func _init() -> void:
	layer = 1
	rect = make_rect(2)
	add_child(rect)
	visible = false

## Turn the in-game effect on or off (graphics LOW disables it).
func set_state(enabled: bool, quality: int) -> void:
	want = enabled and quality > 0
	apply_quality(rect.material, quality)
