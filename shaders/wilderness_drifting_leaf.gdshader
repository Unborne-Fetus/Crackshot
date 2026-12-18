shader_type spatial;
render_mode cull_disabled, diffuse_burley;
global uniform float crackshot_basin_motion_seconds;
#include "res://shaders/wilderness_grass_regions.gdshaderinc"

varying vec3 pigment;
varying float display_phase;

vec3 roll_leaf(vec3 p,vec3 axis,float a) {
	float c=cos(a),s=sin(a);
	return p*c+cross(axis,p)*s+axis*dot(axis,p)*(1.0-c);
}

void vertex() {
	float seed=INSTANCE_CUSTOM.w;
	vec2 direction=normalize(INSTANCE_CUSTOM.xy);
	vec2 sideways=vec2(-direction.y,direction.x);
	float t=crackshot_basin_motion_seconds;
	float phase=fract(t/(4.9+seed*4.1)+seed);
	float fade=smoothstep(.0,.12,phase)*(1.0-smoothstep(.82,.98,phase));
	float flutter=phase*18.0+seed*7.0;
	float pitch=sin(flutter)*.99;
	VERTEX=roll_leaf(VERTEX,vec3(.218,.0,.976),pitch);
	VERTEX=roll_leaf(VERTEX,vec3(0.,1.,0.),phase*5.3+seed*6.28);
	NORMAL=roll_leaf(NORMAL,vec3(.218,.0,.976),pitch);
	NORMAL=roll_leaf(NORMAL,vec3(0.,1.,0.),phase*5.3+seed*6.28);
	VERTEX*=fade;
	VERTEX.xz+=direction*(phase*5.20)+sideways*(sin(phase*12.0+seed*4.19)*.67);
	VERTEX.y+=INSTANCE_CUSTOM.z*phase+sin(phase*3.14159)*(.89+1.12*seed)-phase*.40;
	display_phase=fade;
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	vec3 hue=wilderness_grass_pigment(p.xz);
	pigment=mix(hue,vec3(.39,.252,.091),.27+.36*seed);
}

void fragment() {
	ALBEDO=pigment*(.79+.31*COLOR.r);
	ROUGHNESS=.95;
	SPECULAR=.21;
	BACKLIGHT=ALBEDO*.28;
	EMISSION=ALBEDO*.025*display_phase;
}
