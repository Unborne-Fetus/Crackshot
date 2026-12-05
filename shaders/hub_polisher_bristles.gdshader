shader_type spatial;
render_mode cull_disabled;

uniform float polish_seconds = 0.0;
uniform float contact = 0.0;
uniform vec2 contact_shear = vec2(0.0);

void vertex() {
	// The roots stay seated in the carrier. Three shell rings flex progressively
	// as each filament rotates through the contact patch.
	float t = UV.y;
	float sweep = 0.5 + 0.5 * cos(UV2.x - polish_seconds * 16.0 - 1.57);
	float bite = contact * smoothstep(0.45, 0.91, sweep);
	float flutter = sin(polish_seconds * 37.0 + UV2.y * 24.0);
	vec2 side = vec2(cos(UV2.x), sin(UV2.x));
	VERTEX.xz += (side * (bite * 0.006 + contact * flutter * 0.0014) - contact_shear * contact) * t * t;
	VERTEX.y += bite * 0.009 * t * t;
}

void fragment() {
	ALBEDO = COLOR.rgb * mix(0.65, 1.0, smoothstep(0.0, 0.73, UV.y));
	ROUGHNESS = 0.78;
}
