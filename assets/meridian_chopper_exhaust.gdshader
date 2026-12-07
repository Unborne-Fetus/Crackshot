shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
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
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float cloud = exp(-dot(p,p) * 3.2) * (1.0 - smoothstep(0.7, 1.0, length(p)));
	float turbulence = 0.82 + 0.18 * sin(p.x*12.0+p.y*7.0+variation*12.0);
	vec3 haze = mix(vec3(0.34, 0.43, 0.52), vec3(0.76, 0.83, 0.90), density);
	float core = exp(-dot(p,p)*8.5);
	float glow = flame * core;
	ALBEDO = mix(haze, mix(vec3(1.0,0.23,0.025),vec3(1.0,0.84,0.22),core),glow);
	EMISSION = vec3(1.0,0.20,0.025)*glow*1.8;
	ALPHA = max(cloud * turbulence * density * 0.48, glow * 0.85);
}
