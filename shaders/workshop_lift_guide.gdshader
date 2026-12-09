shader_type spatial;
// A low-contrast animated status inlay, not a world light.
render_mode unshaded, cull_back, shadows_disabled;

uniform float guide_head : hint_range(0.0, 1.0) = 0.18;

void fragment() {
	float loop_distance = abs(fract(UV.y - guide_head + 0.5) - 0.5);
	float head = 1.0 - smoothstep(0.020, 0.122, loop_distance);
	float trim = smoothstep(0.18, 0.30, UV.x) * (1.0 - smoothstep(0.70, 0.82, UV.x));
	float end_mask = smoothstep(0.005, 0.095, UV.y) * (1.0 - smoothstep(0.905, 0.995, UV.y));
	vec3 seat = vec3(0.052, 0.041, 0.033);
	vec3 track = vec3(0.115, 0.076, 0.042);
	vec3 warm = vec3(0.66, 0.37, 0.15);
	ALBEDO = mix(seat, mix(track, warm, head * end_mask), trim);
}
