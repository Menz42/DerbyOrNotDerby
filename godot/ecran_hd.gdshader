shader_type canvas_item;
render_mode unshaded;
// L'image affinee, posee sur tout l'ecran : bicubique puis contours raffermis.
uniform sampler2D img : filter_linear;
uniform float fondu = 1.0;
vec3 doux(vec2 uv, vec2 s) {
	vec2 p = uv * s - 0.5, f = fract(p); p = floor(p);
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0, w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0, w3 = f * f * f / 6.0, w2 = 1.0 - w0 - w1 - w3, g0 = w0 + w1, g1 = w2 + w3;
	vec2 h0 = (p - 0.5 + w1 / g0) / s, h1 = (p + 1.5 + w3 / g1) / s;
	return mix(mix(texture(img, h1).rgb, texture(img, vec2(h0.x, h1.y)).rgb, g0.x), mix(texture(img, vec2(h1.x, h0.y)).rgb, texture(img, h0).rgb, g0.x), g0.y);
}
void fragment() {
	vec2 s = vec2(textureSize(img, 0)); vec3 a = doux(UV, s), b = texture(img, UV).rgb;
	vec3 m = (texture(img, UV + vec2(2.2, 0) / s).rgb + texture(img, UV - vec2(2.2, 0) / s).rgb + texture(img, UV + vec2(0, 2.2) / s).rgb + texture(img, UV - vec2(0, 2.2) / s).rgb) * 0.25;
	COLOR = vec4(clamp(mix(a, b, 0.5) + (a - m) * 0.8, 0.0, 1.0) * fondu, 1.0);
}
