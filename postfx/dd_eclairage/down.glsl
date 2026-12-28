// 13-tap downsample (Jimenez 2014): stable, no fireflies.
void main(){
  vec2 t = u_rcp;
  vec3 a = textureLod(u_e, v_uv + t*vec2(-1.0, 1.0), 0.0).rgb;
  vec3 b = textureLod(u_e, v_uv + t*vec2( 0.0, 1.0), 0.0).rgb;
  vec3 c = textureLod(u_e, v_uv + t*vec2( 1.0, 1.0), 0.0).rgb;
  vec3 d = textureLod(u_e, v_uv + t*vec2(-0.5, 0.5), 0.0).rgb;
  vec3 e = textureLod(u_e, v_uv + t*vec2( 0.5, 0.5), 0.0).rgb;
  vec3 f = textureLod(u_e, v_uv + t*vec2(-1.0, 0.0), 0.0).rgb;
  vec3 g = textureLod(u_e, v_uv, 0.0).rgb;
  vec3 h = textureLod(u_e, v_uv + t*vec2( 1.0, 0.0), 0.0).rgb;
  vec3 i = textureLod(u_e, v_uv + t*vec2(-0.5,-0.5), 0.0).rgb;
  vec3 j = textureLod(u_e, v_uv + t*vec2( 0.5,-0.5), 0.0).rgb;
  vec3 k = textureLod(u_e, v_uv + t*vec2(-1.0,-1.0), 0.0).rgb;
  vec3 l = textureLod(u_e, v_uv + t*vec2( 0.0,-1.0), 0.0).rgb;
  vec3 m = textureLod(u_e, v_uv + t*vec2( 1.0,-1.0), 0.0).rgb;
  vec3 s = (d+e+i+j)*0.125 + (a+c+k+m)*0.03125 + (b+f+h+l)*0.0625 + g*0.125;
  o = vec4(s, 1.0);
}
