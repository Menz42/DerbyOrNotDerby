shader_type canvas_item;
render_mode blend_disabled, unshaded;
// Image du jeu lue dans sa memoire ; la trame de points est enlevee, les vrais contours restent.
uniform sampler2D mem : filter_nearest;
uniform vec4 zone = vec4(0, 0, 320, 256);
uniform bool vraie = false;
uniform bool premiere = true;
vec3 px(ivec2 q) {
	q = clamp(q, ivec2(0), ivec2(zone.zw) - 1);
	if (!premiere) return texelFetch(mem, q, 0).rgb;
	ivec2 o = ivec2(zone.xy);
	if (vraie) {
		int b = q.x * 3; vec3 c;
		for (int i = 0; i < 3; i++) { vec2 w = texelFetch(mem, ivec2(o.x + ((b + i) >> 1), o.y + q.y), 0).rg; c[i] = ((b + i) & 1) == 0 ? w.r : w.g; }
		return c;
	}
	vec2 w = texelFetch(mem, o + q, 0).rg; int v = int(w.r * 255.0 + 0.5) | (int(w.g * 255.0 + 0.5) << 8);
	return vec3(float(v & 31), float((v >> 5) & 31), float((v >> 10) & 31)) / 31.0;
}
float y(vec3 c) { return dot(c, vec3(0.299, 0.587, 0.114)); }
void fragment() {
	ivec2 q = ivec2(UV * zone.zw); vec3 c = px(q), s = vec3(0.0); float n = 0.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec3 z = px(q + ivec2(i, j)); float d = (abs(y(z) - y(c)) + 0.35 * (abs(z.r - c.r) + abs(z.b - c.b))) / 0.086, k = (i != 0 && j != 0 ? 0.6 : i != 0 || j != 0 ? 0.85 : 1.0) * exp(-d * d);
		s += z * k; n += k;
	}
	COLOR = vec4(s / n, 1.0);
}
