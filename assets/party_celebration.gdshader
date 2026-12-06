shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
uniform float progress = 0.0;
uniform float gain = 0.0;
uniform vec4 tint : source_color = vec4(1.0,0.8,0.3,1.0);

void vertex(){
	// A cosmetic camera-facing billboard. Nothing collides or applies force.
	MODELVIEW_MATRIX=VIEW_MATRIX*mat4(INV_VIEW_MATRIX[0],INV_VIEW_MATRIX[1],INV_VIEW_MATRIX[2],MODEL_MATRIX[3]);
}

void fragment(){
	vec2 p=UV*2.0-1.0;
	float ink=0.0;
	if (progress<.23){
		float core=exp(-dot(p,p)*480.0);
		float trail=exp(-pow(p.x/.023,2.0))*smoothstep(0.0,.06,p.y)*(1.0-smoothstep(.12,.48,p.y));
		ink=(core+trail*.78)*smoothstep(0.0,.035,progress);
	} else {
		float burst=clamp((progress-.23)/.77,0.0,1.0);
		vec2 fall=p-vec2(0.0,burst*burst*.24);
		float radius=length(fall);
		float angle=atan(fall.y,fall.x);
		float wave=smoothstep(0.0,.56,sqrt(burst));
		float variation=1.0+.12*cos(angle*7.0)+.08*sin(angle*11.0);
		float ring=exp(-pow((radius-wave*.74*variation)/.073,2.0));
		float rays=pow(.5+.5*cos(angle*19.0+burst*1.2),7.0);
		float smaller=exp(-pow((radius-wave*.52)/.060,2.0))*pow(.5+.5*cos(angle*13.0-.6),7.0);
		float tail=exp(-pow((radius-wave*.64*variation)/.12,2.0))*rays*.32;
		float envelope=(1.0-smoothstep(.39,.97,burst));
		float flash=exp(-dot(fall,fall)*100.0)*(1.0-smoothstep(0.0,.18,burst));
		ink=(ring*rays+smaller*.77+tail+flash)*envelope;
	}
	ALBEDO=mix(tint.rgb,vec3(1.0),clamp(ink-.46,0.0,.44));
	ALPHA=clamp(ink*gain*.88,0.0,1.0);
}
