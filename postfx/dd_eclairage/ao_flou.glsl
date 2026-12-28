// Depth-aware 4x4 blur: removes the sampling pattern, keeps the outlines.
void main(){
  float z = textureLod(u_d, v_uv, 0.0).r, w = 0.0; vec2 s = vec2(0.0);
  for (int j = -2; j <= 1; j++) for (int i = -2; i <= 1; i++) {
    vec2 uv = v_uv + (vec2(i, j) + 0.5) * u_rcp;
    float k = exp(-abs(textureLod(u_d, uv, 0.0).r - z) / (0.02 * z + 8.0)) + 1e-4;
    s += textureLod(u_a, uv, 0.0).rg * k; w += k;
  }
  o = vec4(s / w, 0.0, 1.0);
}
