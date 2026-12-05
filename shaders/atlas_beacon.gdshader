shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	float height = 1.0-UV.y;
	float edge_distance = abs(UV.x-.5)*2.0;
	float halo = pow(max(0.0,1.0-edge_distance),2.6);
	float core = 1.0-smoothstep(.085,.31,edge_distance);
	float tip = 1.0-smoothstep(.60,1.0,height);
	float pulse = .90+.10*sin(height*39.0-TIME*3.7);
	float foot = (1.0-smoothstep(0.0,.055,height))*halo;
	ALBEDO = mix(vec3(.86,.16,.65),vec3(1.0,.83,.96),core*.80+foot*.16);
	ALPHA = clamp(((halo*.33+core*.61)*pulse+foot*.22)*tip,0.0,.95);
}
