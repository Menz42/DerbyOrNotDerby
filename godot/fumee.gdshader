shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, specular_disabled;
// Fumee en volume : 64 images d'une bouffee calculee en 3D (tools/art/smoke.c), avec la lumiere recue de six cotes.
// Le soleil, les phares et les projecteurs l'eclairent donc vraiment, et elle est dans l'ombre quand la tribune la couvre.
uniform sampler2D fa : filter_linear_mipmap, repeat_disable;      // lumiere de droite, du haut, de face ; opacite
uniform sampler2D fb : filter_linear_mipmap, repeat_disable;      // de gauche, du bas, de derriere
uniform sampler2D profondeur : hint_depth_texture, filter_nearest, repeat_disable;
uniform float chaleur = 0.0;      // flammes
uniform float dense = 1.0;
varying float phase; varying vec3 ax; varying vec3 ay; varying vec3 la; varying vec3 lb; varying float haut;
void vertex() {
	float a = INSTANCE_CUSTOM.x, c = cos(a), s = sin(a), t = length(MODEL_MATRIX[0].xyz); phase = clamp(INSTANCE_CUSTOM.y / max(INSTANCE_CUSTOM.w, 0.001), 0.0, 0.999);
	ax = vec3(c, s, 0.0); ay = vec3(-s, c, 0.0);
	mat4 m = mat4(vec4((INV_VIEW_MATRIX * vec4(ax, 0.0)).xyz * t, 0.0), vec4((INV_VIEW_MATRIX * vec4(ay, 0.0)).xyz * t, 0.0), vec4(INV_VIEW_MATRIX[2].xyz * t, 0.0), MODEL_MATRIX[3]);
	haut = (m * vec4(VERTEX, 1.0)).y; MODELVIEW_MATRIX = VIEW_MATRIX * m; MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
vec2 cadre(float n, vec2 uv) { return (vec2(mod(n, 8.0), floor(n / 8.0)) + clamp(uv, 0.012, 0.988)) / 8.0; }
void fragment() {
	float n = chaleur > 0.0 ? (chaleur > 4.0 ? 6.0 : 22.0) + phase * 40.0 : phase * 62.99, i = floor(n), f = n - i; vec2 u = cadre(i, UV), v = cadre(i + 1.0, UV);
	float niv = clamp(log2(max(length(dFdx(UV)), length(dFdy(UV))) * 256.0), 0.0, 3.4);      // de loin, les images voisines de la planche ne doivent pas deborder : c'etaient les carres
	vec4 A = mix(textureLod(fa, u, niv), textureLod(fa, v, niv), f), B = mix(textureLod(fb, u, niv), textureLod(fb, v, niv), f); la = A.rgb; lb = B.rgb;
	float z = textureLod(profondeur, SCREEN_UV, 0.0).r; vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); float d = -p.z / p.w + VERTEX.z;
	float a = 1.0 - pow(1.0 - min(A.a, 0.995), dense); a *= COLOR.a * smoothstep(0.0, 1.1, d) * smoothstep(1.0, 0.80, length(UV - 0.5) * 2.0) * mix(chaleur > 0.0 ? 1.0 : 0.30, 1.0, smoothstep(3.0, 9.0, -VERTEX.z)) * smoothstep(0.5, 2.6, -VERTEX.z) * smoothstep(-0.05, 0.75, haut);      // se fond dans le sol
	ALBEDO = COLOR.rgb; NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz * 0.8 + vec3(0.0, 0.0, 0.6)); AO = dot(A.rgb + B.rgb, vec3(1.0 / 6.0)) + 0.1; ROUGHNESS = 1.0;
	if (chaleur > 0.0) {
		float creux = 1.0 - clamp(A.b * 0.75 + A.g * 0.35, 0.0, 1.0), k = A.a * (0.30 + 1.05 * creux) * smoothstep(1.0, 0.25, phase) * (chaleur > 4.0 ? 1.45 : 1.15); ALBEDO = vec3(0.02);      // le coeur, plus dense, est plus chaud ; les volutes restent sombres
		EMISSION = (vec3(1.0, 0.13, 0.010) * smoothstep(0.12, 0.60, k) + vec3(0.9, 0.42, 0.05) * smoothstep(0.42, 0.95, k) + vec3(0.8, 0.7, 0.4) * smoothstep(0.95, 1.45, k)) * chaleur; a *= smoothstep(0.08, 0.4, k + 0.15);
	}
	ALPHA = clamp(a, 0.0, 1.0);
}
void light() {
	vec3 l = vec3(dot(LIGHT, ax), dot(LIGHT, ay), LIGHT.z), p = max(l, vec3(0.0)), q = max(-l, vec3(0.0)); p *= p; q *= q;
	DIFFUSE_LIGHT += (dot(p, la) + dot(q, lb * vec3(1.0, 1.0, 1.5))) * ATTENUATION * LIGHT_COLOR / PI;
}
