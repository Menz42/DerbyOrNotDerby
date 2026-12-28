shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
#include "commun.gdshaderinc"
uniform float force = 0.0;
uniform float graine = 0.0;
void fragment() {
	float x = UV.x, y = (UV.y - 0.5) * 2.0;            // x : de la sortie vers la pointe
	float n = bruit(vec2(x * 5.0 - TIME * 38.0, y * 2.5 + graine * 17.0)) * 0.6 + bruit(vec2(x * 11.0 - TIME * 60.0, y * 5.0 + graine * 9.0)) * 0.4;
	float l = mix(0.30, 0.95, sin(min(x * 2.2, 1.0) * 1.57)) * pow(1.0 - x, 0.65);
	float f = smoothstep(0.0, 0.55, l * (0.65 + 0.6 * n) - abs(y) * 0.9) * smoothstep(1.0, 0.75, x + (1.0 - force) * 0.6);
	vec3 c = mix(vec3(1.0, 0.22, 0.03), vec3(1.0, 0.72, 0.30), smoothstep(0.25, 0.8, f)); c = mix(c, vec3(0.35, 0.50, 1.0), smoothstep(0.22, 0.0, x) * 0.7);
	ALBEDO = c * f * force * 5.0; ALPHA = 1.0;
}
