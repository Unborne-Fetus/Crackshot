shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform float radius = 64.0;
uniform float height = 22.0;
uniform float base_y = 26.13;
uniform float thickness = 0.18;
uniform float trim_depth = 0.18;
uniform float opening : hint_range(0.0,1.0) = 0.0;
void vertex() {
	float a=UV.x*6.28318530718;
	float latitude=UV.y*1.57079632679*(1.0-opening);
	float offset=thickness*COLOR.r;
	if (COLOR.b>0.5) { offset+=mix(-trim_depth,trim_depth,COLOR.r); }
	float ring=(radius+offset)*cos(latitude);
	VERTEX=vec3(cos(a)*ring,base_y+(height+offset)*sin(latitude),sin(a)*ring);
}
void fragment() {
	ALBEDO=vec3(0.33,0.35,0.37);
}
