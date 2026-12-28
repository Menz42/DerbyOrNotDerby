// Glow + light grade on 3D pixels; every other pixel (HUD, sprites, FMV) is
// written back unchanged.
uniform vec4 u_k;    // glow, contrast, saturation, vignette
uniform vec3 u_warm; // highlight tint
void main(){
  ivec2 p = ivec2(gl_FragCoord.xy) - u_org;
  if (texelFetch(u_m, p, 0).r < 0.5) { o = vec4(texelFetch(u_s, p, 0).rgb, 1.0); return; }
  vec3 c = texelFetch(u_c, p, 0).rgb;
  vec3 g = textureLod(u_g, v_uv, 0.0).rgb * (u_k.x / 4.0); // four levels summed
  float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
  vec3 x = mix(vec3(l), c, u_k.z);                      // saturation
  x = clamp(x, 0.0, 1.0);
  x = mix(x, x*x*(3.0 - 2.0*x), u_k.y);                 // gentle S-curve
  x *= mix(vec3(1.0), u_warm, smoothstep(0.55, 1.0, l)); // warm highlights
  vec2 q = v_uv - 0.5;
  x *= 1.0 - u_k.w * smoothstep(0.25, 0.75, dot(q, q) * 2.0); // faint vignette
  x = 1.0 - (1.0 - x) * (1.0 - clamp(g, 0.0, 1.0));     // screen-blend the glow
  o = vec4(x, 1.0);
}
