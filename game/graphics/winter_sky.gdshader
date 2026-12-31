shader_type sky;
uniform vec3 zenith : source_color = vec3(0.27, 0.43, 0.59);
uniform vec3 horizon : source_color = vec3(0.77, 0.81, 0.83);
uniform vec3 earth : source_color = vec3(0.41, 0.43, 0.45);
uniform vec3 cloud_tint : source_color = vec3(0.86, 0.87, 0.86);
uniform float cloud_cover : hint_range(0.0,1.0) = 0.46;
uniform float cloud_scale = 3.8;
uniform vec2 cloud_offset=vec2(0.0);
uniform float sun_disc : hint_range(0.0,1.0)=0.0;
uniform float aurora_strength : hint_range(0.0,1.0)=0.0;
uniform sampler2D cloud_map : repeat_enable, filter_linear_mipmap;
// North is world -Z, the direction of Nathan's evening observation. Sampling a
// folded sheet gives its lower edge a different shape than its diffuse upper rays.
vec3 northern_curtains(float az, float y, float drift) {
 float sheet = az + 0.16 * sin(2.4 * az + drift) + 0.025 * sin(9.0 * az - drift);
 float lower = 0.32 + 0.095 * sin(2.1 * sheet + 0.4) + 0.048 * sin(5.3 * sheet - 0.2) + 0.016 * sin(11.0 * sheet);
 float h = y - lower;
 float arc = 1.0 - smoothstep(0.65, 1.85, abs(az + 0.12));
 float patch = texture(cloud_map, vec2(sheet * 0.16 + 0.35, 0.42 + drift * 0.02)).r;
 float longitudinal = sheet + 0.21 * h;
 float fine = texture(cloud_map, vec2(longitudinal * 0.95 - drift * 0.04, 0.75 + 0.05 * h)).r;
 float rays = mix(0.20, 1.0, smoothstep(0.33, 0.70, fine));
 float edge = exp(-48.0 * abs(h));
 float veil = smoothstep(-0.02, 0.028, h) * exp(-max(h, 0.0) * (8.5 - 4.0 * rays));
 float near_sheet = arc * mix(0.25, 1.0, smoothstep(0.28, 0.72, patch)) * (0.32 * edge + rays * veil);
 float h_far = y - (0.25 + 0.046 * sin(3.0 * az - 0.9 + drift * 0.3));
 float far_sheet = (1.0 - smoothstep(0.4, 1.45, abs(az - 0.65))) * smoothstep(-0.025, 0.025, h_far) * exp(-max(h_far, 0.0) * 13.0) * (0.40 + 0.60 * rays);
 return (near_sheet * mix(vec3(0.013, 0.219, 0.080), vec3(0.008, 0.109, 0.118), smoothstep(0.035, 0.24, h)) + far_sheet * vec3(0.005, 0.038, 0.042)) * smoothstep(0.065, 0.14, y) * (1.0 - smoothstep(0.70, 0.92, y));
}
void sky() {
 float y=EYEDIR.y;
 float t=pow(clamp(y,0.0,1.0),0.60);
 vec3 c=mix(horizon,zenith,t);
 if (y<0.0) { c=mix(horizon,earth,smoothstep(0.0,0.42,-y)); }
 // Aurora is above the cloud deck; clouds must attenuate its light.
 if (aurora_strength > 0.001 && y > 0.065 && y < 0.92) {
  float az = atan(EYEDIR.x, -EYEDIR.z);
  if (abs(az) < 2.15) { c += northern_curtains(az, y, cloud_offset.x * 4.0) * aurora_strength; }
 }
 if (y>0.015) {
  vec2 uv=EYEDIR.xz/(y+0.29)*cloud_scale*0.19+cloud_offset;
  float n=texture(cloud_map,uv).r;
  float mask=smoothstep(0.60-cloud_cover*0.25,0.81-cloud_cover*0.25,n)*smoothstep(0.015,0.16,y);
  vec3 shade=cloud_tint*mix(0.80,1.0,smoothstep(0.35,0.88,n));
  c=mix(c,shade,mask*0.82);
 }
 COLOR=c;
}
