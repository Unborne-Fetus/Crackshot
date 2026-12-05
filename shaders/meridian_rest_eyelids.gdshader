shader_type canvas_item;
render_mode unshaded;

uniform float closure : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float curve = 4.0 * UV.x * (1.0 - UV.x);
	float top = closure * mix(0.65, 0.55, curve);
	float bottom = 1.0 - closure * mix(0.49, 0.45, curve);
	float upper = 1.0 - smoothstep(top - 0.020, top, UV.y);
	float lower = smoothstep(bottom, bottom + 0.016, UV.y);
	float shut = smoothstep(0.90, 0.995, closure);
	COLOR = vec4(vec3(0.007, 0.009, 0.014), max(shut, max(upper, lower)));
}
