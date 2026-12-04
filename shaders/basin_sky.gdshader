shader_type sky;

float sky_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract(p.x * p.y);
}

float sky_noise(vec2 p) {
	vec2 f = fract(p);
	vec2 i = floor(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sky_hash(i), sky_hash(i + vec2(1, 0)), f.x),
		mix(sky_hash(i + vec2(0, 1)), sky_hash(i + vec2(1, 1)), f.x), f.y);
}

float disc(float d, float r) {
	return 1.0 - smoothstep(r - 0.0015, r + 0.0015, d);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float upper = smoothstep(-0.02, 0.89, d.y);
	vec3 sun_vector = normalize(vec3(-0.30, 0.64, -0.73));
	float sunward = max(0.0, dot(d, sun_vector));
	vec3 rim = mix(vec3(0.39, 0.60, 0.65), vec3(0.91, 0.63, 0.39), pow(sunward, 4.0));
	vec3 sky = mix(rim, vec3(0.065, 0.20, 0.36), upper);
	sky += pow(sunward, 14.0) * vec3(0.19, 0.102, 0.046);
	sky += pow(sunward, 96.0) * vec3(0.31, 0.22, 0.13);
	sky += disc(length(d-sun_vector), 0.0105) * vec3(0.95, 0.71, 0.43);

	vec3 primary = normalize(vec3(0.40, 0.37, -0.82));
	vec3 axis = normalize(vec3(0.33, 0.92, 0.18));
	vec3 east = normalize(cross(axis, primary));
	vec3 up = normalize(cross(primary, east));
	vec2 p = vec2(dot(d, east), dot(d, up));
	float front = step(0.7, dot(d, primary));
	float moon = disc(length(p), 0.142) * front;
	float ring_distance = length(vec2(p.x * 0.64 + p.y * 0.65, (p.y * 0.64 - p.x * 0.65) * 2.95));
	float annulus = smoothstep(0.112, 0.128, ring_distance) * (1.0 - smoothstep(0.226, 0.239, ring_distance)) * front;
	float bands = 0.53 + 0.16 * sin(ring_distance * 412.0) + 0.17 * sin(ring_distance * 179.0);
	float forward = smoothstep(-0.009, 0.009, p.x * 0.65 - p.y * 0.64);
	float rings = annulus * (1.0 - moon + moon * forward) * bands;
	float globe = sqrt(max(0.0, 1.0 - dot(p, p) / (0.143 * 0.143)));
	float phase = smoothstep(-0.85, 0.55, -p.x * 6.0 + globe * 0.50);
	vec3 outer = mix(vec3(0.12, 0.14, 0.22), vec3(0.64, 0.70, 0.92), phase);
	outer *= 0.82 + 0.12 * sin((p.y + p.x * 0.26) * 113.0 + 0.9 * sin(p.x * 52.0));
	sky = mix(sky, outer, moon * 0.73);
	sky = mix(sky, vec3(0.73, 0.59, 0.75), rings * 0.48);

	vec3 satellite = normalize(vec3(-0.63, 0.41, -0.70));
	float small_d = length(d - satellite);
	float smaller = disc(small_d, 0.037);
	sky += exp(-small_d * 47.0) * vec3(0.25, 0.10, 0.04);
	sky = mix(sky, vec3(0.91, 0.56, 0.43) * (0.68 + clamp((d.x - satellite.x) * 10.0, -0.30, 0.30)), smaller);

	// Layered cloud forms occlude the planet and carry the warm key light.
	vec2 cloud_at = d.xz / max(0.085, d.y + 0.11);
	vec2 cloud_uv = cloud_at * vec2(1.31, 1.02) + vec2(5.8, 1.2);
	float bank = sky_noise(cloud_uv);
	float billow = sky_noise(cloud_uv * 2.42 + 3.1);
	float wisps = sky_noise(cloud_uv * 5.25 - 6.0);
	float cloud = bank * 0.60 + billow * 0.30 + wisps * 0.10;
	float opacity = smoothstep(0.48, 0.69, cloud) * smoothstep(0.015, 0.22, d.y);
	float edge = smoothstep(0.50, 0.77, cloud + (0.5-billow)*0.19);
	vec3 shadow = mix(vec3(0.28, 0.40, 0.54), vec3(0.61, 0.47, 0.44), sunward);
	vec3 lit = mix(vec3(0.77, 0.84, 0.86), vec3(0.97, 0.82, 0.65), sunward);
	sky = mix(sky, mix(shadow, lit, edge), opacity * 0.94);
	COLOR = sky;
}
