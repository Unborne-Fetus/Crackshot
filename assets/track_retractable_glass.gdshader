shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform float radius = 64.0;
uniform float height = 22.0;
uniform float base_y = 26.13;
uniform float thickness = 0.18;
uniform float outside_tint : hint_range(0.0,1.0) = 0.38;
uniform float inside_tint : hint_range(0.0,1.0) = 0.16;
uniform float opening : hint_range(0.0,1.0) = 0.0;
void vertex() {
	float a=UV.x*6.28318530718;
	float latitude=UV.y*1.57079632679*(1.0-opening);
	float offset=thickness*COLOR.r;
	float ring=(radius+offset)*cos(latitude);
	VERTEX=vec3(cos(a)*ring,base_y+(height+offset)*sin(latitude),sin(a)*ring);
}
void fragment() {
	vec2 cell=fract(UV*vec2(32.0,12.0));
	float edge=1.0-smoothstep(0.008,0.026,min(min(cell.x,1.0-cell.x),min(cell.y,1.0-cell.y)));
	vec3 outer=mix(vec3(0.12,0.24,0.28),vec3(0.31,0.47,0.51),edge);
	vec3 inner=mix(vec3(0.28,0.51,0.58),vec3(0.42,0.55,0.58),edge);
	float external=step(0.5,COLOR.r);
	ALBEDO=mix(inner,outer,external);
	ALPHA=mix(mix(inside_tint,0.52,edge),mix(outside_tint,0.70,edge),external);
	// Exposed glass edges are visibly thick and framed around the portal.
	if (COLOR.g>0.5) {
		ALBEDO=vec3(0.27,0.38,0.42);
		ALPHA=1.0;
	}
}
