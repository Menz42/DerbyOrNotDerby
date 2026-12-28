shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "hd.gdshaderinc"
vec4 bord(ivec2 p) { ivec2 t = ivec2(taille); if (p.x < 0) p.x += 2 * ((1 - p.x) / 2); if (p.y < 0) p.y += 2 * ((1 - p.y) / 2); if (p.x >= t.x) p.x -= 2 * ((p.x - t.x + 2) / 2); if (p.y >= t.y) p.y -= 2 * ((p.y - t.y + 2) / 2); return lu(p); }
void fragment() {
	ivec2 p = ivec2(UV * taille); vec3 c = lu(p).rgb;
	if (((p.x + p.y) & 1) == 1) { vec4 m[16]; for (int j = 0; j < 4; j++) for (int i = 0; i < 4; i++) { int a = i - 1, b = j - 1; m[4 * j + i] = bord(p + ivec2(a + b - 1, b - a)); } c = neuf(m, 0.0, 0.0, 0.0, 0.0, 0.0, 2.0, 0.175068); }
	COLOR = vec4(c, 1.0);
}
