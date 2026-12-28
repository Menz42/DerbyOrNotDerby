const float YS = 1.0 / 1.1765;   // the game's vertical pixel aspect
const float PAL = 256.0 / 240.0; // u_proj assumes 240 lines; this game shows 256
float cy(){ return 1.0 - (1.0 - u_proj.z) / PAL; }
vec3 view(vec2 uv, float z){     // view space, x right, y down, z forward
  return vec3((uv.x - u_proj.y) * u_proj.w * u_proj.x * z, -(uv.y - cy()) * PAL * u_proj.x * z * YS, z);
}
vec2 screen(vec3 p){
  return vec2(p.x / (p.z * u_proj.x * u_proj.w) + u_proj.y, cy() - p.y / (p.z * PAL * u_proj.x * YS));
}
// Surface direction of every 3D pixel (from depth; rounded on car bodies), which
// pixels are cars, and the shadow the cars throw on everything else.
//   rg: normal.xy (view, z < 0)   b: car height 0..1 (0 = not a car)   a: light left
uniform vec4 u_k0; uniform vec4 u_k1; uniform vec4 u_k2; uniform vec4 u_k3;
uniform vec4 u_k4; uniform vec4 u_k5; uniform vec4 u_k6; uniform vec4 u_sun;
const vec3 HALF = vec3(185.0, 500.0, 125.0);
vec4 unpack(float f){
  float x = mod(f, 256.0), y = mod(floor(f / 256.0), 256.0), z = floor(f / 65536.0);
  vec3 q = vec3(x, y, z) / 255.0 * 2.0 - 1.0;
  return vec4(q, sqrt(max(0.0, 1.0 - dot(q, q))));
}
vec3 rot(vec4 q, vec3 v){ return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v); }
// Two depth texels can fall on one pixel (the picture is drawn at another size
// than the window): measure over a few pixels, on the side without an edge.
ivec2 full(vec2 uv){ ivec2 s = textureSize(u_d, 0); return clamp(ivec2(uv * vec2(s)), ivec2(0), s - 1); }
vec3 at(ivec2 q){ vec2 uv = (vec2(clamp(q, ivec2(0), ivec2(u_size) - 1)) + 0.5) * u_rcp; return view(uv, texelFetch(u_d, full(uv), 0).r); }
vec3 face(vec3 p){
  ivec2 q = ivec2(gl_FragCoord.xy);
  int s = max(2, int(ceil(u_size.y / 360.0)));
  vec3 a = at(q + ivec2(s,0)) - p, b = p - at(q - ivec2(s,0));
  vec3 d = at(q + ivec2(0,s)) - p, e = p - at(q - ivec2(0,s));
  vec3 n = normalize(cross(abs(a.z) < abs(b.z) ? a : b, abs(d.z) < abs(e.z) ? d : e));
  return dot(n, p) > 0.0 ? -n : n;
}
void main(){
  float z = texelFetch(u_d, full(v_uv), 0).r;
  o = vec4(0.0, 0.0, 0.0, 1.0);
  // sprites (HUD, sky, arrows) keep the depth of what is behind them: skip them
  if (z <= 1.0 || texelFetch(u_m, full(v_uv), 0).r < 0.5) { o.b = -1.0; return; }
  vec3 p = view(v_uv, z);
  vec4 k[7] = vec4[7](u_k0, u_k1, u_k2, u_k3, u_k4, u_k5, u_k6);
  float best = 1e9, light = 1.0; vec3 n = vec3(0.0); float h = 0.0;
  for (int i = 0; i < 7; i++) {
    if (k[i].w < 0.0) continue;
    vec3 d = p - k[i].xyz;
    if (dot(d, d) > 1.7e6) continue;
    vec4 q = unpack(k[i].w), iq = vec4(-q.xyz, q.w);
    vec3 l = rot(iq, d) - vec3(0.0, -15.0, HALF.z);
    vec3 a = abs(l) / (HALF * vec3(1.12, 1.06, 1.25) + 6.0);
    float in_ = max(a.x, max(a.y, a.z));
    if (in_ < 1.0 && l.z > -HALF.z + 26.0) {
      if (in_ < best) {
        best = in_;
        vec3 e = l / HALF; e.z = max(e.z, -0.6);
        // rounded box: flat in the middle of a panel, turning at its edges
        n = rot(q, normalize(sign(e) * pow(abs(e), vec3(2.2, 3.0, 1.4)) / HALF * 185.0 + vec3(0.0, 0.0, 0.12)));
        h = clamp((l.z + HALF.z) / (2.0 * HALF.z), 0.05, 1.0);
      }
    } else {
      // sun ray against the body: soft slab test, wider with distance
      vec3 s = rot(iq, u_sun.xyz);
      vec3 b = HALF * vec3(0.92, 0.94, 0.8);
      float t = max(0.0, (0.0 - l.z) / max(s.z, 0.15));      // where the ray is mid-body
      vec2 c = abs(l.xy + s.xy * t) - b.xy;
      float dist = length(max(c, 0.0)) + min(max(c.x, c.y), 0.0);
      float shade = (1.0 - smoothstep(-45.0, 45.0, dist)) * step(l.z, HALF.z);
      // contact: dark right under the sills
      vec2 g = abs(l.xy) - b.xy;
      float under = (1.0 - smoothstep(-60.0, 90.0, length(max(g, 0.0)) + min(max(g.x, g.y), 0.0)))
                  * (1.0 - smoothstep(-HALF.z, HALF.z, l.z));
      light = min(light, 1.0 - max(shade * 0.75, under * 0.85));
    }
  }
  vec3 f = face(p);
  if (h > 0.0) f = normalize(f + n * 1.1);
  if (f.z > -0.02) f = normalize(vec3(f.xy, -0.02));
  o = vec4(f.xy, h, h > 0.0 ? 1.0 : light);
}
