shader_type canvas_item;
render_mode blend_disabled, unshaded;
// Resserre les contours : chaque point va chercher sa couleur un peu plus loin du bord, de son cote. Un degrade de huit pixels en devient un de deux.
uniform sampler2D src : filter_linear;
uniform vec2 taille;          // de l'image source, en pixels
uniform float pas = 1.6;      // finesse des contours suivis, en pixels de sortie / 2
uniform float force = 1.9;
float L(vec2 p) { return dot(texture(src, p).rgb, vec3(0.299, 0.587, 0.114)); }
void fragment() {
	vec2 e = pas / taille; float a = L(UV + vec2(-e.x, -e.y)), b = L(UV + vec2(0, -e.y)), c = L(UV + vec2(e.x, -e.y)), d = L(UV + vec2(-e.x, 0)), m = L(UV), f = L(UV + vec2(e.x, 0)), g = L(UV + vec2(-e.x, e.y)), h = L(UV + vec2(0, e.y)), i = L(UV + vec2(e.x, e.y));
	vec2 G = vec2(c + 2.0 * f + i - a - 2.0 * d - g, g + 2.0 * h + i - a - 2.0 * b - c) / 8.0; float n = length(G); vec2 u = G / max(n, 1e-5);
	float xx = (d + f - 2.0 * m) * 0.5 + (a + c - 2.0 * b + g + i - 2.0 * h) * 0.25, yy = (b + h - 2.0 * m) * 0.5 + (a + g - 2.0 * d + c + i - 2.0 * f) * 0.25, xy = (a + i - c - g) * 0.25;
	float nn = u.x * u.x * xx + 2.0 * u.x * u.y * xy + u.y * u.y * yy;      // courbure en travers du contour : positive du cote sombre
	float k = clamp(nn / max(n, 0.004) * 3.0, -1.0, 1.0) * smoothstep(0.006, 0.030, n);
	COLOR = vec4(texture(src, UV - u * k * force / taille).rgb, 1.0);
}
