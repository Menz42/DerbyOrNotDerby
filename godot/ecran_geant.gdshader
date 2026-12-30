shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D img : source_color, filter_linear_mipmap;
varying vec3 m;
void vertex() { m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {      // l'ecran entier, d'un bord a l'autre ; de pres, on voit les diodes
	vec2 u = vec2((38.6 - m.z) / 18.5, (18.6 - m.y) / 12.5), p = u * vec2(256.0, 173.0), g = abs(fract(p) - 0.5); float pr = clamp(1.4 - fwidth(p.x) * 2.5, 0.0, 1.0);
	vec3 c = mix(texture(img, u).rgb, texture(img, (floor(p) + 0.5) / vec2(256.0, 173.0)).rgb * smoothstep(0.5, 0.28, max(g.x, g.y)) * 1.5, pr); ALBEDO = c * 1.6;
}
