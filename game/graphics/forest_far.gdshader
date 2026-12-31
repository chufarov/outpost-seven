shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Distant branches move less than a screen pixel at the configured LOD
// distances. The same geometry, alpha atlas, color and specular response remain.
uniform sampler2D needle_atlas : source_color, filter_linear_mipmap, repeat_disable;
varying vec4 appearance;
void vertex() { appearance = COLOR; }
void fragment() {
	// Stage18 UVs for all solid wood/snow are exactly V=0.875
	// (white atlas island). Needle cards use V=0.006..0.744.
	vec4 atlas = vec4(1.0);
	if (UV.y < 0.75) {
		atlas = texture(needle_atlas, UV);
		// Reject transparent portions of the authored foliage tile
		// before lighting/striation, keeping the original coverage threshold.
		if (atlas.a < 0.23) { discard; }
	}
	vec3 base = appearance.rgb;
	float snow = smoothstep(0.28, 0.60, max(base.r, max(base.g, base.b)));
	float bark = (1.0 - snow) * smoothstep(0.004, 0.035, base.r - base.g);
	// Subpixel bark striations are averaged, rather than evaluated as two sine
	// waves in every distant masked fragment.
	float powder = (UV.y < 0.75) ? smoothstep(0.025, 0.34, atlas.b - atlas.r) : 0.0;
	vec3 needle_base = base * ((UV.y < 0.75) ? mix(0.70, 1.18, atlas.g) : 1.12);
	vec3 winter_leaf = mix(needle_base, vec3(0.70, 0.78, 0.81) * mix(0.78, 1.0, atlas.g), powder * 0.83);
	ALBEDO = winter_leaf * mix(1.20, 1.0, snow);
	ALPHA = atlas.a;
	ALPHA_SCISSOR_THRESHOLD = 0.23;
	EMISSION = base * 0.009 * (1.0 - bark) * (1.0 - snow);
	ROUGHNESS = mix(0.87, 0.93, max(snow, powder));
	SPECULAR = mix(0.29, 0.36, snow);
}
