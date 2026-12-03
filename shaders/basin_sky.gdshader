shader_type sky;

float disc(float d, float r) {
	return 1.0 - smoothstep(r - 0.0015, r + 0.0015, d);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float horizon = exp(-abs(d.y) * 7.0);
	float upper = smoothstep(-0.08, 0.84, d.y);
	vec3 sky = mix(vec3(0.105, 0.087, 0.168), vec3(0.014, 0.016, 0.054), upper);
	sky += horizon * mix(vec3(0.22, 0.105, 0.17), vec3(0.25, 0.36, 0.40), smoothstep(-0.6, 0.8, d.x));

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
	sky = mix(sky, outer, moon * 0.97);
	sky = mix(sky, vec3(0.73, 0.59, 0.75), rings * 0.59);

	vec3 satellite = normalize(vec3(-0.63, 0.41, -0.70));
	float small_d = length(d - satellite);
	float smaller = disc(small_d, 0.037);
	sky += exp(-small_d * 47.0) * vec3(0.25, 0.10, 0.04);
	sky = mix(sky, vec3(0.91, 0.56, 0.43) * (0.68 + clamp((d.x - satellite.x) * 10.0, -0.30, 0.30)), smaller);

	vec2 stars = SKY_COORDS * vec2(1240.0, 760.0);
	vec2 tile = floor(stars);
	float rand = fract(sin(dot(tile, vec2(127.1, 311.7))) * 43758.5453);
	float pin = (1.0 - smoothstep(0.01, 0.17, length(fract(stars) - 0.5))) * smoothstep(0.972, 0.999, rand);
	sky += pin * smoothstep(0.10, 0.38, d.y) * (1.0 - moon) * (1.0 - smaller) * vec3(0.78, 0.86, 1.0) * 0.74;

	float discharge = exp(-abs(d.y - (0.13 + 0.105 * sin(d.x * 3.9 + 0.38))) * 31.0);
	float curtain = max(0.0, 0.50 + 0.18 * sin(d.x * 63.0) + 0.12 * sin(d.x * 143.0));
	sky += discharge * curtain * (1.0 - moon) * vec3(0.037, 0.22, 0.22);
	COLOR = sky;
}
