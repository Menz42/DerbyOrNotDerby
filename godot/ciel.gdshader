shader_type sky;
// Le ciel d'origine du jeu, enroule sur l'horizon ; au-dessus, sa couleur se prolonge.
uniform sampler2D img : source_color, filter_linear_mipmap, repeat_enable;
uniform float force = 1.0;
uniform vec3 haut = vec3(0.04, 0.125, 0.40);
uniform float horizon = 1.0;   // place de l'horizon dans l'image
uniform float astre = 1.0;
global uniform sampler2D bruit_tex : repeat_enable, filter_linear;
float br(vec2 p) { vec2 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); return textureLod(bruit_tex, (i + f + 0.5) / 256.0, 0.0).r; }
float nuee(vec2 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 6; i++) { s += a * br(p); a *= 0.52; p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 7.3; } return s; }
void sky() {
	float yaw = atan(EYEDIR.x, -EYEDIR.z) / TAU, h = EYEDIR.y / max(length(EYEDIR.xz), 1e-3) / 0.36;
	// l'image ne se raccorde pas d'un bord a l'autre : on fond ses deux bords l'un dans l'autre
	float x = fract(yaw * 10.0) * 0.84, y = clamp(horizon - h, 0.01, 0.985);
	vec3 c = textureLod(img, vec2(x + 0.005, y), 0.0).rgb;
	c = mix(textureLod(img, vec2(min(x + 0.845, 0.995), y), 0.0).rgb, c, smoothstep(0.0, 0.15, x));
	// l'image d'origine donne la lumiere et les masses ; les volutes sont recalculees, nettes a toutes les tailles
	vec2 q = vec2(yaw * 62.0, h * 5.2); float w = nuee(q * 1.1 + 3.0), v = nuee(q * vec2(1.7, 3.1) + w * 2.6); vec2 dd = (vec2(v, w) - 0.5) * vec2(0.10, 0.09);
	float x2 = fract(yaw * 10.0 + dd.x) * 0.84, y2 = clamp(y + dd.y * smoothstep(0.0, 0.12, h), 0.01, 0.985); vec3 g1 = textureLod(img, vec2(x2 + 0.005, y2), 3.0).rgb, g2 = textureLod(img, vec2(min(x2 + 0.845, 0.995), y2), 3.0).rgb; vec3 g = mix(g2, g1, smoothstep(0.0, 0.15, x2));
	float relief = nuee(q * vec2(1.7, 3.1) + w * 2.6 + vec2(0.10, -0.22)) - v; g *= 0.90 + 0.20 * v + relief * 0.9; float mont = smoothstep(0.0, 0.025, c.g - max(c.r, c.b)); c = mix(c, c * (0.45 + 1.1 * nuee(q * vec2(14.0, 9.0))), mont); c = mix(c, g, smoothstep(0.02, 0.10, h) * (1.0 - mont));      // collines du lointain : on garde leur dessin
	c = mix(c, haut, smoothstep(horizon * 0.6, horizon * 0.98, h));
	float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	if (LIGHT0_ENABLED) c += LIGHT0_COLOR * astre * (pow(s, 1500.0) * 12.0 + pow(s, 12.0) * 0.25);
	if (h < 0.0) c = mix(c, c * 0.5, smoothstep(0.0, -0.3, h));
	COLOR = c * force;
}
