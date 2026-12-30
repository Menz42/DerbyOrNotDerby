shader_type spatial;
render_mode cull_disabled;
#include "commun.gdshaderinc"
#include "lumiere.gdshaderinc"
uniform sampler2D img : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int terre = 0;
varying vec3 monde;
void vertex() { monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (cache_vue(monde, CAMERA_POSITION_WORLD)) discard;
	vec2 m = monde.xz; vec3 c = lisse > 0.5 ? calme(img, m / 13.864) : texel(img, m / 13.864).rgb;
	if (lisse > 0.5) {
		vec2 pe; float om; c = terre == 1 ? sable(c, m, pe, om) : herbe(c, m, pe, om); AO = om; AO_LIGHT_AFFECT = 0.55; NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(pe.x, 1.0, pe.y)), 0.0)).xyz);
	}
	ALBEDO = c; ROUGHNESS = 0.92; SPECULAR = 0.2; float v, so; vec3 b; jour_sol(monde.xz, v, b, so); AO *= v; EMISSION = ALBEDO * b; }
