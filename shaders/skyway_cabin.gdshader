shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec4 steel_tint : source_color = vec4(.33,.37,.39,1.);
uniform float powered_strip = 0.0;
uniform float strip_gain : hint_range(0.0,1.0) = 1.0;
varying vec3 panel_normal;

void vertex() {
	// Keep baked illumination attached to the car, never to the level's sky.
	panel_normal = NORMAL;
}

void fragment() {
	vec3 normal = normalize(panel_normal);
	float light = 0.77 + 0.23 * max(0.,dot(normal,normalize(vec3(0.34,0.78,0.52))));
	float brush_phase = UV.y * 385.0;
	float brush_read = 1.0 - smoothstep(0.60,2.65,fwidth(brush_phase));
	float brushing = 0.99 + 0.012 * sin(brush_phase) * brush_read;
	ALBEDO = steel_tint.rgb * mix(light * brushing,strip_gain,powered_strip);
}
