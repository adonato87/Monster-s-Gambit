// Animated table background (KAN-031): a slow swirl of domain-warped "paint", quantised into a few
// palette bands, pixelated and ordered-dithered. Palette uniforms are set per Act by game.gd.
shader_type canvas_item;

uniform vec4 col_dark : source_color = vec4(0.07, 0.11, 0.09, 1.0);
uniform vec4 col_mid : source_color = vec4(0.13, 0.21, 0.15, 1.0);
uniform vec4 col_light : source_color = vec4(0.24, 0.31, 0.18, 1.0);
uniform vec4 col_accent : source_color = vec4(0.36, 0.25, 0.14, 1.0);
uniform float speed = 0.35;
uniform float swirl = 2.2;
uniform float pixel_size = 4.0;
uniform vec2 resolution = vec2(1280.0, 720.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return float(m[i.x + i.y * 4]) / 16.0 - 0.5;
}

void fragment() {
	vec2 px = floor(FRAGCOORD.xy / pixel_size);
	vec2 uv = (px * pixel_size - 0.5 * resolution) / resolution.y;
	float t = TIME * speed;
	// swirl: rotate more near the centre, slowly over time
	float r = length(uv);
	float ang = atan(uv.y, uv.x) + swirl * exp(-r * 1.6) * sin(t * 0.21) + t * 0.05;
	vec2 p = vec2(cos(ang), sin(ang)) * r * 2.4;
	// domain warp for a painted, flowing look
	vec2 q = vec2(fbm(p + vec2(0.0, t * 0.30)), fbm(p + vec2(5.2, -t * 0.25)));
	float v = fbm(p + 2.2 * q + vec2(t * 0.12, 0.0));
	v = clamp(v + bayer4(px) * 0.09, 0.0, 1.0);
	// quantise into bands
	vec3 col = col_dark.rgb;
	col = mix(col, col_mid.rgb, step(0.40, v));
	col = mix(col, col_light.rgb, step(0.58, v));
	col = mix(col, col_accent.rgb, step(0.72, v) * 0.85);
	// darken edges so the table reads as lit from the centre
	float vign = smoothstep(0.55, 1.15, r + bayer4(px + 1.0) * 0.06);
	col *= 1.0 - vign * 0.55;
	COLOR = vec4(col, 1.0);
}
