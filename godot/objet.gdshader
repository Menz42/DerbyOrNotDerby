shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "commun.gdshaderinc"
#include "lumiere.gdshaderinc"
// Objets de bord de piste (tools/art/props.py). COLOR.a x10 : 0 mat, 1 laque, 2 metal, 3 verre, 4 toile, 5 lampe, 6 gomme, 7 bois ou paille, 8 gyrophare.
global uniform sampler2DArray details : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float nuit = 0.0;
uniform vec3 teinte = vec3(1.0);
varying vec3 monde;
varying vec3 loc;
varying vec3 nl;
varying flat float qui;
varying float sorte;
void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0, 0, 0, 1)).xyz; qui = fract(o.x * 0.137 + o.z * 0.311); sorte = floor(COLOR.a * 10.0 + 0.5); loc = VERTEX; nl = NORMAL;
	if (sorte == 4.0 && VERTEX.y > 0.5) VERTEX += NORMAL * sin(TIME * 2.4 + VERTEX.x * 2.1 + VERTEX.y * 1.7 + qui * 20.0) * 0.012;
	monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (cache_vue(monde, CAMERA_POSITION_WORLD)) discard;
	vec3 c = COLOR.rgb * teinte, an = abs(nl); vec2 p = an.y > 0.7 ? loc.xz : an.x > an.z ? loc.zy : loc.xy; float pr = clamp(1.3 - fwidth(p.x + p.y) * 9.0, 0.0, 1.0);
	float r = 0.85, m = 0.0, sp = 0.35, relief = 0.0, couche = 3.0, maille = 1.3, sale = 0.35;
	if (sorte == 1.0) { r = 0.32; sp = 0.5; CLEARCOAT = 0.7; CLEARCOAT_ROUGHNESS = 0.08; couche = 4.0; sale = 0.45; }
	else if (sorte == 2.0) { r = 0.42; m = 0.85; couche = 4.0; sale = 0.3; }
	else if (sorte == 3.0) { r = 0.05; sp = 0.7; sale = 0.0; }
	else if (sorte == 4.0) { r = 0.95; sp = 0.15; sale = 0.12; BACKLIGHT = c * 0.35; }
	else if (sorte == 6.0) { r = 0.80; sp = 0.3; sale = 0.6; }
	else if (sorte == 7.0) { r = 0.95; sp = 0.1; couche = 5.0; maille = 0.5; relief = 1.2; sale = 0.0; }
	if (sorte != 3.0 && sorte != 5.0 && sorte != 8.0 && sorte != 4.0) {
		vec3 d = texture(details, vec3(p / maille, couche)).rgb, d2 = texture(details, vec3(p.yx / maille * 3.1 + 0.3, couche)).rgb; float k = d.b * 0.6 + d2.b * 0.4;
		c *= mix(1.0, 0.45 + 1.1 * k, pr * 0.75); vec2 g = ((d.rg - 0.5) + (d2.rg - 0.5) * 0.6) * (0.35 + relief) * pr; vec3 dn = an.y > 0.7 ? vec3(g.x, 0, g.y) : an.x > an.z ? vec3(0, g.y, g.x) : vec3(g, 0); NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(dn, 0.0)).xyz);
		float b = bruit(p * 2.3 + qui * 40.0) * 0.6 + bruit(p * 9.0) * 0.4, bas = smoothstep(1.1, 0.0, loc.y + b * 0.5 - 0.2), s = clamp(sale * (bas * 0.9 + smoothstep(0.62, 0.8, b) * 0.4), 0.0, 1.0); c = mix(c, poussiere * 0.7, s); r = mix(r, 0.95, s); m *= 1.0 - s; CLEARCOAT *= 1.0 - s;
	}
	ALBEDO = c; ROUGHNESS = r; METALLIC = m; SPECULAR = sp;
	float v; vec3 b; jour(monde, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), v, b); AO = v; EMISSION = ALBEDO * b;
	if (sorte == 5.0) { EMISSION = c * mix(0.25, 9.0, nuit); }
	if (sorte == 8.0) { float t = fract(TIME * 1.6 + (loc.x > 0.0 ? 0.5 : 0.0) + qui), e = step(t, 0.42) * step(0.25, fract(t * 7.0)); EMISSION = c * (0.15 + 14.0 * e); ALBEDO = c * 0.5; }
}
