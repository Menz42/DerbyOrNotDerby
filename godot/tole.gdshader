shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "commun.gdshaderinc"
#include "lumiere.gdshaderinc"
// La couleur vient toujours de la texture d'origine ; on ne regle que la facon dont elle prend la lumiere.
uniform sampler2D orig : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D img : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rugosite = 0.8;
uniform float reflet = 0.4;
uniform float metal = 0.0;
uniform float vernis = 0.0;
uniform float relief = 0.0;      // grain du bitume et de l'herbe, dans la lumiere seulement
uniform float echelle = 14.0;
uniform float bitume = 0.0;      // enrobe : granulats, fissures, raccords
uniform float usure = 0.0;       // zones plus lisses du bitume
uniform float feux = 0.0;        // feux arriere
uniform float hausse = 0.0;     // le bitume passe au-dessus de l'herbe (meme hauteur dans le jeu)
uniform float feu_bas = 25.0;     // les feux sont au-dessus de cette ligne de texture
uniform float tole = 0.0;        // les traits du dessin (portes, capot) creusent un peu la tole
uniform sampler2D forme : filter_nearest;   // sommets du jeu : position + enfoncement, normale, normale moyenne
uniform float verre = 0.0;
uniform int genre = 0;           // 1 vitres de cote, 2 pare-brise et lunette, 3 flancs, 4 capot et coffre, 5 avant, 6 arriere
uniform vec3 cadre : source_color = vec3(0.8);      // couleur des montants (celle du toit)
uniform vec3 combi : source_color = vec3(0.5, 0.05, 0.04);
uniform vec4 ote = vec4(0.0);     // pieces arrachees : capot, coffre, porte gauche, porte droite
uniform bool porte = false;
uniform vec4 coups[14];           // impacts, repere de la voiture : ou, et de combien la tole s'enfonce (m)
uniform vec4 sens[14];            // vers ou, et rayon
uniform int nb_coups = 0;
uniform float crasse = 0.0;       // poussiere et boue de la course
#include "habitacle.gdshaderinc"
varying vec3 pose;               // point de la tole deformee, repere de la voiture
varying flat vec3 oeil;
varying vec3 monde;
varying vec3 repos;
varying float choc;
varying float frais;
float grain(vec3 p) { return bruit(p.xy + p.z * 1.7) * 0.5 + bruit(p.yz * 1.1 + 7.0 + p.x) * 0.5; }
void vertex() {
	ivec3 w = ivec3(CUSTOM0.xyz + 0.5); vec3 b = CUSTOM1.xyz;
	vec4 p0 = texelFetch(forme, ivec2(w.x, 0), 0), p1 = texelFetch(forme, ivec2(w.y, 0), 0), p2 = texelFetch(forme, ivec2(w.z, 0), 0);
	vec3 n = normalize(mat3(texelFetch(forme, ivec2(w.x, 1), 0).xyz, texelFetch(forme, ivec2(w.y, 1), 0).xyz, texelFetch(forme, ivec2(w.z, 1), 0).xyz) * b);
	vec3 s0 = texelFetch(forme, ivec2(w.x, 2), 0).xyz, s1 = texelFetch(forme, ivec2(w.y, 2), 0).xyz, s2 = texelFetch(forme, ivec2(w.z, 2), 0).xyz;
	vec3 p = mat3(p0.xyz, p1.xyz, p2.xyz) * b, s = normalize(mat3(s0, s1, s2) * b);
	repos = VERTEX; choc = smoothstep(0.015, 0.16, dot(vec3(p0.w, p1.w, p2.w), b));
	// galbe : chaque panneau bombe vers ses normales, sans fente entre voisins
	vec3 q = (p - dot(p - p0.xyz, s0) * s0) * b.x + (p - dot(p - p1.xyz, s1) * s1) * b.y + (p - dot(p - p2.xyz, s2) * s2) * b.z;
	p = mix(p, q, 0.30);
	frais = 0.0; vec3 bosse = vec3(0.0);
	for (int i = 0; i < nb_coups; i++) {      // chaque choc a laisse sa marque
		vec3 e = p - coups[i].xyz; float d = length(e * vec3(1.0, 1.0, 1.25)) / sens[i].w; if (d >= 1.0) continue;
		float k = 1.0 - d * d; k *= k; float pli = 0.72 + 0.56 * grain(repos * 5.0 + float(i) * 3.1); bosse += sens[i].xyz * coups[i].w * k * pli; frais = max(frais, k * clamp(coups[i].w * 11.0, 0.0, 1.0));
	}
	if (frais > 0.0) { p += bosse; choc = max(choc, frais * 0.85); }
	if (choc > 0.0) {      // tole froissee
		vec3 r = repos * 7.0; float g = grain(r), a = choc * 0.13;
		vec3 dg = vec3(grain(r + vec3(0.15, 0, 0)), grain(r + vec3(0, 0.15, 0)), grain(r + vec3(0, 0, 0.15))) - g;
		p += s * (g - 0.62) * a; dg = dg / 0.15 * 7.0 * a; n = normalize(n - (dg - dot(dg, n) * n));
	}
	VERTEX = p; NORMAL = n; monde = (MODEL_MATRIX * vec4(p, 1.0)).xyz; pose = p; oeil = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}
