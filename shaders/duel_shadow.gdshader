shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
void fragment(){
	vec2 p = (UV-.5)*2.;
	float shadow = 1.-smoothstep(.03,1.,dot(p,p));
	ALBEDO = vec3(.043,.017,.028);
	ALPHA = shadow*.48;
}
