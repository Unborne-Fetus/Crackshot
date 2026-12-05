shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform bool free_surface = false;
uniform bool vertical_vessel = false;
uniform vec2 tilt = vec2(0.);
uniform float traveling_wave = 0.0;
uniform float wave_phase = 0.0;
uniform float level = .004;
uniform float fill_visibility = 1.0;
varying vec3 q;

float waterline(vec2 pos) {
	return level+dot(tilt,pos)
		+sin(pos.y*31.0-wave_phase)*traveling_wave*(1.0-smoothstep(.077,.108,abs(pos.y)));
}

void vertex() {
	if (free_surface) {
		VERTEX.y=waterline(VERTEX.xz);
		float sx=(waterline(VERTEX.xz+vec2(.001,0.))-VERTEX.y)*1000.0;
		float sz=(waterline(VERTEX.xz+vec2(0.,.001))-VERTEX.y)*1000.0;
		NORMAL=normalize(vec3(-sx,1.,-sz));
		q=VERTEX;
	} else {
		q=vertical_vessel ? VERTEX : vec3(VERTEX.x,-VERTEX.z,VERTEX.y);
	}
}

void fragment() {
	float y=waterline(q.xz);
	if (free_surface) {
		if (vertical_vessel ? dot(q.xz,q.xz)>.034*.034 : (dot(q.xy,q.xy)>.032*.032 || abs(q.z)>.103)) {
			discard;
		}
	} else if (q.y>y) {
		discard;
	}
	float glint=pow(1.0-clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.,1.),2.35);
	float meniscus=1.0-smoothstep(.0008,.0028,abs(q.y-y));
	ALBEDO=mix(vec3(.20,.49,.64),vec3(.60,.90,.97),glint*.59+meniscus*.31);
	ROUGHNESS=.13;
	METALLIC=0.0;
	SPECULAR=.76;
	ALPHA=(free_surface ? .56+glint*.23 : .16+glint*.28+meniscus*.26)*fill_visibility;
}
