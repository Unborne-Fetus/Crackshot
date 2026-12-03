shader_type spatial;
render_mode cull_disabled, specular_disabled;
varying vec3 ground_pos;
float hash21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract(p.x * p.y);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+1.0),u.x),u.y);
}
void vertex() {
	ground_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec2 p = ground_pos.xz;
	float large = noise2(p * 0.012 + vec2(34.0, 13.0));
	float shelves = noise2(p * vec2(0.025,0.068) + large * 2.8);
	float rock = smoothstep(0.46, 0.64, shelves + large * 0.14);
	float grain = noise2(p * 1.2);
	float seam = smoothstep(0.64, 0.74, noise2(p * vec2(0.058,0.133) + vec2(large*2.7,ground_pos.y*0.045)));
	float closeness = 1.0 - smoothstep(38.0,185.0,length(VERTEX));
	vec3 dark = COLOR.rgb * vec3(0.56,0.60,0.62);
	ALBEDO = mix(COLOR.rgb * (0.91 + large * 0.21),dark,rock*0.73);
	ALBEDO *= 1.0 - seam * (0.15 + 0.12 * closeness) + (grain - 0.5) * 0.12 * closeness;
	ROUGHNESS = 0.95;
}
