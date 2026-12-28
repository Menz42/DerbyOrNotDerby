shader_type canvas_item;
render_mode blend_disabled, unshaded;
#include "hd.gdshaderinc"
void fragment() {
	ivec2 p = ivec2(UV * taille); vec4 m[16]; for (int j = 0; j < 4; j++) for (int i = 0; i < 4; i++) m[4 * j + i] = lu(p + ivec2(i - 2, j - 2));
	COLOR = vec4(neuf(m, 1.0, -1.0, 4.0, -1.0, 1.0, 2.0, 0.129633), 1.0);
}
