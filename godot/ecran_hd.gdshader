shader_type canvas_item;
render_mode unshaded;
// L'image affinee, posee sur tout l'ecran, avec la matiere que 320 x 256 points ne pouvaient pas porter : grain, rayures et piqures de la tole.
uniform sampler2D img : filter_linear;
uniform float fondu = 1.0;
uniform float matiere = 1.0;
float ha(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float br(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(ha(i), ha(i + vec2(1, 0)), f.x), mix(ha(i + vec2(0, 1)), ha(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 s = vec2(textureSize(img, 0)); vec3 c = texture(img, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114)), sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	vec2 p = UV * vec2(3840.0, 3072.0) * 0.55;
	float fin = br(p * 0.9) - 0.5, gros = br(p * 0.21) * 0.6 + br(p * 0.09 + 7.0) * 0.4 - 0.5;
	vec2 q = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * p; float raie = pow(br(vec2(q.x * 0.010, q.y * 0.75)), 9.0) * br(q * 0.02) - pow(br(vec2(q.y * 0.012 + 31.0, q.x * 0.68)), 10.0) * br(q * 0.017 + 5.0);
	float piq = smoothstep(0.80, 0.93, br(p * 0.33 + 50.0)) * smoothstep(0.45, 0.8, br(p * 0.018));
	float k = matiere * smoothstep(0.02, 0.16, l) * (1.0 - 0.55 * smoothstep(0.75, 1.0, l)) * (1.0 - 0.7 * smoothstep(0.25, 0.6, sat));
	c *= 1.0 + k * (0.15 * fin + 0.17 * gros + 0.24 * raie * smoothstep(0.35, 0.75, br(p * 0.006 + 3.0)) - 0.18 * piq);
	COLOR = vec4(clamp(c, 0.0, 1.0) * fondu, 1.0);
}
