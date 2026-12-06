shader_type spatial;
render_mode cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 paint : source_color = vec4(0.7, 0.75, 0.8, 1.0);
uniform float metal : hint_range(0.0,1.0) = 0.4;
uniform float rough : hint_range(0.0,1.0) = 0.32;
uniform float view_far = 0.0;
uniform vec3 anchor_world = vec3(0.0);
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float anchor_depth = -(VIEW_MATRIX * vec4(anchor_world, 1.0)).z;
	float farthest = anchor_depth + 228.0;
	if (view_far > 0.0 && anchor_depth > 0.0 && farthest > view_far * 0.96) {
		v.xyz *= view_far * 0.96 / farthest;
	}
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	ALBEDO = paint.rgb;
	METALLIC = metal;
	ROUGHNESS = rough;
	EMISSION = paint.rgb * 0.30;
}
