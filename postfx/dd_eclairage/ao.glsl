const float YS = 1.0 / 1.1765;   // the game's vertical pixel aspect
const float PAL = 256.0 / 240.0; // u_proj assumes 240 lines; this game shows 256
float cy(){ return 1.0 - (1.0 - u_proj.z) / PAL; }
vec3 view(vec2 uv, float z){     // view space, x right, y down, z forward
  return vec3((uv.x - u_proj.y) * u_proj.w * u_proj.x * z, -(uv.y - cy()) * PAL * u_proj.x * z * YS, z);
}
vec2 screen(vec3 p){
  return vec2(p.x / (p.z * u_proj.x * u_proj.w) + u_proj.y, cy() - p.y / (p.z * PAL * u_proj.x * YS));
}
// r: ambient occlusion from depth (corners, wall feet, wheel arches).
// g: sun shadow of everything on screen, by walking the depth towards the sun.
uniform vec4 u_sun;
void main(){
  float z = textureLod(u_d, v_uv, 0.0).r;
  if (z <= 1.0) { o = vec4(1.0); return; }
  vec3 p = view(v_uv, z);
  vec2 e = u_rcp;
  vec3 px1 = view(v_uv + vec2(e.x, 0), textureLod(u_d, v_uv + vec2(e.x, 0), 0.0).r) - p;
  vec3 px0 = p - view(v_uv - vec2(e.x, 0), textureLod(u_d, v_uv - vec2(e.x, 0), 0.0).r);
  vec3 py1 = view(v_uv + vec2(0, e.y), textureLod(u_d, v_uv + vec2(0, e.y), 0.0).r) - p;
  vec3 py0 = p - view(v_uv - vec2(0, e.y), textureLod(u_d, v_uv - vec2(0, e.y), 0.0).r);
  vec3 dx = abs(px1.z) < abs(px0.z) ? px1 : px0, dy = abs(py1.z) < abs(py0.z) ? py1 : py0;
  vec3 n = normalize(cross(dx, dy)); if (dot(n, p) > 0.0) n = -n;
  const float R = 260.0;
  float r = min(R / (z * u_proj.x), 0.12);
  float a0 = 6.2831853 * fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
  float sum = 0.0;
  for (int i = 0; i < 10; i++) {
    float t = (float(i) + 0.5) / 10.0, a = a0 + float(i) * 2.3999632;
    vec2 uv = v_uv + vec2(cos(a) / u_proj.w, sin(a)) * r * t;
    float sz = textureLod(u_d, uv, 0.0).r;
    if (sz <= 1.0) continue;
    vec3 v = view(uv, sz) - p;
    float l2 = dot(v, v);
    sum += max(0.0, dot(v, n) / sqrt(l2 + 1.0) - 0.12) * max(0.0, 1.0 - l2 / (R * R));
  }
  float ao = clamp(1.0 - sum / 10.0 * 2.6, 0.0, 1.0);
  ao = mix(ao, 1.0, smoothstep(12000.0, 26000.0, z));
  float sh = 0.0, j = fract(a0 * 7.13);
  vec3 q = p + n * (6.0 + z * 0.004);
  float len = 3200.0 + z * 0.10;
  if (dot(n, u_sun.xyz) > 0.0) for (int i = 0; i < 32; i++) {
    float f = (float(i) + 0.3 + j * 0.7) / 32.0;
    vec3 s = q + u_sun.xyz * len * f * f;
    if (s.z < 60.0) break;
    vec2 uv = screen(s);
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) break;
    float sz = textureLod(u_d, uv, 0.0).r;
    if (sz <= 1.0) continue;
    float g = s.z - sz;
    if (g > 5.0 + z * 0.003 && g < 260.0 + z * 0.06 + len * f * f * 0.10) { sh = 1.0 - 0.55 * f; break; }
  }
  sh *= 1.0 - smoothstep(14000.0, 26000.0, z);
  o = vec4(ao, 1.0 - sh, 0.0, 1.0);
}
