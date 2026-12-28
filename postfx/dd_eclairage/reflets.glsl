const float YS = 1.0 / 1.1765;   // the game's vertical pixel aspect
const float PAL = 256.0 / 240.0; // u_proj assumes 240 lines; this game shows 256
float cy(){ return 1.0 - (1.0 - u_proj.z) / PAL; }
vec3 view(vec2 uv, float z){     // view space, x right, y down, z forward
  return vec3((uv.x - u_proj.y) * u_proj.w * u_proj.x * z, -(uv.y - cy()) * PAL * u_proj.x * z * YS, z);
}
vec2 screen(vec3 p){
  return vec2(p.x / (p.z * u_proj.x * u_proj.w) + u_proj.y, cy() - p.y / (p.z * PAL * u_proj.x * YS));
}
// The picture is lit as  colour * A + B.  Both are worked out at half size and
// put on the full picture by applique.glsl.
uniform vec4 u_h;
float haze(float z){ return u_h.w * (1.0 - exp(-max(0.0, z - 3500.0) / 14000.0)); }
float dist(){ ivec2 s = textureSize(u_d, 0); return texelFetch(u_d, clamp(ivec2(v_uv * vec2(s)), ivec2(0), s - 1), 0).r; }
// B: what the car paint and the asphalt reflect, the sun's glint, the haze.
uniform vec4 u_sun; uniform vec4 u_up;
uniform vec4 u_r;    // reflection, glint, edge (Fresnel) boost, road sheen
void main(){
  vec4 k = texelFetch(u_v, ivec2(gl_FragCoord.xy), 0);
  float z = dist(), a = haze(z);
  o = vec4(0.0, 0.0, 0.0, z);
  if (z <= 1.0 || k.b < 0.0) return;
  o.rgb = u_h.rgb * a;
  float ground = 0.0;
  if (k.b == 0.0) {                  // bare asphalt is grey, grass is not
    vec3 n0 = vec3(k.rg, -sqrt(max(0.0, 1.0 - dot(k.rg, k.rg))));
    vec3 c = textureLod(u_c, v_uv, 0.0).rgb;
    float hi = max(c.r, max(c.g, c.b)), lo = min(c.r, min(c.g, c.b));
    ground = smoothstep(0.85, 0.97, dot(n0, u_up.xyz)) * (1.0 - smoothstep(0.15, 0.55, (hi - lo) / (hi + 0.06))) * k.a;
    if (ground <= 0.0) return;
  }
  vec3 p = view(v_uv, z);
  vec3 n = vec3(k.rg, -sqrt(max(0.0, 1.0 - dot(k.rg, k.rg))));
  vec3 v = normalize(p);
  if (dot(n, v) > -0.02) n = normalize(n - v * (dot(n, v) + 0.02));
  bool road = k.b == 0.0;
  if (road) n = u_up.xyz;
  vec3 m = reflect(v, n);
  // The world around is only known through the picture: look the direction up
  // in it, folding what is behind the camera to the front.
  float up = dot(m, u_up.xyz);
  vec3 h = road ? m : normalize(vec3(m.x, m.y, abs(m.z) + 0.35));
  if (h.z < 0.05) h.z = 0.05;
  vec2 uv = screen(h * 1000.0);
  uv = vec2(1.0 - abs(1.0 - mod(uv.x, 2.0)), clamp(uv.y, 0.02, 0.98));
  if (up > 0.0) uv.y = max(uv.y, 0.60 + 0.36 * clamp(up * 1.6, 0.0, 1.0));
  vec3 env = textureLod(u_e, uv, 0.0).rgb;
  env = mix(env * 0.55, env * 1.15 + 0.05, smoothstep(-0.10, 0.18, up));   // dark road below the horizon
  float fr = 0.05 + 0.95 * pow(1.0 - clamp(-dot(n, v), 0.0, 1.0), 5.0);
  float g = max(0.0, dot(m, u_sun.xyz));
  vec3 b;
  if (road) {                                    // asphalt: only at grazing angles
    b = u_r.w * ground * (env * pow(1.0 - clamp(-dot(n, v), 0.0, 1.0), 4.0) + vec3(1.0, 0.92, 0.78) * pow(g, 24.0) * 0.35);
  } else {
    float body = smoothstep(0.16, 0.34, k.b);                        // not the tyres
    float gloss = u_r.x * body * clamp(0.30 + u_r.z * fr, 0.0, 0.9);
    b = env * mix(env, vec3(1.0), 0.35) * gloss * 1.05
      + vec3(1.0, 0.94, 0.82) * (pow(g, 90.0) * 1.3 + pow(g, 14.0) * 0.16) * u_r.y * body;
  }
  o.rgb += b * (1.0 - a);
}