void fragment() {
	vec4 c = relief > 0.0 && lisse > 0.5 ? doux(img, UV) : deux(img, orig, UV);
	vec2 px = UV * vec2(textureSize(orig, 0));
	float bouche = 9.0;
	if (genre == 3 && !porte && abs(repos.x) > 0.66) {      // passage de roue ouvert, au meme endroit quel que soit l'etat de la tole
		vec2 q = repos.y < 0.0 ? vec2((repos.y + 1.394) / 0.391, (repos.z + 0.207) / 0.418) : vec2((repos.y - 1.327) / 0.435, (repos.z + 0.207) / 0.418);
		float d = length(q); bouche = d;
		if (d < 1.0 && q.y < 0.03) discard;
		c.rgb *= smoothstep(1.0, 1.05, d + max(q.y - 0.02, 0.0) * 50.0);
	}
	if (tole > 0.0) {
		vec2 t = 1.0 / vec2(textureSize(img, 0)); const vec3 L = vec3(0.3, 0.6, 0.1);
		float a = dot(texture(img, UV - vec2(t.x, 0) * 0.6).rgb, L), b = dot(texture(img, UV + vec2(t.x, 0) * 0.6).rgb, L);
		float e = dot(texture(img, UV - vec2(0, t.y) * 0.6).rgb, L), f = dot(texture(img, UV + vec2(0, t.y) * 0.6).rgb, L);
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX); vec2 ux = dFdx(px), uy = dFdy(px); float det = ux.x * uy.y - ux.y * uy.x;
		if (abs(det) > 1e-9) {
			vec3 T = normalize((dx * uy.y - dy * ux.y) / det), B = normalize((dy * ux.x - dx * uy.x) / det);
			vec2 g = clamp(vec2(b - a, f - e) / (a + b + e + f + 0.15) * 3.0, -0.5, 0.5) * tole * clamp(1.0 - fwidth(px.x) * 0.5, 0.0, 1.0);
			NORMAL = normalize(NORMAL - T * g.x - B * g.y);
		}
	}
	bool vitre = false; vec3 dedans = vec3(0.0); float opaque = 1.0, lampe = 0.0; vec3 creux = vec3(0.0); float noir = 0.0, chrome = 0.0;
	float fin = fwidth(repos.x) + fwidth(repos.y) + fwidth(repos.z);
	bool nue = false;
	if (genre == 4 && (repos.y < 0.4 ? ote.x : ote.y) > 0.5) {
		vec3 dir = normalize(pose - oeil); if (dir.z < 0.05) discard;
		nue = true; bool av = repos.y < 0.4; float ax = abs(repos.x);
		float b = av ? min(mix(0.70, 0.64, clamp((-repos.y - 0.76) / 1.22, 0.0, 1.0)) - ax, min(-0.80 - repos.y, repos.y + 1.95)) : min(0.66 - ax, min(repos.y - 1.68, 2.27 - repos.y));
		dedans = b > 0.0 ? soute(repos, dir, transpose(mat3(MODEL_MATRIX)) * soleil_dir, av) : c.rgb * 0.35 * amb_col;
	}
	if (porte && (repos.x < 0.0 ? ote.z : ote.w) > 0.5 && repos.y > -0.76 && repos.y < 0.60) {
		vec3 dir = normalize(pose - oeil); nue = true; if (dir.x * sign(repos.x) > -0.02) discard;
		dedans = repos.z < -0.27 && repos.y > -0.72 && repos.y < 0.56 ? habitacle(vec3(sign(repos.x) * 0.728, repos.yz), dir, transpose(mat3(MODEL_MATRIX)) * soleil_dir, combi) : vec3(0.05) * amb_col;
	}
	if (lisse > 0.5 && genre > 0) {
		vec3 r = repos; float ax = abs(r.x), sx = sign(r.x), w = 0.0045 + fin * 0.5, voit = clamp(1.3 - fin * 22.0, 0.0, 1.0);
		if (genre <= 2) {
			float d = genre == 1 ? dvitre(r.yz) : dbrise(r);      // negatif dans la vitre
			c.rgb = cadre; opaque = 1.0; float j = genre == 1 ? 0.016 : 0.024;
			vitre = d < 0.0;
			if (!vitre) { noir = 1.0 - smoothstep(j, j + fin * 0.7 + 0.001, d); }
			else {
				vec3 dir = normalize(pose - oeil); dedans = fin < 0.10 ? habitacle(r, dir, transpose(mat3(MODEL_MATRIX)) * soleil_dir, combi) : amb_col * 0.045;
				dedans *= vec3(0.50, 0.52, 0.44);      // verre fume, comme sur le dessin du jeu
				if (genre == 2) {
					float a = r.y < 0.0 ? smoothstep(-0.030, 0.0, d) : max(smoothstep(-0.030, 0.0, d), 0.0); dedans *= 1.0 - 0.9 * a;      // serigraphie du bord
					if (r.y < 0.0) {
						vec2 k = vec2(r.x, r.y); float e = min(seg(k, vec2(-0.52, -0.735), vec2(0.02, -0.60)), seg(k, vec2(0.06, -0.735), vec2(0.58, -0.60)));
						if (e < 0.009 + fin * 0.3) { vitre = false; noir = 1.0; creux.z = 0.4; }      // essuie-glaces
						dedans = mix(dedans, vec3(0.02, 0.05, 0.09) * amb_col, 0.6 * smoothstep(-0.24, -0.12, r.y));      // bandeau teinte
					}
				}
			}
		} else if (genre == 3 && ax > 0.6) {
			vec2 k = r.yz;
			if (bouche < 1.13) { float g = (bouche - 1.0) / 0.13; vec2 o = normalize(vec2(k.x < 0.0 ? k.x + 1.394 : k.x - 1.327, k.y + 0.207)); creux.yz += o * (g < 0.55 ? 0.40 : -0.25) * sin(min(g, 1.0) * PI) * voit; }      // rebord d'aile
		}
		c.rgb = mix(c.rgb, vec3(0.006), noir * (1.0 - chrome));
		if (chrome > 0.0) c.rgb = mix(c.rgb, max(c.rgb, vec3(0.35)), chrome * 0.6);
		if (creux != vec3(0.0)) NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(creux, 0.0)).xyz);
	}
	ALBEDO = c.rgb; ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = rugosite; SPECULAR = reflet; METALLIC = metal;
	CLEARCOAT = vernis * (1.0 - 0.85 * noir); CLEARCOAT_ROUGHNESS = 0.04;
	METALLIC = max(metal, chrome * 0.9); ROUGHNESS = mix(ROUGHNESS, 0.55, noir); ROUGHNESS = mix(ROUGHNESS, 0.18, chrome);
	if (nue) { ALBEDO = vec3(0.0); ROUGHNESS = 0.8; SPECULAR = 0.05; METALLIC = 0.0; CLEARCOAT = 0.0; EMISSION = dedans; }
	if (vitre) { ALBEDO = vec3(0.006); ROUGHNESS = 0.03; SPECULAR = 0.55; METALLIC = 0.0; CLEARCOAT = 0.6; EMISSION = dedans; }
	if (choc > 0.0 && !nue) {
		vec2 p = abs(repos.x) > 0.66 ? repos.yz : repos.xy; float pr = clamp(1.0 - fwidth(p.x + p.y) * 14.0, 0.15, 1.0);
		float ray = bruit(vec2(p.x * 3.0 + p.y * 1.5, p.y * 130.0)) * 0.5 + bruit(vec2(p.x * 7.0 - p.y * 9.0, p.y * 310.0 + p.x * 40.0)) * 0.5, tache = bruit(p * 6.0) * 0.6 + bruit(p * 17.0) * 0.4;
		float nu = smoothstep(1.0 - choc * 0.42, 1.10 - choc * 0.42, ray * 0.65 + tache * 0.45) * pr * (vitre || noir > 0.5 ? 0.0 : 1.0);
		ALBEDO = mix(c.rgb * (1.0 - 0.45 * choc * tache), mix(vec3(0.16, 0.16, 0.17), vec3(0.17, 0.10, 0.06), smoothstep(0.55, 0.8, tache)) * (0.6 + 0.9 * ray), nu);
		METALLIC = mix(metal, 0.75, nu); ROUGHNESS = mix(rugosite + 0.25 * choc, 0.48, nu); CLEARCOAT = vernis * (1.0 - choc * 0.6) * (1.0 - nu);
		if (lisse > 0.5 ? vitre : verre > 0.0) {      // vitre etoilee
			vec2 k = p * 13.0, ik = floor(k); float d1 = 9.0, d2 = 9.0;
			for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec2 z = ik + vec2(float(x), float(y)); float d = length(z + vec2(hash(z), hash(z + 3.7)) - k); if (d < d1) { d2 = d1; d1 = d; } else d2 = min(d2, d); }
			float fil = (1.0 - smoothstep(0.02, 0.05 + fwidth(k.x) * 1.2, d2 - d1)) * smoothstep(0.12, 0.35, choc);
			ALBEDO = mix(vitre ? vec3(0.006) : c.rgb, vec3(0.55, 0.60, 0.62), fil * 0.6); EMISSION *= 1.0 - fil * 0.8; if (vitre && choc > 0.75) SPECULAR = 0.0; ROUGHNESS = mix(rugosite, 0.6, fil); CLEARCOAT = 1.0 - fil;
		}
	}
	if (!nue && lisse > 0.5) {      // crasse : le bas de caisse, puis tout le reste au fil de la course
		vec2 p = abs(repos.x) > 0.66 ? repos.yz : repos.xy; float t = bruit(p * 3.0) * 0.55 + bruit(p * 11.0) * 0.30 + bruit(p * 34.0) * 0.15, bas = smoothstep(-0.75, -0.05, repos.z);
		float s = clamp((bas * 0.75 + 0.35) * crasse * smoothstep(0.75 - crasse * 0.5, 0.95 - crasse * 0.35, t + bas * 0.35), 0.0, 0.72) * (vitre ? 0.35 : 1.0);
		ALBEDO = mix(ALBEDO, poussiere * (0.6 + 0.5 * t), s); ROUGHNESS = mix(ROUGHNESS, 0.95, s); CLEARCOAT *= 1.0 - s; METALLIC *= 1.0 - s; EMISSION *= 1.0 - s;
	}
	if (feux > 0.0) {
		float rouge = smoothstep(0.55, 0.80, c.r / (c.r + c.g + c.b + 0.004)) * smoothstep(0.03, 0.10, c.r) * step(px.y, feu_bas);
		EMISSION = vec3(1.0, 0.06, 0.03) * sqrt(c.r) * rouge * feux; CLEARCOAT = 1.0;
	}
	EMISSION += vec3(1.0, 0.90, 0.70) * lampe * 9.0 * (1.0 - choc);
	{ float v; vec3 b; jour(monde, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), v, b); AO = v * mix(0.45, 1.0, smoothstep(0.05, 0.75, monde.y)); EMISSION += ALBEDO * b; }
}
