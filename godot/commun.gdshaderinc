// Deux facons de montrer les textures du jeu (touche T) : lissees et affinees, ou telles quelles, pixel par pixel.
global uniform float lisse;
// Texels d'origine, bords adoucis d'un pixel d'ecran seulement : nets de pres, stables de loin.
vec4 brut(sampler2D t, vec2 uv) {
	vec2 s = vec2(textureSize(t, 0)), p = uv * s, w = max(fwidth(p), vec2(1e-4)), m = floor(p + 0.5);
	vec2 q = (m + clamp((p - m) / w, -0.5, 0.5)) / s;
	return textureGrad(t, q, dFdx(uv), dFdy(uv));
}
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
global uniform sampler2D bruit_tex : repeat_enable, filter_linear;
float bruit(vec2 p) { vec2 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); return textureLod(bruit_tex, (i + f + 0.5) / 256.0, 0.0).r; }
// Matieres fines : R,V relief, B clarte (moyenne 0.5), A hauteur
global uniform sampler2D grand : repeat_enable, filter_linear_mipmap;      // sur 24 m : fissures, nuances, usure
global uniform sampler2D grain_bitume : repeat_enable, filter_linear_mipmap_anisotropic;
global uniform sampler2D grain_beton : repeat_enable, filter_linear_mipmap_anisotropic;
global uniform sampler2D grain_herbe : repeat_enable, filter_linear_mipmap_anisotropic;
// les memes, lues plus simplement pour les grandes echelles
global uniform sampler2D grain_bitume_l : repeat_enable, filter_linear_mipmap;
global uniform sampler2D grain_herbe_l : repeat_enable, filter_linear_mipmap;
// Couleur du jeu sans le bavage des gros pixels ; marquages, lettres et damiers restent nets.
vec3 uni(sampler2D t, vec2 uv, vec3 c) { vec3 b = textureLod(t, uv, 3.0).rgb, d = c - b; return mix(b, c, smoothstep(0.04, 0.13, length(d))); }
vec3 calme(sampler2D t, vec2 uv) { return mix(textureLod(t, uv, 5.0).rgb, textureLod(t, uv, 2.5).rgb, 0.30); }      // herbe : la teinte du jeu sans ses gros pates
vec3 herbe(vec3 c, vec2 m, out vec2 pente, out float ombre) {
	vec4 a = texture(grain_herbe, m / 1.3), b = texture(grain_herbe_l, vec2(m.y, -m.x) / 3.7 + 0.31);
	vec3 l = texture(grand, m / 24.0).rgb; float gros = l.g, k = a.b * 0.62 + b.b * 0.38;
	pente = (a.rg - 0.5) * 1.1 + (b.rg - 0.5) * 0.7; ombre = 0.45 + 0.55 * smoothstep(0.1, 0.6, a.a);
	vec3 sec = c * vec3(1.16, 1.02, 0.78), vert = c * vec3(0.78, 1.0, 0.72);
	return mix(vert, sec, smoothstep(0.35, 0.65, l.b * 0.6 + gros * 0.4)) * (0.66 + 0.40 * gros) * (0.10 + 1.90 * k);
}

// Interpolation bicubique : les gros pixels deviennent des formes continues.
vec4 doux(sampler2D t, vec2 uv) {
	vec2 s = vec2(textureSize(t, 0)), p = uv * s - 0.5, f = fract(p); p = floor(p);
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0, w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0, w3 = f * f * f / 6.0, w2 = 1.0 - w0 - w1 - w3;
	vec2 g0 = w0 + w1, g1 = w2 + w3, h0 = (p - 0.5 + w1 / g0) / s, h1 = (p + 1.5 + w3 / g1) / s, dx = dFdx(uv), dy = dFdy(uv);
	return mix(mix(textureGrad(t, h1, dx, dy), textureGrad(t, vec2(h0.x, h1.y), dx, dy), g0.x), mix(textureGrad(t, vec2(h1.x, h0.y), dx, dy), textureGrad(t, h0, dx, dy), g0.x), g0.y);
}
vec4 texel(sampler2D t, vec2 uv) {
	if (lisse < 0.5) return brut(t, uv);
	vec4 a = doux(t, uv), b = texture(t, uv);          // contours et lettres raffermis
	return vec4(clamp(mix(a.rgb, b.rgb, 0.45) + (b.rgb - a.rgb) * 0.35, 0.0, 1.0), a.a);
}
vec4 deux(sampler2D fin, sampler2D orig, vec2 uv) { return lisse < 0.5 ? brut(orig, uv) : texel(fin, uv); }

vec3 sable(vec3 c, vec2 m, out vec2 pente, out float ombre) {
	vec4 a = texture(grain_bitume, m / 0.75), b = texture(grain_bitume_l, vec2(m.y, -m.x) / 4.3 + 0.13); vec3 l = texture(grand, m / 24.0).rgb;
	float ride = sin((m.x * 0.8 + m.y * 0.6) * 21.0 + l.g * 16.0) * smoothstep(0.45, 0.75, l.b) * clamp(1.0 - fwidth(m.x + m.y) * 6.0, 0.0, 1.0);
	pente = (a.rg - 0.5) * 0.55 + (b.rg - 0.5) * 0.5 + vec2(0.8, 0.6) * ride * 0.10; ombre = 0.8 + 0.2 * a.a;
	return c * (0.60 + 0.75 * l.g) * (0.50 + 0.55 * a.b + 0.45 * b.b);
}
