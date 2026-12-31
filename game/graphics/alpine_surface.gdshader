shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// One far-scenery draw surface. Existing shared maps; three samples, no new texture.
uniform sampler2D rock_map : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D macro_map : repeat_enable, filter_linear_mipmap;
varying vec3 world_pos;
varying vec3 world_n;
void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
    world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
    vec3 p = world_pos;
    vec3 n = normalize(world_n);
    // Long-scale mottling has fixed world scale. Anchored elevation offsets
    // follow diagonal bedding across the gullies without repeated contour stripes.
    vec2 orient = vec2(p.x * .76 + p.z * .65, p.z * .76 - p.x * .65);
    float drift = texture(macro_map, orient * .0040).r;
    float stone = texture(macro_map, vec2(orient.x * .012, orient.y * .008 - p.y * .016) + vec2(.13,.71)).r;
    float strata = texture(rock_map, vec2(orient.x * .021, orient.y * .014 - p.y * .023)).g;
    float lee = dot(n.xz, vec2(.82, -.57));
    float powder = smoothstep(.54, .84, n.y + .085 * lee + (drift - .50) * .29 + (stone - .52) * .41);
    float lower = 1. - smoothstep(3., 74., p.y);
    powder = max(powder, lower * smoothstep(.47, .77, n.y) * .78);
    float grain = clamp((strata - .04) * 4.8, 0., 1.);
    float bedding = stone * .57 + grain * .28 + drift * .15;
    vec3 rock = mix(vec3(.072, .089, .111), vec3(.31, .34, .37), bedding);
    vec3 snow = mix(vec3(.52, .576, .632), vec3(.87, .89, .91), drift * .58 + stone * .42);
    ALBEDO = mix(rock, snow, powder);
    ROUGHNESS = mix(.85, .96, powder);
    SPECULAR = .18;
}
