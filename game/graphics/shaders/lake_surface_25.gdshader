shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// One opaque sheet, no alpha, full-lake animation, refraction or screen reads.
// R/G cover 290 x 198 m; B/A cover 16 x 16 m around the scripted ice break.
uniform sampler2D lake_masks : repeat_disable, filter_linear_mipmap;
uniform sampler2D powder_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 lake_min;
uniform vec2 lake_size;
uniform vec2 break_center;
varying vec2 world_xz;
void vertex(){world_xz=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;}
void fragment(){
 vec2 p=world_xz; vec2 rel=p-break_center;
 vec2 macro=texture(lake_masks,(p-lake_min)/lake_size).rg;
 vec3 powder=texture(powder_color,p*.68).rgb;
 float grain=dot(powder,vec3(.21,.72,.07));
 // The fresh break displaces powder, with a damp band rather than another uniform blue ring.
 float dist=length(rel/vec2(1.77,1.2));
 // The original opaque ice still contributes at the centre of each frost patch:
 // unlike a black/white reflectivity mask it does not turn banks of powder into
 // high-contrast camera-horizontal bands when viewed near the horizon.
 // At a grazing view many metres of depth fit into one screen pixel. Limit
 // apparent macro contrast to what that pixel can resolve; no camera-facing
 // geometry, screen-space texture, transparency or additional texture tap.
 float footprint=length(fwidth(p));
 float resolved=1.-smoothstep(.20,1.35,footprint);
 float veil=mix(.58,macro.r,mix(.16,1.,resolved));
 float snow=mix(.29,.92,veil);
 float cover=clamp(snow+(grain-.70)*.14,0.,1.);
 float wet=1.-smoothstep(1.05,2.4,dist);
 cover*=1.-wet*.91;
 vec2 line=vec2(0.);
 if(max(abs(rel.x),abs(rel.y))<8.){line=texture(lake_masks,rel/16.+.5).ba;}
 float cloud=clamp(macro.g*.87+grain*.13,0.,1.);
 vec3 ice=mix(vec3(.32,.43,.455),vec3(.55,.65,.655),cloud);
 ice=mix(ice,vec3(.085,.17,.19),wet*.73);
 ice=mix(ice,vec3(.067,.12,.128),line.x*.83);
 ice+=line.y*vec3(.23,.25,.25);
 vec2 edge_dist=min(p-lake_min,lake_min+lake_size-p);
 float shelved=1.-smoothstep(.4,3.8,min(edge_dist.x,edge_dist.y));
 cover=mix(cover,1.,shelved);
 ALBEDO=mix(ice,powder*(1.+shelved*.025),cover);
 // Wind-scoured winter ice is cloudy and etched; only the immediate wetted
 // margin has a stronger glint. All of the break/water geometry is unmodified.
 ROUGHNESS=mix(mix(.71+.085*cloud,.92,cover),.44,wet*.88);
 SPECULAR=mix(mix(.25,.19,cover),.37,wet);
 float near_grain=1.-smoothstep(19.,48.,length(CAMERA_POSITION_WORLD.xz-p));
 NORMAL_MAP=vec3(.5,.5,1.); NORMAL_MAP_DEPTH=0.;
 if(near_grain>.01){
  NORMAL_MAP=texture(grain_normal,p*.68).rgb;
  NORMAL_MAP_DEPTH=mix(.075,.24,cover)*near_grain;
 }
}
