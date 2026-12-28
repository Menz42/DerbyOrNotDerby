shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "hd.gdshaderinc"
void fragment() {
	ivec2 p = ivec2(UV * taille * 2.0), q = p >> 1; vec3 c = lu(q).rgb;
	if ((p.x & 1) == 1 && (p.y & 1) == 1) { vec4 m[16]; for (int j = 0; j < 4; j++) for (int i = 0; i < 4; i++) m[4 * j + i] = lu(q + ivec2(i - 1, j - 1)); c = neuf(m, 1.0, -1.0, 4.0, -1.0, 1.0, 2.0, 0.129633); }
	COLOR = vec4(c, 1.0);
}
