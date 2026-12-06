shader_type spatial;
render_mode shadows_disabled;
uniform float palette_phase = 0.0;
uniform float ball_view_far = 0.0;
void vertex() {
	vec3 world_vertex=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	float distance_to_center=length(MODEL_MATRIX[3].xyz-CAMERA_POSITION_WORLD);
	float proxy=1.0;
	if (ball_view_far>0.0) {
		proxy=min(1.0,ball_view_far*0.88/(distance_to_center+8.0));
	}
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(CAMERA_POSITION_WORLD+(world_vertex-CAMERA_POSITION_WORLD)*proxy,1.0);
}
// Stylized geographic silhouettes in equirectangular UV coordinates.
float continent(vec2 p,vec2 center,vec2 radii,float tilt) {
	vec2 q=p-center;
	q.x=fract(q.x+0.5)-0.5;
	q=mat2(vec2(cos(tilt),sin(tilt)),vec2(-sin(tilt),cos(tilt)))*q;
	float coast=0.10*sin(p.x*127.0+p.y*43.0)+0.08*sin(p.y*89.0-p.x*59.0);
	return 1.0-smoothstep(0.90,1.08,length(q/radii)+coast);
}
void fragment() {
	vec2 tiles=UV*vec2(48.0,24.0);
	vec2 edge=abs(fract(tiles)-0.5);
	float tile=1.0-smoothstep(0.455,0.49,max(edge.x,edge.y));
	float shade=fract(sin(dot(floor(tiles),vec2(12.9898,78.233)))*43758.5453);
	float hue=palette_phase+floor(tiles.x)/48.0+floor(tiles.y)/72.0;
	vec3 rainbow=0.55+0.45*cos(6.2831853*(hue+vec3(0.0,0.6666667,0.3333333)));
	vec2 p=(floor(tiles)+0.5)/vec2(48.0,24.0);
	float land=continent(p,vec2(.21,.31),vec2(.11,.16),-.48);
	land=max(land,continent(p,vec2(.30,.64),vec2(.067,.19),.30));
	land=max(land,continent(p,vec2(.51,.33),vec2(.07,.09),-.2));
	land=max(land,continent(p,vec2(.54,.52),vec2(.08,.17),-.12));
	land=max(land,continent(p,vec2(.69,.32),vec2(.19,.14),.12));
	land=max(land,continent(p,vec2(.82,.71),vec2(.075,.075),-.24));
	land=max(land,continent(p,vec2(.34,.16),vec2(.045,.07),.15));
	float ice=max(1.0-smoothstep(.06,.13,p.y),smoothstep(.89,.96,p.y));
	vec3 earth=mix(vec3(.035,.19,.52),vec3(.15,.48,.16),land);
	earth=mix(earth,vec3(.73,.85,.92),ice);
	vec3 silver=earth*mix(.70,1.30,shade);
	ALBEDO=mix(vec3(0.035),mix(silver,rainbow,0.22),tile);
	METALLIC=0.85;
	ROUGHNESS=mix(0.68,0.17,tile);
	EMISSION=mix(earth,rainbow,.24)*tile*1.10;
}
