// Agrandissement x2 qui suit les contours (meme filtre que dd_hd.h), en trois passes.
uniform sampler2D src : filter_nearest;
uniform vec2 taille;          // de l'image source, en pixels
vec4 lu(ivec2 p) { vec3 c = texelFetch(src, clamp(p, ivec2(0), ivec2(taille) - 1), 0).rgb; return vec4(c, dot(c, vec3(0.299, 0.587, 0.114))); }
float ec(vec4 a, vec4 b) { return abs(a.w - b.w) + 0.35 * (abs(a.r - b.r) + abs(a.b - b.b)); }
vec3 neuf(vec4 m[16], float w1, float w2, float w3, float w4, float w5, float w0, float g) {      // m[4 * ligne + colonne]
	float d1 = w0 * (ec(m[2], m[5]) + ec(m[5], m[8]) + ec(m[7], m[10]) + ec(m[10], m[13])) + w1 * (ec(m[3], m[6]) + ec(m[9], m[12])) + w2 * (ec(m[3], m[9]) + ec(m[6], m[12]))
		+ w3 * ec(m[6], m[9]) + w4 * (ec(m[2], m[8]) + ec(m[7], m[13])) + w5 * (ec(m[1], m[4]) + ec(m[11], m[14]));
	float d2 = w0 * (ec(m[1], m[6]) + ec(m[6], m[11]) + ec(m[4], m[9]) + ec(m[9], m[14])) + w1 * (ec(m[0], m[5]) + ec(m[10], m[15])) + w2 * (ec(m[0], m[10]) + ec(m[5], m[15]))
		+ w3 * ec(m[5], m[10]) + w4 * (ec(m[4], m[14]) + ec(m[1], m[11])) + w5 * (ec(m[2], m[7]) + ec(m[8], m[13]));
	float k = 1.0 / (1.0 + exp(clamp((d1 - d2) * 11.5, -40.0, 40.0)));
	vec3 u = (0.5 + g) * (m[6].rgb + m[9].rgb) - g * (m[3].rgb + m[12].rgb), v = (0.5 + g) * (m[5].rgb + m[10].rgb) - g * (m[0].rgb + m[15].rgb);
	return clamp(mix(v, u, k), min(min(m[5].rgb, m[6].rgb), min(m[9].rgb, m[10].rgb)), max(max(m[5].rgb, m[6].rgb), max(m[9].rgb, m[10].rgb)));
}
