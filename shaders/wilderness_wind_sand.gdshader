shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, unshaded, shadows_disabled;

global uniform float crackshot_basin_motion_seconds;
global uniform float crackshot_wilderness_wetness;
varying float gust;
varying float plume_seed;
varying flat float airborne_layer;

float grain(vec2 p) {
	vec3 n=fract(vec3(p.xyx)*.1031);
	n+=dot(n,n.yzx+31.73);
	return fract((n.x+n.y)*n.z);
}

float streak(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(grain(i),grain(i+vec2(1.,0.)),f.x),
		mix(grain(i+vec2(0.,1.)),grain(i+1.0),f.x),f.y);
}

void vertex() {
	float t=crackshot_basin_motion_seconds;
	float seed=INSTANCE_CUSTOM.w;
	vec2 wind=normalize(INSTANCE_CUSTOM.xy);
	vec2 across=vec2(-wind.y,wind.x);
	float cycle=fract(t/(3.3+seed*2.6)+seed);
	float drift=cycle*cycle*(3.0-2.0*cycle);
	airborne_layer=UV2.x;
	float carry=7.8+3.7*seed;
	gust=smoothstep(.055,.19,cycle)*(1.0-smoothstep(.59,.96,cycle));
	gust*=.48+.52*pow(.5+.5*sin(t*1.14+seed*9.94),1.28);
	gust*=1.0-smoothstep(.29,.86,crackshot_wilderness_wetness);
	vec2 point=wind*VERTEX.x+across*VERTEX.z;
	VERTEX.xz=point*(.79+.36*drift)+wind*drift*carry+across*airborne_layer*sin(cycle*5.5+seed*6.2)*.73;
	VERTEX.y+=INSTANCE_CUSTOM.z*drift+
		sin(UV.x*3.14159265)*(.40+.51*drift)+sin(UV.y*6.2831853+cycle*7.1)*.12
		+airborne_layer*sin(cycle*3.14159265)*(.39+.36*seed);
	plume_seed=seed;
}

void fragment() {
	vec2 uv=UV;
	float length_mask=smoothstep(.02,.18,uv.x)*(1.0-smoothstep(.67,.98,uv.x));
	float edge=abs(uv.y-.5);
	float cross_mask=(1.0-smoothstep(.07,.46,edge));
	float fri=streak(vec2(uv.x*5.6,uv.y*30.0)+vec2(-crackshot_basin_motion_seconds*1.6,plume_seed*31.0));
	float grain_roll=streak(uv*vec2(38.,106.)+vec2(-crackshot_basin_motion_seconds*8.1,plume_seed*11.6));
	float motes=smoothstep(.70,.91,grain_roll)*smoothstep(.07,.24,gust);
	float distributed=smoothstep(.31,.78,fri)*.68+.24*streak(uv*vec2(13.,55.)+plume_seed*14.0)+.18*motes;
	float depth=length(VERTEX);
	float view_fade=smoothstep(.5,3.2,depth)*(1.0-smoothstep(63.0,125.0,depth));
	ALBEDO=mix(vec3(.54,.39,.22),vec3(.71,.56,.34),distributed);
	ALPHA=gust*length_mask*cross_mask*distributed*view_fade*mix(.49,.24,airborne_layer);
}
