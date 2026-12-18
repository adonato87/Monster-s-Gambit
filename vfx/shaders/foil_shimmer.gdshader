// Foil shimmer (KAN-119; ref: balatro_02_joker_tilt_shimmer): a soft holographic band sweeps
// diagonally across the card every few seconds. Drawn additively on an overlay that uses the card's
// own texture only as a mask, so the card art itself is never changed. Pixel-snapped to the art.
shader_type canvas_item;
render_mode blend_add;

uniform float period = 3.4;      // seconds between sweeps
uniform float sweep = 0.9;       // seconds a sweep takes
uniform float phase = 0.0;       // per-card offset so cards don't sweep in lockstep
uniform float strength = 0.32;
uniform vec2 art_px = vec2(96.0, 144.0);

vec3 hue(float h) {
	return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	vec2 uv = (floor(UV * art_px) + 0.5) / art_px;     // one value per art pixel
	vec4 tex = texture(TEXTURE, uv);
	float t = mod(TIME + phase, period) / sweep;        // 0..1 while sweeping, >1 resting
	float d = uv.x * 0.8 + uv.y * 0.6;                  // diagonal position 0..1.4
	float centre = mix(-0.35, 1.75, clamp(t, 0.0, 1.0));
	float band = (t <= 1.0) ? smoothstep(0.17, 0.0, abs(d - centre)) : 0.0;
	float glint = 0.06 * (0.5 + 0.5 * sin(TIME * 1.7 + d * 9.0 + phase));  // faint idle sheen
	vec3 c = mix(vec3(1.0), hue(d * 0.9 + TIME * 0.15), 0.55);
	COLOR = vec4(c * (band * strength + glint * strength), tex.a);
}
