shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform sampler2D base_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool use_normal = true;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic;
uniform bool use_orm = false;
uniform vec4 base_color : source_color = vec4(1.0);
uniform float base_roughness = 0.8;
uniform float snow_cover : hint_range(0.0,1.0) = 0.0;
uniform float wetness : hint_range(0.0,1.0) = 0.0;
uniform float ice_cover : hint_range(0.0,1.0) = 0.0;
varying vec3 world_normal;

void vertex() {
    world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Four cell corners at once; no lookup map, animation clock or per-frame noise.
float cloth_patch(vec2 p) {
    vec2 cell = floor(p);
    vec2 s = fract(p);
    s = s * s * (3.0 - 2.0 * s);
    vec4 k = dot(cell, vec2(17.0, 59.0)) + vec4(0.0, 17.0, 59.0, 76.0);
    vec4 v = fract(k * 0.1031);
    v = fract(v * (v + 33.33) * (v + v));
    return mix(mix(v.x, v.y, s.x), mix(v.z, v.w, s.x), s.y);
}

void fragment() {
    vec3 base = texture(base_tex, UV).rgb * base_color.rgb;
    vec3 normal_detail = use_normal ? texture(normal_tex, UV).rgb : vec3(0.5, 0.5, 1.0);
    vec2 rg = normal_detail.rg * 2.0 - 1.0;
    normal_detail.b = sqrt(max(0.0, 1.0 - dot(rg, rg))) * 0.5 + 0.5;
    vec3 orm = use_orm ? texture(orm_tex, UV).rgb : vec3(1.0, base_roughness, 0.0);

    // Both scales remain attached to the garment. Resolve to their mean when
    // sub-pixel, instead of flickering specks on the distant rider's shoulders.
    vec2 uv_span = fwidth(UV);
    float span = max(uv_span.x, uv_span.y);
    float broad = mix(cloth_patch(UV * 11.0), 0.5, smoothstep(0.35, 1.2, span * 11.0));
    float fine = mix(cloth_patch(UV * 47.0 + vec2(3.1, 5.2)), 0.5, smoothstep(0.35, 1.2, span * 47.0));
    float patchiness = 0.74 * broad + 0.26 * fine;
    float facing = normalize(world_normal).y;
    float upper = smoothstep(-0.15, 0.85, facing);
    float exposed = mix(0.14, 1.0, upper) * smoothstep(-0.8, -0.02, facing);
    float relief = clamp(0.5 + 0.2 * (rg.x + rg.y), 0.0, 1.0);
    float retention = 0.50 * patchiness + 0.11 * relief + 0.08 * (1.0 - orm.r);
    float packed = smoothstep(0.48, 0.92, snow_cover * exposed + retention);
    float powder = packed * snow_cover * mix(0.42, 0.94, upper);
    float damp = clamp(wetness * (0.76 + 0.26 * patchiness), 0.0, 1.0);
    // Hoarfrost is a thin, nonmetallic rime underneath powder. Even the
    // smoothest icy areas retain a rough lobe and the original weave.
    float rime = ice_cover * smoothstep(0.12, 0.88, 0.66 * patchiness + 0.27 * upper + 0.12 * relief);
    vec3 substrate = mix(base, base * vec3(0.64, 0.66, 0.68), damp);
    substrate = mix(substrate, vec3(0.47, 0.53, 0.55), 0.27 * rime);
    vec3 snow_tint = mix(vec3(0.68, 0.70, 0.71), vec3(0.80, 0.82, 0.82), fine);
    ALBEDO = mix(substrate, snow_tint, powder);
    float damp_rough = mix(orm.g, max(0.24, orm.g * 0.61), damp);
    ROUGHNESS = mix(mix(damp_rough, 0.30, rime * 0.83), 0.92, powder);
    NORMAL_MAP = normal_detail;
    NORMAL_MAP_DEPTH = mix(0.85 - 0.18 * rime, 0.44, powder);
    AO = mix(1.0, orm.r, 0.69 * (1.0 - 0.30 * powder));
    AO_LIGHT_AFFECT = 0.30;
    METALLIC = 0.0;
}
