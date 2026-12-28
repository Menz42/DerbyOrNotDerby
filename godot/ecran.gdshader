shader_type canvas_item;
// Image du jeu (menus, videos), lue dans sa memoire : pixels nets, bords adoucis.
uniform sampler2D mem : filter_nearest;
uniform vec4 zone = vec4(0, 0, 320, 256);
uniform bool vraie = false;       // videos 24 bits
vec3 px(vec2 p) {
	ivec2 q = ivec2(clamp(floor(p), vec2(0), zone.zw - 1.0)), o = ivec2(zone.xy);
	if (vraie) {
		int b = q.x * 3; vec3 c;
		for (int i = 0; i < 3; i++) { vec2 w = texelFetch(mem, ivec2(o.x + ((b + i) >> 1), o.y + q.y), 0).rg; c[i] = ((b + i) & 1) == 0 ? w.r : w.g; }
		return c;
	}
	vec2 w = texelFetch(mem, o + q, 0).rg; int v = int(w.r * 255.0 + 0.5) | (int(w.g * 255.0 + 0.5) << 8);
	return vec3(float(v & 31), float((v >> 5) & 31), float((v >> 10) & 31)) / 31.0;
}
void fragment() {
	vec2 p = UV * zone.zw - 0.5, f = fract(p), w = max(fwidth(p), vec2(1e-3)); p = floor(p) + 0.5;
	f = clamp((f - 0.5) / max(w, vec2(0.55)) + 0.5, 0.0, 1.0);
	COLOR = vec4(mix(mix(px(p), px(p + vec2(1, 0)), f.x), mix(px(p + vec2(0, 1)), px(p + vec2(1, 1)), f.x), f.y), 1.0);
}
