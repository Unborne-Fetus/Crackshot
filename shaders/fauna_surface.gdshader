shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

varying vec3 local_at;

float speckle(vec3 p) {
	p = fract(p * vec3(0.1031,0.11369,0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float weather(vec3 p) {
	vec3 v = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 low = vec4(speckle(v), speckle(v+vec3(1,0,0)), speckle(v+vec3(0,1,0)), speckle(v+vec3(1,1,0)));
	vec4 high = vec4(speckle(v+vec3(0,0,1)), speckle(v+vec3(1,0,1)), speckle(v+vec3(0,1,1)), speckle(v+vec3(1,1,1)));
	return mix(mix(mix(low.x,low.y,f.x),mix(low.z,low.w,f.x),f.y), mix(mix(high.x,high.y,f.x),mix(high.z,high.w,f.x),f.y),f.z);
}

void vertex() {
	local_at = VERTEX;
}

void fragment() {
	// Subtle, object-space pores and uneven patches, not contour stripes.
	vec3 fine_at = local_at * 52.0;
	float fine_weight = 1.0 - smoothstep(0.20, 0.86, length(fwidth(fine_at)));
	float pore = smoothstep(0.62, 0.88, speckle(floor(fine_at))) * fine_weight;
	float patina = weather(local_at * 7.2 + vec3(3.2,12.9,-4.1));
	ALBEDO = COLOR.rgb * (0.91 + patina * 0.17 - pore * 0.095);
	ROUGHNESS = 0.64 + patina * 0.16 + pore * 0.06;
	SPECULAR = 0.32;
}
