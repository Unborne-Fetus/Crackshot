shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform float radius = 64.0;
uniform float height = 22.0;
uniform float base_y = 26.13;
uniform float thickness = 0.18;
uniform float trim_depth = 0.18;
uniform float outside_tint : hint_range(0.0,1.0) = 0.66;
uniform float inside_tint : hint_range(0.0,1.0) = 0.22;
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
	vec2 grid=UV*vec2(32.0,12.0);
	vec2 cell=fract(grid);
	float px=max(fwidth(grid.x),fwidth(grid.y));
	float distance_to_rib=min(min(cell.x,1.0-cell.x),min(cell.y,1.0-cell.y));
	float rib=1.0-smoothstep(0.018,0.040+min(.04,px*.30),distance_to_rib);
	// At subpixel scale converge to average rib coverage, not a flickering grid.
	float edge=mix(.11,rib,1.0-smoothstep(.09,.48,px));
	// Neutral black smoked glazing with continuous steel glazing ribs.
	vec3 steel=vec3(0.33,0.35,0.37);
	vec3 outer=mix(vec3(0.025,0.025,0.025),steel,edge);
	vec3 inner=mix(vec3(0.07,0.07,0.07),steel,edge);
	float external=step(0.5,COLOR.r);
	ALBEDO=mix(inner,outer,external);
	ALPHA=mix(mix(inside_tint,1.0,edge),mix(outside_tint,1.0,edge),external);
	// Exposed glass edges are visibly thick and framed around the portal.
	if (COLOR.g>0.5) {
		ALBEDO=vec3(0.33,0.35,0.37);
		ALPHA=1.0;
	}
}
