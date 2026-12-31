shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_burley;
// A single shared shader for each store. Fading is per instance from the snow
// clock; no per-mark CPU updates, and vertex alpha feathers the outline.
uniform float snow_clock=0.0;
uniform float fade_start=90.0;
uniform float fade_end=720.0;
uniform bool boot_print=false;
varying float cover;
void vertex(){
	float delta=snow_clock-INSTANCE_CUSTOM.x*4096.0;
	float age=delta<(-2.0)?delta+4096.0:max(0.0,delta);
	cover=smoothstep(fade_start,fade_end,age);
	if(INSTANCE_CUSTOM.y>0.5){
		VERTEX.x=-VERTEX.x;
		NORMAL.x=-NORMAL.x;
	}
	// A covered print loses contrast and relief. Boot edges retreat with
	// the same effective scale exposed by transform_for().
	VERTEX.y*=mix(1.0,0.12,cover);
	if(boot_print){VERTEX.xz*=mix(1.0,0.005,cover);}
}
void fragment(){
	ALBEDO=COLOR.rgb;
	ROUGHNESS=0.94;
	SPECULAR=0.08;
	ALPHA=COLOR.a*(1.0-cover);
}
