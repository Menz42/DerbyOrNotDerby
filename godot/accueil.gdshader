shader_type canvas_item;
// Fond du menu : bitume sombre, faisceaux de projecteurs et braises. Tout est calcule.
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 a = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0), p = UV * a; vec3 c = mix(vec3(0.030, 0.031, 0.040), vec3(0.012, 0.012, 0.016), UV.y);
	for (int i = 0; i < 4; i++) { vec2 o = vec2(a.x * (0.62 + 0.13 * float(i)), -0.08), d = p - o; float g = atan(d.x, d.y) + 0.25 * sin(TIME * 0.18 + float(i) * 1.7) + 0.12; c += vec3(1.0, 0.52, 0.16) * 0.085 * smoothstep(0.11, 0.0, abs(g)) * exp(-length(d) * 1.1); }
	float f = n(p * 3.0 + vec2(TIME * 0.05, -TIME * 0.10)) * 0.6 + n(p * 7.0 + vec2(-TIME * 0.04, -TIME * 0.16)) * 0.4; c += vec3(0.42, 0.20, 0.09) * f * f * 0.22 * smoothstep(0.35, 1.05, UV.y);
	for (int i = 0; i < 3; i++) { float k = 9.0 + 5.0 * float(i); vec2 q = p * k + vec2(sin(TIME * 0.4 + float(i)) * 0.4, TIME * (0.7 + 0.3 * float(i))); vec2 g = floor(q); float r = h(g + float(i) * 7.0); vec2 e = fract(q) - 0.5 - 0.35 * vec2(r - 0.5, h(g.yx) - 0.5); c += vec3(1.0, 0.45, 0.10) * step(0.94, r) * smoothstep(0.055, 0.0, length(e)) * (0.5 + 0.5 * sin(TIME * 6.0 + r * 60.0)) * smoothstep(0.1, 0.9, UV.y); }
	COLOR = vec4(c + (h(FRAGCOORD.xy) - 0.5) / 200.0, 1.0);
}
