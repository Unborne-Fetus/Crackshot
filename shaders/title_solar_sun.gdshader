shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;

uniform bool nebula = false;

float cell(vec2 p) {
	return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}
float grain(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(cell(i),cell(i+vec2(1,0)),f.x),
		mix(cell(i+vec2(0,1)),cell(i+vec2(1)),f.x),f.y);
}
void fragment() {
	vec2 p=(UV-.5)*2.0;
	float r=length(p);
	float disc=1.0-smoothstep(.60,.62,r);
	float mottling=.63*grain(p*23.0)+.37*grain(p*67.0+7.0);
	vec3 edge=vec3(1.0,.23,.065);
	vec3 core=vec3(1.0,.80,.36);
	vec3 surface=mix(edge,core,smoothstep(.12,.9,mottling)*(.7+.3*(1.0-r)));
	float corona=exp(-10.0*max(0.0,r-.61))*(1.0-smoothstep(.72,.99,r));
	ALBEDO=mix(edge,surface,disc);
	ALPHA=max(disc,corona*.28);
	if (nebula) {
		vec2 q=vec2(p.x+p.y*.60,p.y-p.x*.32);
		float fog=grain(p*10.0+1.4)*.57+grain(p*24.0+7.4)*.29+grain(p*51.0)*.14;
		float ribbon=exp(-12.0*pow(q.y+.13*sin(q.x*5.4),2.0));
		float band=ribbon*smoothstep(.18,.77,fog)*exp(-1.5*abs(q.x));
		ALBEDO=mix(vec3(.17,.20,.44),vec3(.37,.18,.37),smoothstep(-.35,.4,q.x));
		ALPHA=band*.40;
	}
}
