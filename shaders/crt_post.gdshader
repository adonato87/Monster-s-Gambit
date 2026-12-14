// Subtle CRT/pixel post-process (KAN-031): scanlines, slight chromatic fringe, vignette.
// No geometric distortion, so what you see stays where you click.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float scanline_strength = 0.08;
uniform float fringe = 0.0006;
uniform float vignette = 0.35;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col;
	col.r = texture(screen_tex, uv + vec2(fringe, 0.0)).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - vec2(fringe, 0.0)).b;
	float line = 0.5 + 0.5 * sin(FRAGCOORD.y * 3.14159);
	col *= 1.0 - scanline_strength * line;
	vec2 d = uv - 0.5;
	col *= 1.0 - vignette * dot(d, d) * 1.6;
	COLOR = vec4(col, 1.0);
}
