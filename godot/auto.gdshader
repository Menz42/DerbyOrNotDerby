shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "commun.gdshaderinc"
#include "lumiere.gdshaderinc"
// Nouvelle carrosserie. UV.x : la matiere. Repere de la voiture : avant = -Y, haut = -Z.
uniform sampler3D champ : filter_linear, repeat_disable;       // deplacement de la tole
uniform sampler3D plis : filter_linear, repeat_enable;         // facettes : pente et hauteur
uniform sampler2D art_g : source_color, filter_linear_mipmap_anisotropic, repeat_disable;      // dessins des portieres, tels que sur le disque
uniform sampler2D art_g0 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D art_d : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D art_d0 : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 pose_g = vec4(0.0, 1.0, 0.0, 1.0);      // y, hauteur -> image
uniform vec4 pose_d = vec4(0.0, 1.0, 0.0, 1.0);
uniform vec3 toit : source_color = vec3(0.8);
uniform vec3 capot : source_color = vec3(0.6);
uniform vec3 haut_aile : source_color = vec3(0.5);     // les deux tons des ailes
uniform vec3 bas_aile : source_color = vec3(0.3);
uniform vec3 combi : source_color = vec3(0.5, 0.05, 0.04);
uniform float feux = 1.5;
uniform float allumes = 0.0;
uniform float crasse = 0.0;
uniform float graine = 0.0;
const vec3 MINI = vec3(-1.05, -2.55, -1.30), TAILLE = vec3(2.10, 5.20, 1.35), N = vec3(10.0, 22.0, 7.0);
vec3 ou(vec3 p) { return ((p - MINI) / TAILLE * (N - 1.0) + 0.5) / N; }
varying vec3 repos; varying vec3 monde; varying float choc; varying flat float genre;
void vertex() {
	repos = VERTEX; genre = floor(UV.x + 0.5); vec4 d = textureLod(champ, ou(VERTEX), 0.0); vec3 n = NORMAL; const float PS = 0.07;
	if (IN_SHADOW_PASS || d.w < 0.002) { VERTEX += d.xyz; choc = 0.0; monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; } else {
	vec3 a = (textureLod(champ, ou(VERTEX + vec3(PS, 0, 0)), 0.0).xyz - d.xyz) / PS, b = (textureLod(champ, ou(VERTEX + vec3(0, PS, 0)), 0.0).xyz - d.xyz) / PS, c = (textureLod(champ, ou(VERTEX + vec3(0, 0, PS)), 0.0).xyz - d.xyz) / PS;
	choc = smoothstep(0.012, 0.16, d.w); bool dedans = genre > 5.5 && genre < 6.5 || genre > 7.5 && genre < 11.5; if (dedans) { d.xyz *= 0.5; choc *= 0.3; }
	float h = (textureLod(plis, VERTEX * 1.25, 0.0).a - 0.5) * 6.0;
	VERTEX += d.xyz + n * (h - 0.4) * 0.022 * choc; NORMAL = normalize(n - vec3(dot(a, n), dot(b, n), dot(c, n)) * (dedans ? 0.0 : 1.0)); monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
}
vec3 dessin(sampler2D fin, sampler2D orig, vec4 k, vec2 p) {      // l'image couvre la portiere ; au-dela, les deux tons des ailes
	vec2 s = vec2(textureSize(orig, 0)), u = vec2(k.x + k.y * p.x, k.z + k.w * p.y), m = 1.0 / s, c = clamp(u, m, 1.0 - m); float hors = smoothstep(0.0, 5.0, max(abs(u.x - 0.5) - 0.5, abs(u.y - 0.5) - 0.5) * s.x + 5.0), w = fwidth(p.y) + 0.004;
	vec4 a = deux(fin, orig, c); return mix(a.rgb / max(a.a, 0.2), mix(bas_aile, haut_aile, smoothstep(0.545 - w, 0.545 + w, p.y)), hors);
}
void fragment() {
	vec3 r = repos, n0 = NORMAL; float haut = -r.z, fin = fwidth(r.x) + fwidth(r.y) + fwidth(r.z), pr = clamp(1.25 - fin * 9.0, 0.0, 1.0); vec2 p = abs(r.x) > 0.60 ? r.yz : r.xy; p += graine;
	if (choc > 0.01) {      // plis nets de la tole
		vec3 g = (textureLod(plis, r * 1.25, 0.0).rgb - 0.5) * 24.0 * 1.25 * 0.022 + (pr > 0.0 ? (textureLod(plis, r * 3.1 + 0.4, 0.0).rgb - 0.5) * 24.0 * 0.018 * pr : vec3(0.0)); g *= choc; vec3 v = (VIEW_MATRIX * MODEL_MATRIX * vec4(g, 0.0)).xyz; NORMAL = normalize(NORMAL - (v - dot(v, NORMAL) * NORMAL));
	}
	int k = int(genre + 0.5); vec3 c = vec3(0.02); float rug = 0.6, met = 0.0, ver = 0.0, lum = 1.0; bool peint = k == 0 || k == 1 || k == 16;
	float t1 = bruit(p * 5.0) * 0.5 + bruit(p * 13.0) * 0.3 + bruit(p * 37.0) * 0.2, t2 = bruit(p * 2.2 + 30.0) * 0.55 + bruit(p * 8.0 + 11.0) * 0.45;
	if (peint) {
		c = k == 16 ? toit : k == 1 && haut > 0.62 ? capot : r.x < 0.0 ? dessin(art_g, art_g0, pose_g, vec2(r.y, haut)) : dessin(art_d, art_d0, pose_d, vec2(r.y, haut));
		rug = 0.34; ver = 1.0;
		if (lisse > 0.5 && pr > 0.0) {
			float ray = bruit(vec2(p.x * 2.2 + p.y * 1.5, p.y * 60.0)) * 0.5 + bruit(vec2(p.x * 6.0 - p.y * 7.0, p.y * 150.0 + p.x * 30.0)) * 0.5, us = t1 * 0.75 + ray * 0.25 + choc * 0.15 + smoothstep(0.42, 0.22, haut) * 0.04 - 0.05;
			float ap = smoothstep(0.735, 0.75, us) * pr, nu = smoothstep(0.80, 0.83, us) * pr, ro = nu * smoothstep(0.48, 0.62, t2);
			c *= 1.0 - 0.25 * choc * t2; c = mix(c, vec3(0.20, 0.19, 0.185), ap); c = mix(c, vec3(0.20), nu); c = mix(c, vec3(0.16, 0.060, 0.022), ro); rug = mix(rug, 0.55, ap); rug = mix(rug, 0.80, ro); met = nu * (1.0 - ro) * 0.6; ver = 1.0 - ap; NORMAL = normalize(NORMAL + n0 * 0.0);
		}
	} else if (k == 3) { float ro = smoothstep(0.70 - choc * 0.10, 0.78 - choc * 0.10, t1) * pr; c = mix(vec3(0.60, 0.60, 0.59), vec3(0.15, 0.06, 0.025), ro); met = 1.0 - ro; rug = mix(0.16 + 0.20 * t2, 0.85, ro); }
	else if (k == 13) { c = vec3(0.75); met = 1.0; rug = 0.18; }
	else if (k == 4) { c = vec3(0.60, 0.61, 0.60); rug = 0.06; ver = 1.0; EMISSION = vec3(1.0, 0.86, 0.62) * allumes * 5.0 * (1.0 - choc); vec2 q = fract(r.xz * 34.0) - 0.5; c *= 0.62 + 0.5 * smoothstep(0.5, 0.0, abs(q.x)); }
	else if (k == 5) { c = vec3(0.30, 0.008, 0.006); rug = 0.12; ver = 1.0; EMISSION = vec3(1.0, 0.045, 0.025) * feux * 0.45 * (1.0 - 0.7 * choc); }
	else if (k == 6) { c = vec3(0.42, 0.27, 0.02); rug = 0.4; }
	else if (k == 7) { c = vec3(0.42, 0.41, 0.40); met = 0.9; rug = 0.35; }
	else if (k == 12) { c = mix(vec3(0.26, 0.20, 0.16), vec3(0.14, 0.055, 0.02), t2); met = 0.6; rug = 0.5; }
	else if (k == 9) { c = mix(vec3(0.72), combi, step(abs(r.x + 0.31), 0.022)); rug = 0.16; ver = 1.0; }
	else if (k == 10) { c = vec3(0.004); rug = 0.05; ver = 1.0; }
	else if (k == 11) { c = combi * 0.8; rug = 0.9; }
	bool dedans = !peint && k != 3 && k != 4 && k != 5; if (dedans && abs(r.x) < 0.75) lum = mix(0.30, 1.0, smoothstep(0.55, 1.05, haut)); if (peint && !FRONT_FACING) { c = vec3(0.030); rug = 0.8; ver = 0.0; met = 0.0; lum = 0.5; }
	if (k != 10 && lisse > 0.5) {      // boue et poussiere : un peu au depart, beaucoup a la fin
		float bas = smoothstep(0.62, 0.12, haut), s = clamp((bas * 0.80 + 0.22) * (0.22 + crasse) * smoothstep(0.80 - crasse * 0.45 - bas * 0.18, 0.95 - crasse * 0.35 - bas * 0.18, t1 * 0.6 + t2 * 0.4 + bas * 0.30), 0.0, 0.85) * (k == 11 || k == 9 ? 0.4 : 1.0);
		c = mix(c, poussiere * (0.45 + 0.6 * t1), s); rug = mix(rug, 0.95, s); ver *= 1.0 - s; met *= 1.0 - s; EMISSION *= 1.0 - 0.8 * s;
	}
	ALBEDO = c; ROUGHNESS = rug; METALLIC = met; SPECULAR = 0.5; CLEARCOAT = ver; CLEARCOAT_ROUGHNESS = 0.05 + 0.2 * choc;
	float v; vec3 b; jour(monde, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), v, b); AO = v * lum * mix(0.45, 1.0, smoothstep(0.05, 0.70, monde.y)); AO_LIGHT_AFFECT = dedans ? 0.6 : 0.0; EMISSION += c * b * lum;
}
