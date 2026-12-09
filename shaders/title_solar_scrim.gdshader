shader_type canvas_item;

uniform bool vertical_menu = false;
uniform float art_edge = 0.44;

void fragment() {
	float shade;
	if (vertical_menu) {
		float poles = smoothstep(0.34, 0.77, abs(UV.y * 2.0 - 1.0));
		shade = mix(0.04, 0.57, poles);
	} else {
		shade = mix(0.03, 0.79, 1.0 - smoothstep(art_edge * 0.34, art_edge + 0.14, UV.x));
	}
	float foot = smoothstep(0.76, 1.0, UV.y) * 0.28;
	COLOR = vec4(vec3(0.038, 0.020, 0.028), max(shade, foot));
}
