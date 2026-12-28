// colour * A + B on the full picture. A and B are half size and carry their
// distance: of the four texels around, those at this pixel's distance count, so
// light never spills over an outline.
void main(){
  ivec2 q = ivec2(gl_FragCoord.xy);
  vec3 c = texelFetch(u_c, q, 0).rgb;
  float z = texelFetch(u_d, q, 0).r;
  o = vec4(c, 1.0);
  if (z <= 1.0) return;
  // away from outlines the filtered texel is right
  vec4 e = textureLod(u_a, v_uv, 0.0);
  if (abs(e.a - z) < 0.004 * z + 1.0) { o.rgb = c * e.rgb + textureLod(u_b, v_uv, 0.0).rgb; return; }
  ivec2 s = textureSize(u_a, 0);
  vec2 f = v_uv * vec2(s) - 0.5; ivec2 b = ivec2(floor(f)); f -= vec2(b);
  vec3 A = vec3(0.0), B = vec3(0.0); float w = 0.0;
  for (int i = 0; i < 4; i++) {
    ivec2 d = ivec2(i & 1, i >> 1), t = clamp(b + d, ivec2(0), s - 1);
    vec4 a = texelFetch(u_a, t, 0);
    float k = (d.x == 1 ? f.x : 1.0 - f.x) * (d.y == 1 ? f.y : 1.0 - f.y) + 0.002;
    k *= 1.0 / (1e-4 + max(0.0, abs(a.a - z) / z - 0.012));
    A += a.rgb * k; B += texelFetch(u_b, t, 0).rgb * k; w += k;
  }
  o.rgb = c * (A / w) + B / w;
}
