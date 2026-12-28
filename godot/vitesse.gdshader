shader_type canvas_item;
render_mode unshaded;
// Leger file vers les bords quand on va vite ; le centre et les voitures devant restent nets.
uniform sampler2D ecran : hint_screen_texture, filter_linear, repeat_disable;
uniform float force = 0.0;
void fragment() {
	vec2 d = SCREEN_UV - vec2(0.5, 0.46); float r = smoothstep(0.30, 0.80, length(d * vec2(1.0, 0.75))) * force; vec3 c = vec3(0.0); if (r < 0.01) discard;
	float j = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
	for (int i = 0; i < 5; i++) c += texture(ecran, SCREEN_UV - d * r * 0.055 * (float(i) + j) / 5.0).rgb;
	COLOR = vec4(c / 5.0 * (1.0 - 0.18 * r), 1.0);
}
