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
// A: sun, shadows, occlusion.
uniform vec4 u_sun; uniform vec4 u_up;
uniform vec4 u_l;    // shadow depth, occlusion, sun on cars, sun on scenery
void main(){
  vec4 k = texelFetch(u_v, ivec2(gl_FragCoord.xy), 0);
  float z = dist();
  o = vec4(1.0, 1.0, 1.0, z);
  if (z <= 1.0 || k.b < 0.0) return;
  vec2 as_ = textureLod(u_a, v_uv, 0.0).rg; float ao = as_.r;
  vec3 n = vec3(k.rg, -sqrt(max(0.0, 1.0 - dot(k.rg, k.rg))));
  float car = k.b, s = dot(n, u_sun.xyz), up = dot(n, u_up.xyz), gloss = 0.0;
  vec3 lit;
  if (car > 0.0) {
    vec3 warm = vec3(1.0, 0.92, 0.78), sky = vec3(0.86, 0.94, 1.06);
    lit = mix(vec3(1.0), sky * (0.80 + 0.14 * up) + warm * clamp(s, 0.0, 1.0) * 0.50, u_l.z);
    lit *= 1.0 - 0.11 * smoothstep(0.16, 0.34, car);                 // under the coat's reflection
  } else {
    float flat_ = smoothstep(0.7, 0.95, up);
    lit = mix(vec3(1.0), vec3(0.74, 0.79, 0.88) + vec3(0.52, 0.43, 0.27) * clamp(s * 0.5 + 0.5, 0.0, 1.0), u_l.w * (1.0 - flat_));
    lit *= mix(vec3(1.0), vec3(1.12, 1.08, 1.00), flat_);            // open ground in the sun
  }
  // Shadows are strongest where the sun would reach; faces turned away have none.
  float thrown = car > 0.0 ? mix(1.0, as_.g, 0.45) : min(k.a, mix(1.0, as_.g, 0.62));
  float shade = mix(1.0, thrown, u_l.x);
  vec3 tint = mix(vec3(0.78, 0.90, 1.16), vec3(1.0), shade);         // shadows go blue, not grey
  o.rgb = lit * shade * tint * mix(1.0, ao, u_l.y) * (1.0 - haze(z));
}
