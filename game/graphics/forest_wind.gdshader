shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Shared by all instanced LODs. Existing ArcticWeather is the sole wind source.
uniform sampler2D needle_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float wind_strength : hint_range(0.0,1.0) = 0.32;
uniform vec2 wind_direction = vec2(1.0, 0.09);
varying vec3 local_point;
varying vec4 appearance;

void vertex() {
	local_point = VERTEX;
	appearance = COLOR;
	vec3 center = MODEL_MATRIX[3].xyz;
	float phase = dot(center.xz, vec2(0.143, 0.217));
	float gust = sin(TIME * 0.86 + phase) * 0.62 + sin(TIME * 1.69 + phase * 1.31) * 0.38;
	float height = clamp(VERTEX.y / 8.0, 0.0, 1.0);
	float reach = clamp(length(VERTEX.xz) * 0.75, 0.0, 1.0);
	// Roots do not move. The loaded branch and its actual snow skin move
	// together, with small amplitude relative to flexible needle tips.
	float flex = height * height * 0.04 + reach * clamp(VERTEX.y * 0.25, 0.0, 1.0) * 0.052;
	vec3 local_wind = normalize(transpose(mat3(MODEL_MATRIX)) * normalize(vec3(wind_direction.x, 0.0, wind_direction.y)));
	VERTEX += local_wind * flex * wind_strength * gust;
}

void fragment() {
	// Stage18 UVs for all solid wood/snow are exactly V=0.875
	// (white atlas island). Needle cards use V=0.006..0.744.
	vec4 atlas = vec4(1.0);
	if (UV.y < 0.75) {
		atlas = texture(needle_atlas, UV);
		// Low polar sun stretches low-opacity needle fringes across the snow in
		// dense ribbons. In the shadow map, keep the solid needle cores; keep
		// the original fully detailed visible cutout and the opaque wood/snow.
		float coverage_cutoff = IN_SHADOW_PASS ? 0.56 : 0.23;
		if (atlas.a < coverage_cutoff) { discard; }
	}
	vec3 base = appearance.rgb;
	float snow = smoothstep(0.28, 0.60, max(base.r, max(base.g, base.b)));
	float bark = (1.0 - snow) * smoothstep(0.004, 0.035, base.r - base.g);
	// Very soft bark striation; the large grooves are baked in the bole mesh.
	float striation = 0.0;
	if (bark > 0.0) {
		striation = sin(local_point.x * 91.0 + local_point.z * 71.0
			+ sin(local_point.y * 3.2) * 0.65);
	}
	float powder = (UV.y < 0.75) ? smoothstep(0.025, 0.34, atlas.b - atlas.r) : 0.0;
	vec3 needle_base = base * ((UV.y < 0.75) ? mix(0.70, 1.18, atlas.g) : 1.12);
	vec3 winter_leaf = mix(needle_base, vec3(0.70, 0.78, 0.81) * mix(0.78, 1.0, atlas.g), powder * 0.83);
	ALBEDO = winter_leaf * (1.0 + bark * striation * 0.095) * mix(1.20, 1.0, snow);
	ALPHA = atlas.a;
	ALPHA_SCISSOR_THRESHOLD = 0.23;
	// Approximate subtle diffuse scattering through thin spruce needles.
	EMISSION = base * 0.009 * (1.0 - bark) * (1.0 - snow);
	ROUGHNESS = mix(0.87, 0.93, max(snow, powder));
	SPECULAR = mix(0.29, 0.36, snow);
}
