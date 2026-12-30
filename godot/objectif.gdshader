shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Reflets du soleil dans l'objectif. Le soleil est cherche dans la profondeur de l'image : un gradin, un arbre ou une voiture le cache.
uniform sampler2D profondeur : hint_depth_texture, filter_nearest, repeat_disable;
global uniform vec3 soleil_dir;
global uniform vec3 soleil_col;
uniform float force = 1.0;
varying flat vec2 astre; varying flat float vu; varying flat float forme;
void vertex() {
	vec4 c = PROJECTION_MATRIX * vec4((VIEW_MATRIX * vec4(soleil_dir, 0.0)).xyz, 0.0); forme = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y; vu = 0.0; astre = vec2(0.0);
	if (c.w > 0.0) {
		astre = c.xy / c.w; vec2 u = astre * 0.5 + 0.5; float n = 0.0;
		for (int i = 0; i < 24; i++) { float r = sqrt((float(i) + 0.5) / 24.0) * 0.020, a = float(i) * 2.39996; vec2 p = u + vec2(cos(a) / forme, sin(a)) * r; if (p.x > 0.0 && p.x < 1.0 && p.y > 0.0 && p.y < 1.0) n += textureLod(profondeur, p, 0.0).r <= 0.0000001 ? 1.0 : 0.0; }
		vu = n / 24.0 * smoothstep(1.25, 0.85, max(abs(astre.x), abs(astre.y)));
	}
	POSITION = vu * force > 0.002 ? vec4(VERTEX.xy, 1.0, 1.0) : vec4(2.0, 2.0, 2.0, 1.0); UV = VERTEX.xy;
}
float rond(vec2 p, vec2 o, float r, float bord) { float d = length((p - o) * vec2(forme, 1.0)) / r; return smoothstep(1.0, 1.0 - bord, d) * (0.45 + 0.55 * d * d); }
void fragment() {
	vec2 p = UV, a = astre, d = (p - a) * vec2(forme, 1.0); float l = length(d), an = atan(d.y, d.x); vec3 c = vec3(0.0);
	float etoile = pow(abs(sin(an * 4.0 + 0.4)), 60.0) * exp(-l * 5.5) + 0.6 * pow(abs(sin(an * 7.0 + 1.3)), 90.0) * exp(-l * 9.0);
	c += vec3(1.0, 0.93, 0.80) * (0.030 / (l * l * 9.0 + 0.05) * exp(-l * 1.6) + etoile * 0.35 + exp(-abs(d.y) * 90.0) * exp(-abs(d.x) * 1.7) * 0.16);
	c += vec3(rond(p, a, 0.60, 0.05) - rond(p, a, 0.585, 0.05), rond(p, a, 0.59, 0.05) - rond(p, a, 0.575, 0.05), rond(p, a, 0.58, 0.05) - rond(p, a, 0.565, 0.05)) * 0.05;
	c += vec3(0.55, 0.85, 0.40) * rond(p, a * 0.45, 0.055, 0.25) * 0.045 + vec3(0.95, 0.55, 0.25) * rond(p, a * 0.20, 0.10, 0.15) * 0.030 + vec3(0.35, 0.55, 1.0) * rond(p, -a * 0.25, 0.045, 0.3) * 0.060;
	c += vec3(rond(p, -a * 0.52, 0.170, 0.08), rond(p, -a * 0.53, 0.163, 0.08), rond(p, -a * 0.54, 0.156, 0.08)) * vec3(0.9, 0.6, 1.0) * 0.022 + vec3(0.4, 1.0, 0.75) * rond(p, -a * 0.80, 0.075, 0.2) * 0.035 + vec3(1.0, 0.5, 0.35) * rond(p, -a * 1.15, 0.28, 0.05) * 0.016;
	ALBEDO = c * soleil_col / 2.5 * vu * force; ALPHA = 1.0;
}
