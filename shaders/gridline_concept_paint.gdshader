shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D concept_paint : source_color, filter_linear_mipmap, repeat_disable;
uniform bool super_shell = false;
uniform float reservoir = 1.0;
uniform vec2 fluid_tilt = vec2(0.0);
void fragment() {
	vec3 paint=texture(concept_paint,UV).rgb;
	vec2 small=(UV-vec2(.672,.117))/vec2(.027,.033);
	vec2 large=(UV-vec2(.709,.555))/vec2(.075,.133);
	float pocket=1.0-smoothstep(.72,1.0,length(small));
	float tank=(1.0-smoothstep(.73,1.0,length(large)))*float(super_shell);
	float surface=mix(.664,.472,reservoir)+fluid_tilt.y*large.x*.033;
	float wet=smoothstep(surface-.013,surface+.013,UV.y);
	float line=1.0-smoothstep(.0007,.005,abs(UV.y-surface));
	float drained=(1.0-wet)*(1.0-reservoir);
	paint=mix(paint,paint*vec3(.63,.70,.74),tank*drained*.62);
	paint+=vec3(.11,.20,.19)*(tank*line*.32+pocket*(1.0-smoothstep(.001,.011,abs(small.y*.03+fluid_tilt.x*small.x*.011)))*.08);
	ALBEDO=paint;
}
