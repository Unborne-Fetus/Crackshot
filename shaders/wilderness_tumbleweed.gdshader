shader_type spatial;
render_mode cull_disabled, diffuse_burley;

global uniform float crackshot_basin_motion_seconds;
global uniform float crackshot_wilderness_wetness;
varying float twigs;
const float TWOPI=6.28318530718;

vec3 tumble_rotate(vec3 v,vec3 axis,float a) {
	float c=cos(a),s=sin(a);
	return v*c+cross(axis,v)*s+axis*dot(axis,v)*(1.0-c);
}

void vertex() {
	vec2 direction=normalize(INSTANCE_CUSTOM.xy);
	float seed=INSTANCE_CUSTOM.w;
	float travel=14.0+seed*6.0;
	float t=crackshot_basin_motion_seconds;
	float cycle=fract(t/(10.6+seed*4.3)+seed);
	float step=cycle+.043*sin(cycle*TWOPI)-.028*sin(cycle*TWOPI*2.0);
	float fade=smoothstep(0.0,.088,cycle)*(1.0-smoothstep(.87,1.0,cycle));
	vec3 roll_axis=vec3(-direction.y,0.0,direction.x);
	float yaw=.14*sin(cycle*TWOPI*2.0+seed*5.0);
	VERTEX=tumble_rotate(VERTEX,roll_axis,-travel*step/.69+seed*TWOPI);
	VERTEX=tumble_rotate(VERTEX,vec3(0.,1.,0.),yaw);
	NORMAL=tumble_rotate(NORMAL,roll_axis,-travel*step/.69+seed*TWOPI);
	NORMAL=tumble_rotate(NORMAL,vec3(0.,1.,0.),yaw);
	VERTEX*=fade;
	VERTEX.xz+=direction*travel*step;
	VERTEX.y+=INSTANCE_CUSTOM.z*step+abs(sin(cycle*18.0+seed*5.0))*.088*fade*(1.0-crackshot_wilderness_wetness*.63);
	twigs=COLOR.a;
}

void fragment() {
	ALBEDO=mix(COLOR.rgb,vec3(.30,.20,.105),.51)*(.88+.26*twigs);
	ROUGHNESS=.98;
	SPECULAR=.21;
	AO=.66+.34*twigs;
	BACKLIGHT=ALBEDO*.24;
	ALBEDO*=1.0-crackshot_wilderness_wetness*.15;
	EMISSION=ALBEDO*.035;
}
