shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform float view_far = 0.0;
uniform vec3 anchor_world = vec3(0.0);
uniform float proxy_extent = 800.0;
varying float density;
varying float variation;
varying float flame;
void vertex() {
	density = INSTANCE_CUSTOM.r;
	variation = INSTANCE_CUSTOM.g;
	flame = INSTANCE_CUSTOM.b;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
		INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz),
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	// Share the exact depth remapping used by the body and cradle.
	// Scaling the complete view-space vector preserves angular alignment.
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX,1.0);
	float anchor_depth = -(VIEW_MATRIX * vec4(anchor_world,1.0)).z;
	float farthest = anchor_depth + proxy_extent;
	if (view_far > 0.0 && anchor_depth > 0.0 && farthest > view_far * 0.96) {
		v.xyz *= view_far * 0.96 / farthest;
	}
	POSITION = PROJECTION_MATRIX * v;
}
float wave_box_weight(float half_span) {
	return abs(half_span)<.001 ? 1.0 : sin(half_span)/half_span;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius_squared = dot(p,p);
	float cloud = exp(-radius_squared * 3.2) * (1.0 - smoothstep(0.7, 1.0, sqrt(radius_squared)));
	// Average only the fine decorative turbulence, preserving its mean.
	float phase = p.x*12.0+p.y*7.0+variation*12.0;
	float wave_weight = wave_box_weight(dFdx(phase)*.5)*wave_box_weight(dFdy(phase)*.5);
	float turbulence = 0.82 + 0.18 * sin(phase)*wave_weight;
	vec3 haze = mix(vec3(0.34, 0.43, 0.52), vec3(0.76, 0.83, 0.90), density);
	float core = exp(-radius_squared*8.5);
	float glow = flame * core;
	ALBEDO = mix(haze, mix(vec3(1.0,0.23,0.025),vec3(1.0,0.84,0.22),core),glow);
	EMISSION = vec3(1.0,0.20,0.025)*glow*1.8;
	ALPHA = max(cloud * turbulence * density * 0.48, glow * 0.85);
}
