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
uniform float beton = 0.0;      // murets : grain, salissures en bas, traces de pare-chocs
uniform int terre = 0;          // 0 herbe, 1 sable, 2 eau
uniform float gradins = 0.0;
global uniform sampler2DArray details : repeat_enable, filter_linear_mipmap_anisotropic;      // roche, feuilles, brique, enduit, tole, bois...
uniform float fine = -2.0;      // matiere fine du decor ; -1 : roche ou feuilles selon la couleur ; -2 : aucune
uniform float maille = 3.0;
uniform float vigueur = 0.5;
global uniform sampler2D foule : filter_linear_mipmap;
global uniform vec4 ambiance;
global uniform vec2 centre;     // tribunes : de vrais rangs de spectateurs
uniform float usure = 0.0;       // zones plus lisses du bitume
uniform float feux = 0.0;        // feux arriere
uniform float hausse = 0.0;     // le bitume passe au-dessus de l'herbe (meme hauteur dans le jeu)
uniform float feu_bas = 25.0;     // les feux sont au-dessus de cette ligne de texture
uniform vec4 trou = vec4(0.0);   // passage de roue ouvert : centre et demi-axes, en pixels de texture
uniform float envers = 0.0;      // panneau de carrosserie arrache : l'interieur est nu
uniform float tole = 0.0;        // les traits du dessin (portes, capot) creusent un peu la tole
float seg2(vec2 p, vec2 a, vec2 b) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)); }
varying vec3 monde;
void vertex() {
	VERTEX += (inverse(MODEL_MATRIX) * vec4(0.0, hausse, 0.0, 0.0)).xyz;
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (cache_vue(monde, CAMERA_POSITION_WORLD)) discard;
	vec4 c = relief > 0.0 && lisse > 0.5 ? (bitume > 0.0 ? texture(img, UV) : vec4(1.0)) : deux(img, orig, UV);
	vec2 px = UV * vec2(textureSize(orig, 0));
#ifdef TROUS
	if (trou.z > 0.0) {
		vec2 q = (px - trou.xy) / trou.zw; float d = dot(q, q);
		if (d < 1.0 && q.y < 0.03) discard;
		c.rgb = mix(c.rgb, max(c.rgb, vec3(0.03)), 1.0) * smoothstep(1.0, 1.10, d + max(q.y - 0.02, 0.0) * 50.0);
	}
#endif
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
	vec3 dfin = vec3(0.5); vec2 sfin = vec2(0.0); vec3 ndf = vec3(0.0);
	if (fine > -1.5 && lisse > 0.5) {      // ce que l'image de 1995 ne pouvait pas montrer : la vraie matiere, a l'echelle du monde
		vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, an = abs(n); vec2 p = an.y > 0.75 ? monde.xz : an.x > an.z ? vec2(monde.z, -monde.y) : vec2(monde.x, -monde.y); vec2 q = p / maille;
		if (fine < 0.0) {
			vec3 r = texture(details, vec3(q, 0.0)).rgb, f = texture(details, vec3(q * 1.9 + 0.3, 1.0)).rgb, r2 = texture(details, vec3(q.yx * 4.7, 0.0)).rgb, f2 = texture(details, vec3(q.yx * 6.1, 1.0)).rgb;
			vec2 jj = (mix(r.rg, f.rg, 0.5) - 0.5) * 5.0 / vec2(textureSize(orig, 0)); vec4 net = deux(img, orig, UV + jj); vec3 large = textureLod(img, UV + jj, 2.6).rgb; c = vec4(mix(large, net.rgb, 0.42), net.a);
			float vert = smoothstep(-0.10, 0.14, (large.g - large.r) / (large.g + large.r + 0.02) + 0.05); dfin = mix(r, f, vert); vec3 d2 = mix(r2, f2, vert); sfin = (dfin.rg - 0.5) * 1.5 + (d2.rg - 0.5) * 0.8;
			c.rgb *= (0.18 + 1.64 * dfin.b) * (0.50 + 1.0 * d2.b);
		} else {
			dfin = texture(details, vec3(q, fine)).rgb; vec3 d2 = texture(details, vec3(q.yx * 3.3 + 0.2, fine == 2.0 ? 3.0 : fine)).rgb; sfin = ((dfin.rg - 0.5) + (d2.rg - 0.5) * 0.5) * vigueur;
			c.rgb = mix(c.rgb, uni(img, UV, c.rgb), 0.85) * mix(vec3(1.0), vec3((0.30 + 1.40 * dfin.b) * (0.72 + 0.56 * d2.b)), vigueur);
		}
		ndf = an.y > 0.75 ? vec3(sfin.x, 0.0, sfin.y) : an.x > an.z ? vec3(0.0, -sfin.y, sfin.x) : vec3(sfin.x, -sfin.y, 0.0); NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(ndf, 0.0)).xyz);
	}
	ALBEDO = c.rgb;
