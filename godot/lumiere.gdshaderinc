// Lumiere calculee par lancer de rayons (eclairage.gd) : v = part de ciel visible, b = lumiere renvoyee par le decor.
global uniform sampler2D lum_sol : filter_linear, repeat_disable;
global uniform sampler2D lum_bord : filter_linear, repeat_disable;      // r : bitume (0.5 au bord), g : soleil
global uniform sampler3D lum_air : filter_linear, repeat_disable;
global uniform sampler3D lum_renvoi : filter_linear, repeat_disable;
global uniform vec4 lum_o;
global uniform vec4 lum_t;
global uniform float lum_z;
global uniform vec3 poussiere;
global uniform vec4 oeil_vue;      // la camera, et jusqu'ou le decor s'efface quand il cache la voiture du joueur
bool cache_vue(vec3 m, vec3 c) { return oeil_vue.w > 0.0 && m.y > 1.3 && distance(m, oeil_vue.xyz) < oeil_vue.w && distance(c, oeil_vue.xyz) < 0.3; }      // c : la camera qui dessine ; les reflets et les ombres gardent tout
float lum_dedans(vec2 u) { vec2 e = min(u, 1.0 - u); return clamp(min(e.x, e.y) * 14.0, 0.0, 1.0) * lum_o.w; }
void jour(vec3 m, vec3 n, out float v, out vec3 b) {      // point et normale du monde
	v = 1.0; b = vec3(0.0); if (lum_o.w < 0.5) return;
	vec3 u = (m + n * 1.1 - lum_o.xyz) / vec3(lum_t.y, lum_t.z, lum_t.w); float d = lum_dedans(u.xz) * smoothstep(1.0, 0.85, u.y); if (d <= 0.0) return; u.y = clamp(u.y, 0.04, 0.96);
	vec4 a = textureLod(lum_air, u, 0.0), r = textureLod(lum_renvoi, u, 0.0); float ouvert = max(0.5 + 0.5 * n.y, 0.12);
	v = mix(1.0, clamp((a.w + 2.0 * dot(a.xyz, n)) / ouvert, 0.06, 1.0), d); v = 0.14 + 0.86 * pow(v, 1.25); b = r.rgb * max(1.0 + 2.0 * r.a * n.y, 0.25) * d * 1.8;
}
void jour_sol(vec2 m, out float v, out vec3 b, out float s) {
	v = 1.0; b = vec3(0.0); s = 1.0; if (lum_o.w < 0.5) return; vec2 u = (m - lum_o.xz) / vec2(lum_t.x, lum_z); float d = lum_dedans(u); if (d <= 0.0) return;
	vec4 a = textureLod(lum_sol, u, 0.0); v = 0.26 + 0.74 * pow(mix(1.0, a.a, d), 1.35);      // jamais noir : on doit lire la piste a l'ombre
	 b = a.rgb * d * 2.0; s = mix(1.0, textureLod(lum_bord, u, 0.0).g, d);
}
float bord_piste(vec2 m) { return lum_o.w < 0.5 ? -1.0 : textureLod(lum_bord, (m - lum_o.xz) / vec2(lum_t.x, lum_z), 0.0).r; }
