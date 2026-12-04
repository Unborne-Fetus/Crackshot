shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D rear_view : filter_linear, repeat_disable;
uniform bool feed_enabled = false;
uniform float side_offset = 0.0;

void fragment() {
	vec2 from_center = UV - 0.5;
	// The camera is turned around; horizontally flip each physical-side
	// crop like a looking glass rather than flipping which side it sees.
	vec2 sample_at=vec2(0.5+side_offset-from_center.x*.47,0.50-from_center.y*.92);
	vec3 view=feed_enabled ? texture(rear_view,sample_at).rgb : mix(vec3(.095,.14,.165),vec3(.24,.30,.33),UV.y);
	float edge=smoothstep(.74,1.0,length(from_center*vec2(1.83,1.90)));
	ALBEDO=mix(view*vec3(.96,.98,.985),vec3(.065,.08,.085),edge*.22);
}
