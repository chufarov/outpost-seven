
// Canonical valley route is baked as distance in a tiny, mipmapped R8 map.
// Close and distant permutations share this exact world-space snow/route colour contract.
// No road surface at a second elevation can cross/intersect terrain triangles.
uniform sampler2D route_distance : repeat_disable, filter_linear_mipmap;
uniform sampler2D snow_color : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
#ifndef SNOW_FAR
uniform sampler2D snow_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D packed_normal : hint_normal, repeat_enable, filter_linear_mipmap;
#endif
uniform sampler2D macro_map : repeat_enable, filter_linear_mipmap;
uniform sampler2D rock_map : source_color, repeat_enable, filter_linear_mipmap;
uniform vec2 route_origin = vec2(-160., -24.);
uniform vec2 route_size = vec2(400., 880.);
varying vec3 world_pos;
varying vec3 world_n;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 xz = world_pos.xz;
	vec2 route_uv = (xz - route_origin) / route_size;
	float d = texture(route_distance, route_uv).r * 16.0;
	float inside = step(0.,route_uv.x)*step(route_uv.x,1.)*step(0.,route_uv.y)*step(route_uv.y,1.);
	d = mix(16., d, inside);
	float broad = texture(macro_map, xz * .039).r;
	float drift = texture(macro_map, xz * vec2(.09,.19) + vec2(.38,.12)).r;
	// Unpaved, windblown road: rolled centre, feathered shoulders and interrupted edges.
	float edge = (drift-.5)*1.5 + (broad-.5)*1.1;
	float compacted = 1.0-smoothstep(1.45+edge*.35, 4.0+edge,d);
	float shoulder = smoothstep(1.9,3.8,d)*(1.0-smoothstep(3.8,5.6,d));
	float ruts = 1.0-smoothstep(.22,.62,abs(d-.92));
	float age = compacted*(.68+.20*drift) + ruts*.11;
	vec3 powder = texture(snow_color, xz * .68).rgb;
	// At grazing angles a pixel covers much more ground, so retain the near
	// windpack grains while suppressing broad painted-looking tonal ribbons.
	// The unchanged route distance/edge/age masks above still control compaction.
	float resolved = 1.0-smoothstep(.04,.40,length(fwidth(xz)));
	float packed_grain = clamp((powder.r-.66)*3.4,-.17,.17);
	float packed_patch = smoothstep(.34,.66,drift)-.5;
	powder *= 1.025 + ((broad-.5)*.064+(drift-.5)*.024)*mix(.25,1.0,resolved) + shoulder*(.024+.036*packed_patch);
	vec3 old_snow = powder*vec3(.765,.805,.835)*(1.0+packed_grain*(.72+shoulder*.28)+packed_patch*.16);
	vec3 snow = mix(powder,old_snow,clamp(age,0.,1.));
	float slope = 1.0-clamp(normalize(world_n).y,0.,1.);
	float exposed = smoothstep(.19,.42,slope + (broad-.5)*.11) * smoothstep(5.,22.,world_pos.y);
	ALBEDO = snow;
	if (exposed > .015) { ALBEDO = mix(snow,texture(rock_map, xz * .23).rgb,exposed); }
#ifndef SNOW_FAR
#ifdef SNOW_ECONOMY
	float camera_distance = length((CAMERA_POSITION_WORLD-world_pos).xz);
	float normal_fade = 1.0-smoothstep(32.,60.,camera_distance);
	float detail_fade = 1.0-smoothstep(18.,42.,camera_distance);
	vec2 varied = vec2(0.);
	if (normal_fade > .015) {
		varied = texture(snow_normal, xz*.68).xy*2.0-1.0;
		if (compacted > .015) { varied = mix(varied,texture(packed_normal,xz*.47).xy*2.0-1.0,compacted*.7); }
		if (detail_fade > .015) { varied += (texture(snow_normal,xz*6.1+vec2(.13,.41)).xy*2.0-1.0)*.38*detail_fade; }
	}
	NORMAL_MAP = vec3(varied*.5+.5,1.0);
	NORMAL_MAP_DEPTH = (mix(.42,.26,compacted)+shoulder*.06)*mix(.4,1.,detail_fade)*normal_fade;
#else
	float camera_distance = length((CAMERA_POSITION_WORLD-world_pos).xz);
	float detail_fade = 1.0-smoothstep(18.,100.,camera_distance);
	vec3 n1 = texture(snow_normal, xz*.68).xyz*2.0-1.0;
	vec2 varied = n1.xy;
	if (compacted > .015) { varied = mix(varied,texture(packed_normal,xz*.47).xy*2.0-1.0,compacted*.7); }
	if (detail_fade > .015) { varied += (texture(snow_normal,xz*6.1+vec2(.13,.41)).xy*2.0-1.0)*.38*detail_fade; }
	NORMAL_MAP = vec3(varied*.5+.5,1.0);
	NORMAL_MAP_DEPTH = (mix(.42,.26,compacted)+shoulder*.06)*mix(.4,1.,detail_fade);
#endif
#endif
	ROUGHNESS = clamp(mix(.89,.73,compacted)+(.5-drift)*.15,.62,.97);
	SPECULAR = mix(.25,.36,compacted*.55);
	METALLIC = 0.;
}
