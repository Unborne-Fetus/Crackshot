shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
varying float density;
varying float variation;
void vertex() {
	density = INSTANCE_CUSTOM.r;
	variation = INSTANCE_CUSTOM.g;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz),
		INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz),
		INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float cloud = exp(-dot(p,p) * 3.2) * (1.0 - smoothstep(0.7, 1.0, length(p)));
	float turbulence = 0.82 + 0.18 * sin(p.x*12.0+p.y*7.0+variation*12.0);
	ALBEDO = mix(vec3(0.34, 0.43, 0.52), vec3(0.76, 0.83, 0.90), density);
	ALPHA = cloud * turbulence * density * 0.48;
}
