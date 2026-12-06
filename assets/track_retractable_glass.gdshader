shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha, shadows_disabled;
uniform float radius = 64.0;
uniform float height = 22.0;
uniform float base_y = 26.13;
uniform float opening : hint_range(0.0,1.0) = 0.0;
void vertex() {
	float a=UV.x*6.28318530718;
	float latitude=UV.y*1.57079632679*(1.0-opening);
	float ring=radius*cos(latitude);
	VERTEX=vec3(cos(a)*ring,base_y+height*sin(latitude),sin(a)*ring);
}
void fragment() {
	vec2 cell=fract(UV*vec2(32.0,12.0));
	float edge=1.0-smoothstep(0.008,0.026,min(min(cell.x,1.0-cell.x),min(cell.y,1.0-cell.y)));
	vec3 outer=mix(vec3(0.07,0.14,0.18),vec3(0.25,0.39,0.43),edge);
	vec3 inner=mix(vec3(0.30,0.59,0.67),vec3(0.42,0.55,0.58),edge);
	ALBEDO=FRONT_FACING?outer:inner;
	ALPHA=FRONT_FACING?1.0:mix(0.13,0.65,edge);
}
