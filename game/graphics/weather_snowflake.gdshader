shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, depth_draw_never;

// World-space flakes are lit by the real sun, helmet lamp and headlights.
// Reject shelter in the vertex stage: previously spawned particles can enter
// the house even if an emitter has already moved outside.
uniform float density : hint_range(0.0,1.0) = 0.6;
uniform vec3 shelter_half = vec3(4.29,2.1,2.48);
uniform vec3 shelter_center = vec3(0.0,1.55,0.0);
void vertex() {
 vec3 centre = MODEL_MATRIX[3].xyz;
 vec3 box = abs(centre - shelter_center);
 float keep = float(!all(lessThanEqual(box, shelter_half)));
 float rank = fract(float(INSTANCE_ID + 1) * 0.6180339887);
 keep *= step(rank, density);
 // Preserve per-particle size, not the basis orientation: this is a billboard.
 vec2 scale_xy = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
 MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
 MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
 VERTEX.xy *= scale_xy * keep;
}
void fragment() {
 vec2 uv = UV * 2.0 - 1.0;
 float edge = 1.0 - smoothstep(0.48,1.0,dot(uv,uv));
 ALBEDO = vec3(0.85,0.90,0.95);
 ROUGHNESS = 0.96;
 ALPHA = edge * COLOR.a * 0.80;
}
