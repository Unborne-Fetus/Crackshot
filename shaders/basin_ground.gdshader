shader_type spatial;
render_mode cull_disabled, diffuse_burley;
varying vec3 ground_pos;
varying vec3 ground_normal;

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
	ground_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(ground_normal);
	vec2 p = ground_pos.xz;
	float slope = 1.0 - abs(n.y);
	float broad = noise2(p * 0.008 + 5.0);
	float clusters = noise2(p * 0.061 + broad * 3.6);
	float mantle = smoothstep(0.36, 0.66, broad * 0.58 + clusters * 0.42 - slope * 0.26);
	float band_y = ground_pos.y + p.x * 0.14 - p.y * 0.095;
	float stratum = noise2(vec2(p.x + p.y * 0.22, band_y * 2.1) * vec2(0.095, 0.31) + clusters * 1.72);
	float grain = noise2(p * 0.77 + n.xz + ground_pos.y * 0.26);
	float distance_to_eye = length(VERTEX);
	float fine = 1.0 - smoothstep(18.0, 140.0, distance_to_eye);
	float stone = smoothstep(0.29, 0.73, stratum + slope * 0.20);
	vec3 sediment = COLOR.rgb * (0.84 + stratum * mix(0.27, 0.54, slope));
	vec3 mineral = mix(sediment * vec3(0.56, 0.53, 0.51), sediment * vec3(1.30, 1.07, 0.79), stone);
	vec3 carpet = COLOR.rgb * mix(vec3(0.36, 0.52, 0.51), vec3(0.86, 1.12, 0.79), clusters);
	float lowland = (1.0 - smoothstep(0.15, 0.64, slope)) * smoothstep(-1.0, 6.0, ground_pos.y);
	vec3 tint = mix(mineral, carpet, mantle * lowland * 0.84);
	ALBEDO = tint * (0.87 + broad * 0.24 + (grain - 0.5) * 0.35 * fine);
	// Screen gradients of the fine relief only, without perturbing collision.
	vec2 relief = clamp(vec2(dFdx(grain), dFdy(grain)) * 0.10, vec2(-0.028), vec2(0.028));
	NORMAL = normalize(NORMAL - vec3(relief * fine, 0.0));
	ROUGHNESS = mix(0.77, 0.98, mantle);
	SPECULAR = 0.24;
}
