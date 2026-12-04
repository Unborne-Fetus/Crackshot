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
	// Distinct broad ice lanes and a dark division, rather than razor-thin
	// lines that flicker at low render scales.
	float inner_belt = smoothstep(0.125, 0.140, ring_distance) * (1.0 - smoothstep(0.170, 0.183, ring_distance));
	float outer_belt = smoothstep(0.179, 0.189, ring_distance) * (1.0 - smoothstep(0.214, 0.225, ring_distance));
	float division = smoothstep(0.177, 0.181, ring_distance) * (1.0 - smoothstep(0.184, 0.190, ring_distance));
	float bands = 0.25 + 0.35 * inner_belt + 0.43 * outer_belt - 0.16 * division;
	bands += sin(ring_distance * 332.0) * 0.045 + sin(ring_distance * 173.0) * 0.08;
	float forward = smoothstep(-0.009, 0.009, p.x * 0.65 - p.y * 0.64);
	float rings = annulus * (1.0 - moon + moon * forward) * bands;
	float globe = sqrt(max(0.0, 1.0 - dot(p, p) / (0.143 * 0.143)));
	float phase = smoothstep(-0.85, 0.55, -p.x * 6.0 + globe * 0.50);
	vec3 outer = mix(vec3(0.12, 0.14, 0.22), vec3(0.64, 0.70, 0.92), phase);
	if (moon > 0.0) {
		// Wind-sheared atmospheric ribbons follow the sphere toward its limb.
		vec2 sphere_uv = vec2(p.x + 0.038 * globe, p.y + p.x * 0.26);
		float storms = sky_noise(sphere_uv * vec2(24.0, 66.0) + vec2(8.3, 7.7));
		float turbulence = sin(sphere_uv.x * 52.0 + globe * 2.2);
		float belts = sin(sphere_uv.y * 113.0 + 0.68 * turbulence + storms * 1.35);
		outer *= 0.83 + 0.10 * belts + (storms - 0.5) * 0.085;
		float limb = pow(1.0 - globe, 1.85) * phase;
		outer += vec3(0.10, 0.17, 0.28) * limb * 0.62;
	}
	sky = mix(sky, outer, moon * 0.78);
	vec3 ice = mix(vec3(0.48, 0.61, 0.73), vec3(0.85, 0.63, 0.71), smoothstep(0.162, 0.216, ring_distance));
	sky = mix(sky, ice, rings * 0.53);

	vec3 satellite = normalize(vec3(-0.63, 0.41, -0.70));
	float small_d = length(d - satellite);
	float smaller = disc(small_d, 0.037);
	sky += exp(-small_d * 47.0) * vec3(0.25, 0.10, 0.04);
	sky = mix(sky, vec3(0.91, 0.56, 0.43) * (0.68 + clamp((d.x - satellite.x) * 10.0, -0.30, 0.30)), smaller);

	// A sparse upper sheet is independent of the lower cloud banks. Its
	// stretched, broken filaments are intentionally softer toward the horizon.
	vec2 cloud_at = d.xz / max(0.11, d.y + 0.11);
	vec2 high_at = mat2(vec2(0.91, 0.42), vec2(-0.42, 0.91)) * cloud_at;
	float fiber = sky_noise(high_at * vec2(1.08, 7.1) + vec2(2.9, -3.7));
	float veil = sky_noise(high_at * 0.89 - vec2(9.1, 13.3));
	float cirrus = smoothstep(0.55, 0.77, fiber * 0.62 + veil * 0.38);
	cirrus *= smoothstep(0.05, 0.30, d.y);
	vec3 cirrus_ink = mix(vec3(0.57, 0.71, 0.74), vec3(0.97, 0.74, 0.57), sunward);
	sky = mix(sky, cirrus_ink, cirrus * 0.22);

	// Broad lower banks keep their original placement and copper light. The
	// billow-edge erosion fades before the projected pattern can alias.
	vec2 cloud_uv = cloud_at * vec2(1.31, 1.02) + vec2(5.8, 1.2);
	float bank = sky_noise(cloud_uv);
	float billow = sky_noise(cloud_uv * 2.42 + 3.1);
	float wisps = sky_noise(cloud_uv * 5.25 - 6.0);
	float fade = smoothstep(0.07, 0.23, d.y);
	float fines = sky_noise(cloud_uv * 9.45 + vec2(17.1, 3.2) + vec2(billow, bank) * 0.62);
	float cloud = bank * 0.50 + billow * 0.28 + wisps * 0.17 + mix(0.5, fines, fade) * 0.05;
	float opacity = smoothstep(0.475, 0.67, cloud) * smoothstep(0.015, 0.22, d.y);
	vec2 light_step = normalize(sun_vector.xz - d.xz + vec2(0.001)) * 0.18;
	float lit_side = cloud - sky_noise((cloud_uv + light_step) * 2.42 + 3.1) * 0.32 - bank * 0.55;
	float density = smoothstep(0.48, 0.76, cloud);
	float relief = clamp(0.27 + density * 0.37 + lit_side * 2.75 + (wisps - 0.5) * 0.15, 0.0, 1.0);
	vec3 shadow = mix(vec3(0.28, 0.40, 0.54), vec3(0.61, 0.47, 0.44), sunward);
	vec3 lit = mix(vec3(0.77, 0.84, 0.86), vec3(0.97, 0.82, 0.65), sunward);
	float silver = smoothstep(0.47, 0.54, cloud) * (1.0 - smoothstep(0.54, 0.62, cloud));
	vec3 cloud_ink = mix(shadow, lit, relief);
	cloud_ink += vec3(0.14, 0.09, 0.04) * silver * pow(sunward, 4.0);
	sky = mix(sky, cloud_ink, opacity * 0.94);
	COLOR = sky;
}
