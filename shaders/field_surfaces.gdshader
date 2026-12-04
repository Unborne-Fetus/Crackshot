shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 paint : source_color = vec4(1.0);
uniform int finish = 0; // 0 painted metal, 1 cast masonry, 2 tunnel liner, 3 glass, 4 paving.
uniform bool instanced_color = false;
varying vec3 world_at;
varying vec3 world_normal;

float field_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract(p.x * p.y);
}

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 axis = abs(normalize(world_normal));
	bool horizontal = axis.y > max(axis.x, axis.z);
	vec2 plane = horizontal ? world_at.xz : (axis.x > axis.z ? world_at.zy : world_at.xy);
	vec2 size = vec2(3.1, 1.78);
	if (finish == 1) { size = vec2(2.1, 0.72); }
	if (finish == 2) { size = horizontal ? vec2(4.65, 4.65) : vec2(3.2, 1.62); }
	if (finish == 3) { size = vec2(1.96, 1.48); }
	if (finish == 4) { size = vec2(6.1, 4.4); }
	vec2 coord = plane / size;
	if (finish == 1) { coord.x += 0.50 * mod(floor(coord.y), 2.0); }
	vec2 local = fract(coord);
	vec2 edge_pos = min(local, 1.0 - local);
	float edge = min(edge_pos.x, edge_pos.y);
	float pixel = max(length(fwidth(coord)), 0.0004);
	float resolved = 1.0 - smoothstep(0.04, 0.17, pixel);
	float seam = (1.0 - smoothstep(0.008, 0.008 + pixel, edge)) * resolved;
	float rim = (1.0 - smoothstep(0.003, 0.003 + pixel, abs(edge - 0.023))) * resolved;
	float bolt = (1.0 - smoothstep(0.009, 0.009 + pixel, length(edge_pos - vec2(0.055)))) * resolved;
	float dust = field_hash(floor(plane * 32.0)) - 0.50;
	dust *= 1.0 - smoothstep(0.15, 0.80, length(fwidth(plane * 32.0)));
	float patch = field_hash(floor(coord));
	float runoff = 0.5 + 0.5 * sin(plane.x * 8.7 + sin(plane.x * 0.63) * 4.0) * sin(plane.y * 0.42);
	float weather = (0.85 + patch * 0.19 + dust * 0.22) * (0.89 + runoff * 0.20);
	vec3 base = paint.rgb * (instanced_color ? COLOR.rgb : vec3(1.0));
	ALBEDO = base * (weather * (1.0 - seam * 0.51) + rim * 0.16 + bolt * 0.19);
	ROUGHNESS = finish == 0 ? 0.57 + patch * 0.25 : 0.90;
	METALLIC = finish == 0 ? 0.18 : 0.03;
	SPECULAR = 0.37;
	if (finish == 2) {
		float band_at = fract(world_at.y * 0.189 + 0.13);
		float band = smoothstep(0.32, 0.37, band_at) * (1.0 - smoothstep(0.44, 0.48, band_at));
		ALBEDO = mix(ALBEDO, base * vec3(1.10, 0.70, 0.46), band * 0.30 * (horizontal ? 0.0 : 1.0));
	}
	if (finish == 3) {
		float mir = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
		float lit = smoothstep(0.79, 0.92, patch) * (1.0 - seam);
		float sill = smoothstep(0.78, 0.81, local.y) * (1.0 - smoothstep(0.84, 0.88, local.y));
		ALBEDO = mix(base * vec3(0.40, 0.66, 0.75), vec3(0.29, 0.54, 0.62), 0.20 + mir * 0.64);
		ALBEDO = mix(ALBEDO, vec3(0.11, 0.083, 0.063), seam * 0.83);
		ROUGHNESS = 0.26 + seam * 0.48;
		METALLIC = 0.29;
		EMISSION = vec3(0.14, 0.075, 0.029) * lit * (0.37 + 0.55 * sill);
	}
}
