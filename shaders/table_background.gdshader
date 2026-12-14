// Placeholder table background for the first playable: slow, dithered, low-contrast waves in a
// Wilderness palette. KAN-031 replaces this with the full animated background.
shader_type canvas_item;

uniform vec4 color_a : source_color = vec4(0.09, 0.14, 0.11, 1.0);
uniform vec4 color_b : source_color = vec4(0.16, 0.22, 0.15, 1.0);
uniform vec4 color_c : source_color = vec4(0.23, 0.17, 0.11, 1.0);
uniform float speed = 0.05;
uniform float pixel_size = 4.0;

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int idx = i.x + i.y * 4;
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return float(m[idx]) / 16.0 - 0.5;
}

void fragment() {
	vec2 px = floor(FRAGCOORD.xy / pixel_size);
	vec2 uv = px * pixel_size / vec2(1280.0, 720.0);
	float t = TIME * speed;
	float w = sin(uv.x * 3.0 + t * 6.0 + sin(uv.y * 4.0 - t * 4.0)) * 0.5 + 0.5;
	w += sin(uv.y * 5.0 - t * 5.0 + cos(uv.x * 2.0 + t * 3.0)) * 0.25;
	w = clamp(w * 0.7 + bayer4(px) * 0.25, 0.0, 1.0);
	vec3 col = mix(color_a.rgb, color_b.rgb, smoothstep(0.2, 0.8, w));
	float vign = distance(uv, vec2(0.6, 0.45));
	col = mix(col, color_c.rgb * 0.6, smoothstep(0.45, 0.95, vign + bayer4(px + 2.0) * 0.08));
	COLOR = vec4(col, 1.0);
}
