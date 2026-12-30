shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
// Vrai metal poli : chaque point renvoie une photo a 360 degres (un entrepot, Poly Haven, CC0) et le soleil du circuit.
uniform sampler2D reflet : filter_linear_mipmap, repeat_enable;
uniform sampler2D rayures : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 teinte = vec3(1.0);
uniform float vie = 1.0;
global uniform vec3 soleil_dir;
global uniform vec3 soleil_col;
varying vec3 loc;
void vertex() { loc = VERTEX; }
vec3 autour(vec3 d, float flou) { vec2 u = vec2(atan(d.x, -d.z) / TAU + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI); vec3 c = textureLod(reflet, u, flou).rgb * 4.0; return c * c; }
void fragment() {
	vec3 n = normalize(NORMAL), v = normalize(VIEW); float face = smoothstep(0.80, 0.98, abs(n.z));
	vec3 g = texture(rayures, loc.xy * vec2(0.9, 1.4) + 0.13).rgb - 0.5, g2 = texture(rayures, loc.yx * vec2(2.3, 0.35)).rgb - 0.5;      // coups et rayures
	n = normalize(n + vec3(g.xy * 0.10 + vec2(0.0, g2.z * 0.05), 0.0)); 
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-v, n), 0.0)).xyz, N = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz; r = normalize(r + vec3(0.0, loc.y * 0.55 - 0.22, 0.0) * face);      // face legerement bombee
	float fr = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0); vec3 c = autour(r, 1.2 + 2.0 * max(g.z, 0.0)) * 1.55 + autour(N, 6.0) * 0.10; c *= mix(teinte, vec3(1.0), fr);
	float s = max(dot(r, soleil_dir), 0.0); c += soleil_col * teinte * (pow(s, 260.0) * 3.0 + pow(s, 24.0) * 0.18);
	c *= 0.86 + 0.5 * g.z; c = mix(c, c * vec3(0.62, 0.52, 0.42), smoothstep(0.16, 0.34, g2.z + g.z) * 0.35);      // un peu d'usure
	ALBEDO = c; ALPHA = vie;
}
