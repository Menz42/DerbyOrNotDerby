// 3x3 tent upsample of the coarser level, added to this level.
void main(){
  vec2 t = u_rcp;
  vec3 s  = textureLod(u_e, v_uv + t*vec2(-1.0, 1.0), 0.0).rgb
          + textureLod(u_e, v_uv + t*vec2( 0.0, 1.0), 0.0).rgb*2.0
          + textureLod(u_e, v_uv + t*vec2( 1.0, 1.0), 0.0).rgb
          + textureLod(u_e, v_uv + t*vec2(-1.0, 0.0), 0.0).rgb*2.0
          + textureLod(u_e, v_uv, 0.0).rgb*4.0
          + textureLod(u_e, v_uv + t*vec2( 1.0, 0.0), 0.0).rgb*2.0
          + textureLod(u_e, v_uv + t*vec2(-1.0,-1.0), 0.0).rgb
          + textureLod(u_e, v_uv + t*vec2( 0.0,-1.0), 0.0).rgb*2.0
          + textureLod(u_e, v_uv + t*vec2( 1.0,-1.0), 0.0).rgb;
  o = vec4(s/16.0 + textureLod(u_b, v_uv, 0.0).rgb, 1.0);
}
