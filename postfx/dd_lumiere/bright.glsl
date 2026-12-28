// Soft-knee bright pass of the lit (3D / additive) pixels, at half size.
uniform vec2 u_thr; // threshold, knee
void main(){
  vec2 r = 0.5 * u_rcp;
  float m = 0.25*(textureLod(u_m, v_uv+vec2(-r.x,-r.y),0.0).r + textureLod(u_m, v_uv+vec2(r.x,-r.y),0.0).r
                + textureLod(u_m, v_uv+vec2(-r.x, r.y),0.0).r + textureLod(u_m, v_uv+vec2(r.x, r.y),0.0).r);
  vec3 c = textureLod(u_c, v_uv, 0.0).rgb;
  float l = max(c.r, max(c.g, c.b));
  float k = u_thr.y;
  float s = clamp(l - u_thr.x + k, 0.0, 2.0*k); s = s*s / (4.0*k + 1e-5);
  float w = max(s, l - u_thr.x) / max(l, 1e-4);
  o = vec4(c * w * m, 1.0);
}
