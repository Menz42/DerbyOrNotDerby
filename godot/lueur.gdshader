shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Phare vu de face : eclat, etoile et trait dans l'objectif, caches si quelque chose passe devant.
uniform sampler2D profondeur : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 couleur = vec3(1.0, 0.86, 0.62);
uniform float taille = 0.16;
varying flat float vu;
void vertex() {
	vec3 o = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, dir = normalize((MODELVIEW_MATRIX * vec4(0.0, -1.0, 0.0, 0.0)).xyz); float face = max(dot(dir, normalize(-o)), 0.0); vec4 c = PROJECTION_MATRIX * vec4(o, 1.0); vu = 0.0;
	if (c.w > 0.5) {
		vec2 u = c.xy / c.w * 0.5 + 0.5; float n = 0.0;
		for (int i = 0; i < 6; i++) { float a = float(i) * 1.0472; float z = textureLod(profondeur, u + vec2(cos(a), sin(a)) * 0.0025, 0.0).r; vec4 q = INV_PROJECTION_MATRIX * vec4(c.xy / c.w, z, 1.0); n += -q.z / q.w > -o.z - 0.35 ? 1.0 : 0.0; }
		vu = n / 6.0 * pow(face, 5.0) * smoothstep(110.0, 30.0, -o.z);
	}
	float r = taille * (0.35 + 0.65 * vu); c.xy += VERTEX.xy * 2.0 * r * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * c.w * vec2(2.2, 1.0); POSITION = vu > 0.01 ? c : vec4(2.0, 2.0, 2.0, 1.0); UV = VERTEX.xy * 2.0;
}
void fragment() {
	vec2 p = UV * vec2(2.2, 1.0); float l = length(p), bord = smoothstep(1.0, 0.4, max(abs(UV.x), abs(UV.y)));
	float f = 0.020 / (l * l + 0.012) * smoothstep(1.0, 0.1, l) + exp(-abs(p.y) * 38.0) * exp(-abs(p.x) * 2.4) * 0.5 + pow(abs(sin(atan(p.y, p.x) * 3.0)), 40.0) * exp(-l * 7.0) * 0.4;
	ALBEDO = couleur * f * vu * bord * 1.3; ALPHA = 1.0;
}
