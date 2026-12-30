shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
#include "commun.gdshaderinc"
varying vec3 monde;
void vertex() { monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {      // gomme : deux bords plus marques, grain du bitume visible dessous
	float x = abs(UV.x - 0.5) * 2.0, b = smoothstep(1.0, 0.82, x) * mix(0.65, 1.0, smoothstep(0.35, 0.75, x));
	float g = 0.55 + 0.45 * bruit(monde.xz * 30.0) + 0.25 * (bruit(monde.xz * 6.0) - 0.5);
	float gomme = step(0.5, COLOR.r), dr = length(UV - 0.5) * 2.0 + (bruit(monde.xz * 9.0) - 0.5) * 0.5;
	ALBEDO = vec3(0.018); ROUGHNESS = 0.72; SPECULAR = 0.3; ALPHA = clamp(COLOR.a * b * g, 0.0, 0.85);
	if (gomme < 0.5) { ALBEDO = vec3(0.008, 0.007, 0.006); ROUGHNESS = 0.08; SPECULAR = 0.7; ALPHA = COLOR.a * smoothstep(1.0, 0.75, dr); }      // huile
}
