shader_type spatial;
render_mode cull_disabled;
// Gomme ; le marquage du flanc vient de la texture de roue d'origine.
uniform sampler2D img : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 zone;       // centre et taille d'un pixel de la texture
varying vec3 loc;
void vertex() { loc = VERTEX; }
void fragment() {
	float r = length(loc.yz), flanc = smoothstep(0.36, 0.39, abs(loc.x)) * smoothstep(0.62, 0.65, r) * (1.0 - smoothstep(0.90, 0.93, r));
	vec2 d = loc.yz / max(r, 1e-3) * mix(16.5, 27.5, clamp((r - 0.62) / 0.30, 0.0, 1.0));
	if (loc.x < 0.0) flanc = 0.0;
	float m = smoothstep(0.10, 0.45, dot(textureLod(img, (vec2(32.0, 31.5) + vec2(d.x, d.y)) * zone.zw + zone.xy, 0.0).rgb, vec3(0.33))) * flanc;
	ALBEDO = mix(vec3(0.022), vec3(0.62), m); ROUGHNESS = mix(0.86, 0.7, m); SPECULAR = 0.35;
}
