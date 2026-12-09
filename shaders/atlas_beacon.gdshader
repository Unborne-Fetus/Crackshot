shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Use the same pause-aware clock as the Basin canopy; shader TIME would
// keep the distant pin pulsing even while the actual world is frozen.
global uniform float crackshot_basin_motion_seconds;

// Average a sine over the pixel footprint rather than sampling its center.
// A distant, tilted beacon retains its mean brightness without temporal aliasing.
float box_wave_weight(float half_span) {
	return abs(half_span)<0.001 ? 1.0 : sin(half_span)/half_span;
}

void fragment() {
	float height = 1.0-UV.y;
	float edge_distance = abs(UV.x-.5)*2.0;
	float halo = pow(max(0.0,1.0-edge_distance),2.6);
	float core = 1.0-smoothstep(.085,.31,edge_distance);
	float tip = 1.0-smoothstep(.60,1.0,height);
	float phase = height*39.0-crackshot_basin_motion_seconds*3.7;
	float pulse_weight = box_wave_weight(dFdx(phase)*.5)*box_wave_weight(dFdy(phase)*.5);
	float pulse = .90+.10*sin(phase)*pulse_weight;
	float foot = (1.0-smoothstep(0.0,.055,height))*halo;
	ALBEDO = mix(vec3(.86,.16,.65),vec3(1.0,.83,.96),core*.80+foot*.16);
	ALPHA = clamp(((halo*.33+core*.61)*pulse+foot*.22)*tip,0.0,.95);
}
