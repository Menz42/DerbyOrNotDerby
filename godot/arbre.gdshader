shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
#include "commun.gdshaderinc"
uniform sampler2D orig : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D img : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
void vertex() {
	// face a la camera, toujours droit ; leger balancement de la cime
	vec3 o = MODEL_MATRIX[3].xyz; float t = TIME * 0.9 + o.x * 0.37 + o.z * 0.21;
	VERTEX.x += (sin(t) * 0.6 + sin(t * 2.3) * 0.4) * 0.012 * max(VERTEX.y, 0.0);
	mat4 m = mat4(vec4(normalize(cross(vec3(0, 1, 0), MAIN_CAM_INV_VIEW_MATRIX[2].xyz)), 0.0), vec4(0, 1, 0, 0),
		vec4(normalize(cross(MAIN_CAM_INV_VIEW_MATRIX[0].xyz, vec3(0, 1, 0))), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	vec2 t = vec2(textureSize(orig, 0)), p = UV * t; float pr = clamp(1.6 - fwidth(p.x) * 1.2, 0.0, 1.0) * lisse;
	vec2 j = vec2(bruit(p * 1.9), bruit(p * 1.9 + 31.0)) * 0.7 + vec2(bruit(p * 4.3 + 5.0), bruit(p * 4.3 + 47.0)) * 0.3 - 0.5;      // contour en feuilles, pas en carres
	vec4 c = deux(img, orig, UV + j * 2.2 * pr / t);
	float f = bruit(p * 2.7 + 11.0) * 0.6 + bruit(p * 6.1) * 0.4; c.rgb *= mix(1.0, 0.55 + 0.9 * f, pr);
	ALBEDO = c.rgb; ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.95; SPECULAR = 0.15; BACKLIGHT = c.rgb * 0.55;
	NORMAL = normalize(NORMAL + vec3(j * 1.3 * pr, 0.0));
	if (!FRONT_FACING) NORMAL = -NORMAL;      // la lumiere suit l'arrondi, quel que soit le cote
}
