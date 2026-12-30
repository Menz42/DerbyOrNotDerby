shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
#include "commun.gdshaderinc"
#include "lumiere.gdshaderinc"
uniform sampler2D orig : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D img : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
global uniform sampler2DArray arbres : repeat_disable, filter_linear_mipmap_anisotropic;      // modeles Blender (tools/art/trees.py)
global uniform sampler2DArray details : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float sorte = -1.0;      // 0 rond, 1 haut, 2 sapin, 3 palme, 4 dattier, 5 herbes ; -1 : l'image du jeu ; -2 : tronc
varying float qui;
varying vec3 monde;
void vertex() {
	// face a la camera, toujours droit ; leger balancement de la cime
	vec3 o = MODEL_MATRIX[3].xyz; qui = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453); float t = TIME * 0.9 + o.x * 0.37 + o.z * 0.21;
	VERTEX.x += (sin(t) * 0.6 + sin(t * 2.3) * 0.4) * 0.012 * max(VERTEX.y, 0.0);
	mat4 m = mat4(vec4(normalize(cross(vec3(0, 1, 0), MAIN_CAM_INV_VIEW_MATRIX[2].xyz)), 0.0), vec4(0, 1, 0, 0),
		vec4(normalize(cross(MAIN_CAM_INV_VIEW_MATRIX[0].xyz, vec3(0, 1, 0))), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX); monde = (m * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (cache_vue(monde, CAMERA_POSITION_WORLD)) discard;
	if (sorte >= 0.0 && lisse > 0.5) {
		vec2 u = vec2(qui > 0.5 ? 1.0 - UV.x : UV.x, UV.y); vec4 m = texture(arbres, vec3(clamp(u, 0.002, 0.998), sorte)); float net = max(fwidth(m.a), 0.02);      // chaque arbre a son sens et sa teinte
		vec3 large = textureLod(img, clamp(UV, 0.12, 0.88), 6.0).rgb, moy = textureLod(img, vec2(0.5, 0.42), 9.0).rgb; large = mix(moy, large, 0.35) * mix(0.82, 1.18, fract(qui * 7.31)); large = mix(vec3(dot(large, vec3(0.33))), large, mix(0.95, 1.25, fract(qui * 3.7)));
		float l = m.r * m.r; if (sorte < 2.5) l *= mix(1.0, 0.32, smoothstep(0.80, 0.84, UV.y)); ALBEDO = clamp(large * (0.10 + 3.1 * l), 0.0, 0.85); vec2 n = (m.gb - 0.5) * 2.0; n.x *= qui > 0.5 ? -1.0 : 1.0; NORMAL = normalize(NORMAL * 0.0 + vec3(n, 0.0) + vec3(0.0, 0.0, sqrt(max(0.05, 1.0 - dot(n, n)))));
		ALPHA = clamp((m.a - 0.42) / net + 0.5, 0.0, 1.0); ALPHA_SCISSOR_THRESHOLD = 0.5; ROUGHNESS = sorte == 3.0 || sorte == 4.0 ? 0.55 : 0.85; SPECULAR = 0.3; BACKLIGHT = ALBEDO * 0.6; AO = 0.35 + 0.65 * smoothstep(0.1, 0.6, m.r); AO_LIGHT_AFFECT = 0.25;
	} else if (sorte < -1.5 && lisse > 0.5) {
		vec4 c = deux(img, orig, UV); vec3 e = texture(details, vec3(UV * vec2(1.0, 1.6), 6.0)).rgb, g = textureLod(img, UV, 5.0).rgb; g = mix(vec3(dot(g, vec3(0.33))), g, 0.45); float x = (UV.x - 0.5) * 2.0;
		ALBEDO = g * (0.25 + 1.5 * e.b); ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = 0.5; NORMAL = normalize(vec3(x * 0.9 + (e.r - 0.5) * 1.6, (e.g - 0.5) * 1.6, sqrt(max(0.1, 1.0 - x * x * 0.8)))); ROUGHNESS = 0.95; SPECULAR = 0.15;
	} else {
	vec2 t = vec2(textureSize(orig, 0)), p = UV * t; float pr = clamp(1.6 - fwidth(p.x) * 1.2, 0.0, 1.0) * lisse;
	vec2 j = vec2(bruit(p * 1.9), bruit(p * 1.9 + 31.0)) * 0.7 + vec2(bruit(p * 4.3 + 5.0), bruit(p * 4.3 + 47.0)) * 0.3 - 0.5;      // contour en feuilles, pas en carres
	vec4 c = deux(img, orig, UV + j * 2.2 * pr / t);
	float f = bruit(p * 2.7 + 11.0) * 0.6 + bruit(p * 6.1) * 0.4; c.rgb *= mix(1.0, 0.55 + 0.9 * f, pr);
	ALBEDO = c.rgb; ALPHA = c.a; ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.95; SPECULAR = 0.15; BACKLIGHT = c.rgb * 0.55;
	NORMAL = normalize(NORMAL + vec3(j * 1.3 * pr, 0.0));
	if (!FRONT_FACING) NORMAL = -NORMAL;
	}
	{ float v; vec3 b; jour(monde + vec3(0.0, 0.6, 0.0), vec3(0.0, 0.6, 0.0), v, b); AO *= mix(0.45, 1.0, v); EMISSION += ALBEDO * b; }
}
