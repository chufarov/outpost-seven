shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Only the few square metres of open water run this opaque material.
uniform vec2 impact_origin = vec2(0.);
uniform float impact_age = 4.;
uniform vec2 swimmer_origin = vec2(0.);
uniform float swimmer_strength = 0.;
varying vec2 coord;

void vertex() { coord=VERTEX.xz; }
void fragment() {
	vec2 p=coord; float t=TIME;
	float far_detail=1.0-smoothstep(.02,.11,max(fwidth(p.x),fwidth(p.y)));
	float a=dot(p,vec2(4.4,8.2))+t*1.35+.75*sin(p.x*3.2-.34*t);
	float b=dot(p,vec2(-11.,3.8))-t*1.72+.42*sin(p.y*6.+.51*t);
	vec2 slope=.061*cos(a)*vec2(.47,.88)+.036*cos(b)*vec2(-.95,.32);
	slope+=far_detail*.021*cos(dot(p,vec2(17.2,12.7))+2.2*t)*vec2(.8,.59);
	vec2 d=p-impact_origin;float r=length(d);float front=r-1.42*impact_age;
	float pack=exp(-24.*front*front)*(1.-smoothstep(.35,1.8,impact_age));
	slope+=.24*d/max(r,.012)*cos(24.*r-32.*impact_age)*pack;
	d=p-swimmer_origin;r=length(d);
	slope+=swimmer_strength*.064*d/max(r,.045)*cos(15.*r-3.1*t)*exp(-r*1.35);
	NORMAL=normalize((VIEW_MATRIX*vec4(normalize(vec3(-slope.x,1.,-slope.y)),0.)).xyz);
	float grazing=pow(1.-max(0.,dot(NORMAL,VIEW)),2.7);
	float band=smoothstep(.11,.82,grazing);
	float rim=smoothstep(.70,1.0,COLOR.r);
	ALBEDO=mix(mix(vec3(.019,.043,.049),vec3(.048,.107,.116),rim),vec3(.105,.168,.193),band);
	ROUGHNESS=mix(.285,.205,band)+.025*rim;METALLIC=0.;SPECULAR=.46;
}
