shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D frost_map : repeat_enable, filter_linear_mipmap;
varying vec3 world_p;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 float crystals=texture(frost_map,world_p.xy*5.2).r;
 float frost=(1.-smoothstep(.085,.44,world_p.y))*smoothstep(.38,.72,crystals);
 float rim=pow(1.-abs(dot(normalize(NORMAL),normalize(VIEW))),3.);
 ALBEDO=mix(vec3(.12,.19,.25),vec3(.69,.78,.85),frost);
 ROUGHNESS=mix(.11,.76,frost);
 SPECULAR=.52;METALLIC=0.;
 ALPHA=clamp(.055+rim*.16+frost*.34,0.,.48);
}
