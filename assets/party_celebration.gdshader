shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
uniform float progress = 0.0;
uniform float gain = 0.0;
uniform vec4 tint : source_color = vec4(1.0,0.8,0.3,1.0);
void vertex(){
	// Decorative camera-facing starburst; no physical objects or explosions.
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}
void fragment(){
	vec2 p=UV*2.0-1.0;
	float radius=length(p);
	float angle=atan(p.y,p.x);
	float wave=smoothstep(0.0,0.40,progress);
	float ring=exp(-pow((radius-wave*.86)/.065,2.0));
	float rays=pow(0.5+0.5*cos(angle*19.0+progress*2.0),12.0);
	float smaller=exp(-pow((radius-wave*.57)/.047,2.0))*pow(0.5+0.5*cos(angle*13.0-0.6),10.0);
	float envelope=smoothstep(0.0,.15,progress)*(1.0-smoothstep(.48,.96,progress));
	ALBEDO=tint.rgb;
	ALPHA=clamp((ring*rays+smaller*.7)*envelope*gain*.70,0.0,1.0);
}
