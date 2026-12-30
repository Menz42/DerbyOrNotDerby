shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
#include "lumiere.gdshaderinc"
// Photographes, commissaires, drapeaux, oiseaux. COLOR.r : matiere ; g : bras qui agite ; b : distance au mat.
global uniform vec4 ambiance;
uniform bool commissaire = false;
uniform bool tribune = false;
varying flat vec4 qui;
varying vec3 loc;
varying float piece;
varying float eclat;
varying vec2 croix;
varying flat vec4 lum;
float h1(float x) { return fract(sin(x * 91.17) * 43758.5); }
void vertex() {
	{ float v; vec3 b; jour((MODEL_MATRIX * vec4(0.0, 0.9, 0.0, 1.0)).xyz, vec3(0.0), v, b); lum = vec4(b, v); }
	qui = INSTANCE_CUSTOM; piece = floor(COLOR.r * 10.0 + 0.5); loc = VERTEX; eclat = 0.0; float r = qui.x * 40.0;
	if (piece > 8.5) { VERTEX.y += abs(VERTEX.x) * sin(TIME * (8.0 + 3.0 * qui.x) + r) * 0.55; }
	else if (piece > 7.5) {      // flash : une etoile, le temps d'une image ou deux
		float c = floor(TIME * 12.0) + floor(r * 7.0); eclat = step(1.0 - 0.10 * qui.y - 0.004, h1(c + qui.x)) * step(0.02, qui.y); croix = COLOR.gb * 2.0 - 1.0;
		vec3 o = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; float t = eclat * (0.30 + 0.012 * -o.z); VERTEX += transpose(mat3(MODELVIEW_MATRIX)) * vec3(croix * t, 0.15);
	} else {
		if (!tribune) {
			VERTEX.x += sin(TIME * 0.9 + r) * 0.012 * VERTEX.y; VERTEX.z += sin(TIME * 1.3 + r * 2.0) * 0.010 * VERTEX.y;
			if (COLOR.g > 0.5 && commissaire) { float vif = ambiance.z > 0.5 ? 1.0 : 0.35, a = sin(TIME * (3.0 + 4.0 * vif) + r) * (0.16 + 0.34 * vif); vec2 q = VERTEX.xy - vec2(0.2, 1.38); VERTEX.xy = vec2(0.2, 1.38) + mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * q; }
		}
		if (COLOR.b > 0.0) {      // tissu au vent
			float u = COLOR.b, f = TIME * 7.5 + r, k = tribune ? 1.0 : 0.6, w = sin(u * 7.0 - f) * 0.16 + sin(u * 12.0 - f * 1.6 + UV.y * 2.0) * 0.05, dw = cos(u * 7.0 - f) * 1.12 + cos(u * 12.0 - f * 1.6 + UV.y * 2.0) * 0.6;
			VERTEX.z += w * u * k; VERTEX.y -= u * u * 0.18 * k; NORMAL = normalize(vec3(-dw * u * 0.6, 0.0, 1.0));
		}
	}
}
vec3 teinte(float h) { return h < 0.2 ? vec3(0.62, 0.02, 0.02) : h < 0.4 ? vec3(0.02, 0.10, 0.48) : h < 0.6 ? vec3(0.75, 0.50, 0.01) : h < 0.8 ? vec3(0.70) : vec3(0.02, 0.28, 0.07); }
void fragment() {
	float r = qui.x; vec3 c = vec3(0.5); ROUGHNESS = 0.85; SPECULAR = 0.3;
	if (piece > 8.5) c = vec3(0.10, 0.10, 0.11);
	else if (piece > 7.5) { if (eclat < 0.5) discard; float d = length(croix), a = exp(-d * d * 14.0) + 0.55 * exp(-abs(croix.x) * 26.0 - abs(croix.y) * 3.0) + 0.55 * exp(-abs(croix.y) * 26.0 - abs(croix.x) * 3.0); if (a < 0.10) discard; c = vec3(0.0); EMISSION = vec3(0.85, 0.93, 1.0) * (a - 0.08) * 16.0; }
	else if (piece < 0.5) c = commissaire ? vec3(0.70, 0.16, 0.01) : mix(vec3(0.03, 0.04, 0.08), vec3(0.22, 0.17, 0.11), step(0.5, h1(r + 2.0)));
	else if (piece < 1.5) {
		if (commissaire) { c = vec3(0.78, 0.19, 0.01); float b = min(abs(loc.y - 1.14), abs(loc.y - 1.00)); if (b < 0.026 && abs(loc.x) < 0.19) { c = vec3(0.75, 0.78, 0.70); ROUGHNESS = 0.3; } }
		else { bool gilet = abs(loc.x) < 0.17; c = gilet ? mix(vec3(0.72, 0.62, 0.04), vec3(0.06, 0.25, 0.55), step(0.55, h1(r + 5.0))) : teinte(h1(r + 7.0)) * 0.6; if (gilet && loc.y > 1.20 && loc.y < 1.29) c = vec3(0.75); }
	}
	else if (piece < 2.5) c = mix(vec3(0.56, 0.34, 0.24), vec3(0.14, 0.07, 0.045), h1(r + 1.0) * h1(r + 1.0));
	else if (piece < 3.5) { c = vec3(0.015); ROUGHNESS = 0.4; }
	else if (piece < 4.5) c = commissaire ? vec3(0.72, 0.72, 0.70) : teinte(h1(r + 3.0));
	else if (piece < 5.5) { c = vec3(0.62, 0.62, 0.60); ROUGHNESS = 0.4; }
	else if (piece < 6.5) {      // drapeaux
		vec2 u = UV; float dam = mod(floor(u.x * 6.0) + floor(u.y * 4.0), 2.0);
		if (tribune) { float k = floor(r * 5.0); c = k < 1.0 ? mix(vec3(0.012), vec3(0.75), dam) : k < 2.0 ? (abs(u.y - 0.5) < 0.17 ? vec3(0.75) : vec3(0.60, 0.02, 0.02)) : k < 3.0 ? (u.x < 0.33 ? vec3(0.02, 0.07, 0.45) : u.x < 0.66 ? vec3(0.75) : vec3(0.62, 0.02, 0.02)) : k < 4.0 ? (abs(u.x - u.y) < 0.2 ? vec3(0.8, 0.55, 0.01) : vec3(0.02, 0.07, 0.40)) : vec3(0.80, 0.50, 0.01) * (0.4 + 0.6 * step(0.2, abs(u.y - 0.5))); }
		else c = ambiance.z > 1.5 ? mix(vec3(0.012), vec3(0.78), dam) : ambiance.z > 0.5 ? vec3(0.85, 0.62, 0.01) : vec3(0.02, 0.42, 0.08);
		BACKLIGHT = c * 0.5;
	}
	else { c = vec3(0.7); EMISSION = vec3(0.05); }
	if (piece < 4.5 && !tribune) {      // plis et tissage, de pres
		vec2 p = abs(NORMAL.z) > 0.5 ? loc.xy : loc.zy; float pr = clamp(1.4 - fwidth(p.x + p.y) * 60.0, 0.0, 1.0), k = sin(loc.y * 61.0 + sin(loc.x * 37.0 + r) * 2.0) * sin(loc.x * 43.0 + loc.z * 51.0 + r);
		if (piece < 1.5) c *= 1.0 + 0.16 * k * pr; if (piece > 1.5 && piece < 2.5) { ROUGHNESS = 0.55; c *= 1.0 + 0.05 * k * pr; }
	}
	ALBEDO = c;
	AO = lum.a; EMISSION += ALBEDO * lum.rgb;
}