#ifdef TROUS
	ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = 0.5;
#endif
	ROUGHNESS = rugosite; SPECULAR = reflet; METALLIC = metal;
	CLEARCOAT = vernis; CLEARCOAT_ROUGHNESS = 0.04;
	if (relief > 0.0) {
		vec2 m = monde.xz, pente; vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		if (lisse > 0.5 && bitume > 0.0) {
			vec4 a = texture(grain_bitume, m / 1.6), b = texture(grain_bitume_l, vec2(m.y, -m.x) / 5.3 + 0.37);
			vec3 l = texture(grand, m / 24.0).rgb; float gros = l.g, us = smoothstep(0.35, 0.8, l.b), fis = l.r;
			vec3 u = uni(img, UV, c.rgb); float moy = dot(u, vec3(0.33)); u = mix(vec3(moy), u, 0.55) + vec3(0.050, 0.047, 0.045) * smoothstep(0.13, 0.02, moy);      // un bitume tres sombre reste lisible a l'ombre
			
			pente = ((a.rg - 0.5) * 1.3 + (b.rg - 0.5) * 0.5) * (1.0 - 0.45 * us);
			ALBEDO = u * (0.70 + 0.44 * gros) * (0.18 + 1.10 * a.b + 0.54 * b.b) * (1.0 - 0.5 * fis);
			ROUGHNESS = clamp(rugosite - usure * us - 0.10 * (a.a - 0.4) + fis * 0.2, 0.25, 1.0); AO = 0.75 + 0.25 * smoothstep(0.0, 0.4, a.a); AO_LIGHT_AFFECT = 0.4;
			float bo = bord_piste(m); if (bo >= 0.0) {      // la terre et les gravillons s'accumulent au bord
				float nz = bruit(m * 1.7) * 0.5 + bruit(m * 5.3) * 0.3 + bruit(m * 19.0) * 0.2, te = smoothstep(0.42, 0.62, (1.0 - bo) * 1.15 + (nz - 0.5) * 0.75 + (a.b - 0.5) * 0.25);
				vec4 gr = texture(grain_beton, m / 0.55); ALBEDO = mix(ALBEDO, poussiere * (0.35 + 1.1 * gr.b) * (0.75 + 0.5 * nz), te * 0.85); pente = mix(pente, (gr.rg - 0.5) * 1.6, te); ROUGHNESS = mix(ROUGHNESS, 0.98, te);
			}
		} else if (lisse > 0.5) {
			float om = 1.0; ROUGHNESS = 0.92;
			if (terre == 2) {
				vec4 a = texture(grain_beton, m / 11.0 + TIME * vec2(0.010, 0.006)), b = texture(grain_beton, m.yx / 6.3 - TIME * vec2(0.008, 0.012)); pente = (a.rg + b.rg - 1.0) * 1.5;
				ALBEDO = textureLod(img, UV, 4.0).rgb * 0.55; ROUGHNESS = 0.08; SPECULAR = 0.6;
			} else if (terre == 1) ALBEDO = sable(calme(img, UV), m, pente, om);
			else ALBEDO = herbe(calme(img, UV), m, pente, om);
			float bo = terre == 2 ? 0.0 : bord_piste(m); if (bo > 0.01) {      // terre battue le long du bitume
				float nz = bruit(m * 1.3 + 9.0) * 0.55 + bruit(m * 4.1) * 0.3 + bruit(m * 15.0) * 0.15, te = smoothstep(0.46, 0.66, bo * 1.35 + (nz - 0.5) * 0.9); vec4 gr = texture(grain_bitume, m / 0.9); ALBEDO = mix(ALBEDO, poussiere * (0.30 + 1.1 * gr.b) * (0.8 + 0.4 * nz), te * 0.9); pente = mix(pente, (gr.rg - 0.5) * 1.2, te); om = mix(om, 1.0, te);
			}
			AO = om; AO_LIGHT_AFFECT = 0.55;
		} else pente = vec2(0.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(n + vec3(pente.x, 0.0, pente.y)), 0.0)).xyz);
	}
	if (beton > 0.0 && lisse > 0.5) {
		vec3 n = abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); vec2 p = n.y > 0.6 ? monde.xz : n.x > n.z ? monde.zy : monde.xy; float pr = clamp(1.0 - fwidth(p.x + p.y) * 14.0, 0.0, 1.0);
		vec4 gr = texture(grain_beton, p / 1.5), g3 = texture(grain_beton, p.yx / 4.1 + 0.2); float t = bruit(p * vec2(1.4, 3.0)) * 0.6 + bruit(p * vec2(5.0, 9.0)) * 0.4;
		c.rgb = uni(img, UV, c.rgb); ALBEDO = c.rgb; float g = gr.b * 0.65 + g3.b * 0.35;
		vec2 pe = (gr.rg - 0.5) * 1.2 + (g3.rg - 0.5) * 0.6; vec3 dn = n.y > 0.6 ? vec3(pe.x, 0, pe.y) : n.x > n.z ? vec3(0, pe.y, pe.x) : vec3(pe, 0); NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(dn, 0.0)).xyz);
		float ecl = smoothstep(0.73, 0.76, bruit(p * 3.1 + 20.0) * 0.55 + bruit(p * 11.0) * 0.30 + bruit(p * 31.0) * 0.15) * pr;      // peinture ecaillee
		ALBEDO = mix(ALBEDO, vec3(0.33, 0.32, 0.30), ecl * 0.7);
		float frot = smoothstep(0.62, 0.80, bruit(vec2(p.x * 0.7, p.y * 38.0)) * 0.55 + bruit(vec2(p.x * 2.6, p.y * 80.0)) * 0.45) * smoothstep(0.10, 0.30, monde.y) * smoothstep(0.85, 0.60, monde.y) * (1.0 - n.y);
		ALBEDO *= (0.35 + 1.30 * g) * (0.86 + 0.26 * t) * mix(0.62, 1.0, smoothstep(0.0, 0.32, monde.y + t * 0.16 - 0.06)) * (1.0 - 0.62 * frot);
		ROUGHNESS = clamp(rugosite + 0.12 * (g - 0.5), 0.2, 1.0);
	}
	if (gradins > 0.0 && lisse > 0.5) {
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), t = normalize(cross(vec3(0, 1, 0), n) + vec3(1e-4, 0, 0)), h = cross(n, t); if (h.y < 0.0) h = -h;
		vec3 vue = normalize(monde - CAMERA_POSITION_WORLD), de = normalize(vec3(-n.x, 0.0, -n.z) + vec3(1e-5, 0, 0)); if (dot(de, h) < 0.0) de = -de;
		// rangees reglees sur la hauteur et sur la texture : continues d'une facette a l'autre dans les tribunes courbes
		vec2 ux = dFdx(UV), uy = dFdy(UV); float det = ux.x * uy.y - ux.y * uy.x; vec3 du = (dFdx(monde) * uy.y - dFdy(monde) * ux.y) / (abs(det) > 1e-12 ? det : 1e-12);
		float large = length(du), nb = 16.0 * exp2(round(log2(clamp(large / 7.8, 0.12, 8.0)))), pasx = large / nb; bool droit = abs(du.y) < 0.25 * large && nb < 400.0; if (dot(du, t) < 0.0) t = -t;
		if (!droit) pasx = 0.51;
		vec2 p = vec2(droit ? UV.x * nb : dot(monde, t) / 0.51, monde.y / (0.86 * 0.55)); float f = max(fwidth(p.x), fwidth(p.y)), pres = smoothstep(1.1, 0.35, f);
		vec3 loin = textureLod(img, UV, 3.6).rgb; ALBEDO = mix(loin, c.rgb, 0.55);
		if (pres > 0.0) {
			// spectateurs : images de vrais personnages (foule.png), debout, deux rangees visibles a la fois
			float dh = max(dot(vue, de), 0.18), face = clamp(abs(dot(vue, de)) / max(length(vue.xz), 0.1), 0.45, 1.0), clair = dot(textureLod(img, vec2(0.5), 8.0).rgb, vec3(0.33)), lum = 0.35 + 1.3 * clair;
			float niv = clamp(log2(max(f * pasx, 1e-5) * 160.0), 0.0, 4.5), chaud = ambiance.x; vec2 vc = monde.xz - centre; float da = atan(vc.y, vc.x) - ambiance.y, vague = exp(-da * da * 26.0) * step(-PI, ambiance.y);
			vec3 z = vec3(0.30, 0.31, 0.33) * clair * 1.2;
			{ float yf = (p.y - ceil(p.y)) * 0.473 + (ceil(p.y) - p.y) * 0.55 * vue.y / dh + 0.74; z *= 0.25 + 0.9 * smoothstep(0.0, 0.7, yf); }
			vec3 avant = vec3(0.0); float reste = 1.0;      // du premier rang vers le fond : on s'arrete des que c'est couvert
			for (int j = 1; j >= 0 && reste > 0.04; j--) {
				float R = ceil(p.y) - float(j), fu = (R - p.y) * 0.55, yy = (p.y - R) * 0.473 + fu * vue.y / dh + 0.74, xx = p.x + fu * dot(vue, t) / dh / pasx + 0.5 * mod(R, 2.0);
				if (yy > 1.25 || yy < -0.14) continue;
				for (int i = 1; i >= 0 && reste > 0.04; i--) {
					vec2 id = vec2(floor(xx - 0.5) + float(i), R); float r = hash(id * 0.731 + 3.1), r2 = hash(id.yx * 1.37 + 9.2), r3 = hash(id + 41.7);
					if (r3 > 0.95) continue;
					bool pan = r3 > 0.915; float gr1 = 0.93 + 0.13 * r2; vec2 q = vec2((xx - id.x - 0.5) * pasx * face + (r - 0.5) * 0.10, yy) / gr1; if (abs(q.x) > 0.432 && !pan) continue;
					float hu = hash(id * 2.13 + floor(TIME * 0.22 + r * 5.0)), saut = max(0.0, sin(TIME * (3.0 + 3.0 * r + 3.0 * chaud) + r2 * 30.0)) * (r2 > 0.7 - 0.5 * chaud ? 0.04 + 0.08 * chaud : 0.006) + vague * 0.16;
					float at = r3 < 0.06 ? 7.0 : hu < 0.42 - 0.3 * chaud ? step(0.6, r) : hu < 0.68 ? 2.0 + step(0.5, fract(TIME * (2.6 + r) + r2)) : hu < 0.80 ? 6.0 : hu < 0.90 - 0.4 * chaud ? 0.0 : 4.0 + step(0.5, fract(TIME * (1.1 + 0.6 * r) + r2));
					if (vague > 0.3 || pan) at = 4.0 + step(0.5, fract(TIME * (0.7 + r) + r2)) * (pan ? 0.0 : 1.0);
					q.y -= saut / gr1; if (fract(r * 13.7) > 0.5) q.x = -q.x;
					vec3 cp1 = vec3(0.0); float ca = 0.0;
					vec2 k = vec2(q.x / 0.9 + 0.5, (1.11 - q.y) / 1.25);
					float va = floor(fract(r2 * 17.3) * 8.0);
					if (k.x > 0.02 && k.x < 0.98 && k.y > 0.01 && k.y < 0.995) {
						vec4 g = textureLod(foule, (vec2(at, va) + k) / 8.0, niv); vec3 pal = textureLod(orig, vec2(r, r2), 0.0).rgb; if (min(pal.r, pal.b) > pal.g * 1.8 + 0.02) pal = vec3(0.10, 0.16, 0.34); float l = dot(pal, vec3(0.33));
						vec3 col = clamp(mix(vec3(l), pal, 1.35), 0.02, 1.0) * 1.05 + clair * 0.08, peau = mix(vec3(0.66, 0.42, 0.30), vec3(0.17, 0.085, 0.05), pow(fract(r * 5.3), 2.2)) * lum;
						bool coiffe = va == 2.0 || va == 5.0 || va == 7.0; vec3 poil = (coiffe ? (va == 7.0 ? vec3(0.55, 0.40, 0.20) : col.brg * 0.9 + 0.03) : mix(vec3(0.035, 0.022, 0.016), vec3(0.42, 0.25, 0.10), pow(fract(r3 * 23.0), 2.5))) * lum;
						cp1 = (peau * g.r + col * g.g + poil * g.b) * 1.15 / max(g.a, 0.05); ca = smoothstep(0.05, 0.75, g.a);
					}
					if (pan) {      // pancartes
						float a = f * pasx + 0.003; q.x += sin(TIME * 2.2 + r2 * 40.0) * 0.02; vec2 k2 = q - vec2(0.0, 1.0); float pa = max(abs(k2.x) - 0.27, abs(k2.y) - 0.135);
						vec3 cp = r2 < 0.35 ? vec3(0.85) : r2 < 0.6 ? vec3(0.85, 0.62, 0.05) : r2 < 0.8 ? vec3(0.75, 0.05, 0.04) : vec3(0.05, 0.15, 0.6); float tr = step(abs(abs(k2.y) - 0.052), 0.026) * step(abs(k2.x), 0.21) * step(0.25, fract(k2.x * 15.0 + r));
						float ap = smoothstep(a, -a, pa); avant += reste * ap * mix(cp, r2 < 0.6 ? vec3(0.05) : vec3(0.85), tr) * lum * 0.85; reste *= 1.0 - ap;
					}
					avant += reste * ca * cp1; reste *= 1.0 - ca;
				}
			}
			ALBEDO = mix(ALBEDO, avant + z * reste, pres);
		}
		vec2 gx = dFdx(p), gy = dFdy(p), ec = (fract(p * 0.5) - 0.5) * 2.0; float dj = gx.x * gy.y - gx.y * gy.x; vec2 eq = vec2(gy.y * ec.x - gy.x * ec.y, gx.x * ec.y - gx.y * ec.x) / (abs(dj) > 1e-9 ? dj : 1e-9); float ry = clamp(0.45 / max(f, 0.02), 1.2, 9.0), rond = smoothstep(ry, ry * 0.3, length(eq));      // eclat rond a l'ecran, quel que soit l'angle
		vec2 fl = floor(p * 0.5); EMISSION = vec3(5.0, 5.5, 6.0) * step(0.9985 - 0.005 * ambiance.x, hash(fl + floor(monde.xz * 0.11) * 7.13 + floor(TIME * 9.0) * 0.137)) * rond;      // flashs d'appareils photo
		ROUGHNESS = 0.9; SPECULAR = 0.2;
	}
	if (feux > 0.0) {
		float rouge = smoothstep(0.55, 0.80, c.r / (c.r + c.g + c.b + 0.004)) * smoothstep(0.03, 0.10, c.r) * step(px.y, feu_bas);
		EMISSION = vec3(1.0, 0.06, 0.03) * sqrt(c.r) * rouge * feux; CLEARCOAT = 1.0;
	}
	if (envers > 0.5) { if (!FRONT_FACING) { float gr = bruit(px * 0.7) * 0.5 + bruit(px * 2.3) * 0.5; ALBEDO = vec3(0.035, 0.034, 0.033) * (0.6 + gr); ROUGHNESS = 0.75; METALLIC = 0.4; CLEARCOAT = 0.0; } }
	if (lisse > 0.5) {      // lumiere calculee du circuit
		float v, so; vec3 b, n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		if (relief > 0.0) {
			jour_sol(monde.xz, v, b, so); float loin = smoothstep(78.0, 94.0, length(VERTEX)); ALBEDO *= mix(1.0, mix(0.42, 1.0, so), loin);
		} else { if (!FRONT_FACING) n = n; jour(monde, n, v, b); v *= mix(0.62, 1.0, smoothstep(0.0, 0.9, monde.y)); }
		AO *= v; EMISSION += ALBEDO * b;
	}
}
