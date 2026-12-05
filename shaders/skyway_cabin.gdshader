shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec4 steel_tint : source_color = vec4(.33,.37,.39,1.);
uniform float powered_strip = 0.0;
varying vec3 panel_normal;

void vertex() {
	// Keep baked illumination attached to the car, never to the level's sky.
	panel_normal = NORMAL;
}

void fragment() {
	vec3 normal = normalize(panel_normal);
	float light = 0.77 + 0.23 * max(0.,dot(normal,normalize(vec3(0.34,0.78,0.52))));
	float brushing = 0.98 + 0.02 * sin(UV.y * 385.0);
	ALBEDO = steel_tint.rgb * mix(light * brushing,1.,powered_strip);
}
