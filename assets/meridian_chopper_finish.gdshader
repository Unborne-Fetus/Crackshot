shader_type spatial;
render_mode cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 paint : source_color = vec4(0.7, 0.75, 0.8, 1.0);
uniform float metal : hint_range(0.0,1.0) = 0.4;
uniform float rough : hint_range(0.0,1.0) = 0.32;
uniform float view_far = 0.0;
uniform vec3 anchor_world = vec3(0.0);
uniform float proxy_extent = 800.0;
varying float distant_finish;
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float anchor_depth = -(VIEW_MATRIX * vec4(anchor_world, 1.0)).z;
	float farthest = anchor_depth + proxy_extent;
	float anchor_range = length((VIEW_MATRIX * vec4(anchor_world,1.0)).xyz);
	distant_finish = smoothstep(1800.0,6500.0,anchor_range);
	if (view_far > 0.0 && anchor_depth > 0.0 && farthest > view_far * 0.96) {
		v.xyz *= view_far * 0.96 / farthest;
	}
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	// The compressed far proxy must not inherit the lighting at its
	// artificial depth. Blend toward a stable, shaded landmark finish.
	// Keep authored paint differences and surface orientation at distance.
	float relief = 0.62 + 0.53 * max(0.0,dot(normalize(NORMAL),normalize(vec3(-0.35,0.65,1.0))));
	ALBEDO = paint.rgb * (1.0-distant_finish);
	METALLIC = mix(metal,0.0,distant_finish);
	ROUGHNESS = mix(rough,0.85,distant_finish);
	SPECULAR = mix(0.5,0.0,distant_finish);
	EMISSION = paint.rgb * mix(0.30,relief,distant_finish);
}
