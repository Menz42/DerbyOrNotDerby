shader_type sky;
// Le ciel d'origine du jeu, enroule sur l'horizon ; au-dessus, sa couleur se prolonge.
uniform sampler2D img : source_color, filter_linear, repeat_enable;
uniform float force = 1.0;
uniform vec3 haut = vec3(0.04, 0.125, 0.40);
uniform float horizon = 1.0;   // place de l'horizon dans l'image
uniform float astre = 1.0;
void sky() {
	float yaw = atan(EYEDIR.x, -EYEDIR.z) / TAU, h = EYEDIR.y / max(length(EYEDIR.xz), 1e-3) / 0.36;
	// l'image ne se raccorde pas d'un bord a l'autre : on fond ses deux bords l'un dans l'autre
	float x = fract(yaw * 10.0) * 0.84, y = clamp(horizon - h, 0.01, 0.985);
	vec3 c = textureLod(img, vec2(x + 0.005, y), 0.0).rgb;
	c = mix(textureLod(img, vec2(min(x + 0.845, 0.995), y), 0.0).rgb, c, smoothstep(0.0, 0.15, x));
	c = mix(c, haut, smoothstep(horizon * 0.6, horizon * 0.98, h));
	float s = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	if (LIGHT0_ENABLED) c += LIGHT0_COLOR * astre * (pow(s, 1500.0) * 12.0 + pow(s, 12.0) * 0.25);
	if (h < 0.0) c = mix(c, c * 0.5, smoothstep(0.0, -0.3, h));
	COLOR = c * force;
}
