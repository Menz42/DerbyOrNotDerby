shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
#include "lumiere.gdshaderinc"
// Brins d'herbe : la teinte du sol, plus claire au bout, avec un peu de vent.
uniform vec3 teinte : source_color = vec3(0.3, 0.32, 0.12);
varying float bout;
varying float ton;
varying flat vec4 lum;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0, 0, 0, 1)).xyz; bout = UV.y; ton = h(floor(o.xz * 7.0)) * 0.6 + 0.4 * h(vec2(UV.x * 9.0, o.x));
	float loin = smoothstep(60.0, 42.0, distance(o, CAMERA_POSITION_WORLD)); VERTEX.y *= loin;
	float v, so; vec3 b; jour_sol(o.xz, v, b, so); lum = vec4(b, v);
	VERTEX.xz += UV.y * UV.y * 0.035 * vec2(sin(TIME * 2.1 + o.x * 0.7 + o.z * 0.5), cos(TIME * 1.7 + o.z * 0.8));
}
void fragment() {
	vec3 c = teinte * mix(vec3(0.75, 1.0, 0.65), vec3(1.30, 1.12, 0.72), ton);
	ALBEDO = c * mix(0.45, 1.55, bout); ROUGHNESS = 0.9; BACKLIGHT = c * 0.5;
	AO = lum.a; EMISSION = ALBEDO * lum.rgb;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
