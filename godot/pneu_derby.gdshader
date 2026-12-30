shader_type spatial;
render_mode cull_disabled;
#include "commun.gdshaderinc"
#include "lumiere.gdshaderinc"
// Pneu a crampons et roue en tole : la terre s'accroche dans les creux.
uniform float jante = 0.0;
varying vec3 loc; varying vec3 monde;
void vertex() { loc = VERTEX; monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float r = length(loc.yz), a = atan(loc.z, loc.y); vec2 p = vec2(a * 3.0, r * 5.0 + loc.x * 4.0); float n = bruit(p * 2.0 + 40.0) * 0.6 + bruit(p * 7.0 + 90.0) * 0.4;
	float t = jante > 0.5 ? smoothstep(0.62, 0.80, n + 0.18 * smoothstep(0.45, 0.60, r)) * 0.8 : smoothstep(0.35, 0.75, n + 0.28 * smoothstep(1.01, 0.96, r) - 0.10) * 0.75;
	ALBEDO = mix(jante > 0.5 ? vec3(0.50, 0.50, 0.49) : vec3(0.020), poussiere * (0.45 + 0.6 * n), t); ROUGHNESS = mix(jante > 0.5 ? 0.38 : 0.85, 0.95, t); SPECULAR = 0.4; METALLIC = jante * 0.35 * (1.0 - t);
	float v; vec3 b; jour(monde, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), v, b); AO = v * mix(0.5, 1.0, smoothstep(0.0, 0.5, monde.y)); EMISSION = ALBEDO * b;
}
