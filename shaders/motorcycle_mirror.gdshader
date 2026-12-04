shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D rear_view : filter_linear, repeat_disable;
uniform bool feed_enabled = false;
uniform float side_offset = 0.0;

void fragment() {
	vec2 from_center = UV - 0.5;
	vec2 sample_at = vec2(0.5 + side_offset - from_center.x * 0.49, 0.50 - from_center.y * 0.90);
	vec3 view = feed_enabled ? texture(rear_view,sample_at).rgb : mix(vec3(.10,.20,.24),vec3(.34,.46,.50),UV.y);
	float edge = smoothstep(0.74,1.0,length(from_center*vec2(1.83,1.90)));
	ALBEDO = mix(view*vec3(0.84,0.93,0.99),vec3(0.07,0.10,0.12),edge*0.34);
}
