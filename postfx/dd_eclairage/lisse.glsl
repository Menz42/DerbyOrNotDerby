// Rounds the direction of the car bodies: depth is stored in steps, which drew
// fine stripes in the reflections. Averages over a few centimetres of the same
// body; everything that is not a car goes through unchanged.
const float R = 34.0;
ivec2 full(ivec2 q){ return min(ivec2((vec2(q) + 0.5) * u_rcp * vec2(textureSize(u_d, 0))), textureSize(u_d, 0) - 1); }
void main(){
  ivec2 q = ivec2(gl_FragCoord.xy);
  vec4 k = texelFetch(u_v, q, 0);
  if (k.b <= 0.0) { o = k; return; }
  float z = texelFetch(u_d, full(q), 0).r;
  vec3 n0 = vec3(k.rg, -sqrt(max(0.0, 1.0 - dot(k.rg, k.rg))));
  float r = clamp(R / (z * u_proj.x) * u_size.y, 3.0, u_size.y / 30.0);
  vec3 s = n0; float w = 1.0;
  for (int i = 0; i < 16; i++) {
    float a = float(i) * 2.3999632, l = r * sqrt((float(i) + 0.5) / 16.0);
    ivec2 t = clamp(q + ivec2(round(vec2(cos(a), sin(a)) * l)), ivec2(0), ivec2(u_size) - 1);
    vec4 b = texelFetch(u_v, t, 0);
    if (b.b <= 0.0) continue;
    vec3 n = vec3(b.rg, -sqrt(max(0.0, 1.0 - dot(b.rg, b.rg))));
    float g = smoothstep(0.55, 0.9, dot(n, n0)) * (1.0 - smoothstep(60.0, 110.0, abs(texelFetch(u_d, full(t), 0).r - z)));
    s += n * g; w += g;
  }
  s = normalize(s);
  o = vec4(s.xy, k.ba);
}
