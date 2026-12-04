shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 finish_color : source_color = vec4(0.32, 0.43, 0.48, 1.0);
uniform float finish_roughness = 0.49;
uniform float finish_metallic = 0.34;
uniform bool deck_tile = false;

varying vec3 hull_pos;
varying vec3 hull_normal;

void vertex() {
	hull_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hull_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float lattice_hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * 0.1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float stripe(float distance_to_seam, float width, float aa) {
	return 1.0 - smoothstep(width, width + aa, distance_to_seam);
}

void fragment() {
	vec3 axis = abs(normalize(hull_normal));
	vec2 plane = axis.y > max(axis.x, axis.z)
		? hull_pos.xz
		: (axis.x > axis.z ? hull_pos.zy : hull_pos.xy);
	vec2 tile_uv = plane / vec2(2.30, 2.30);
	vec2 local = fract(tile_uv);
	vec2 cells = floor(tile_uv);
	vec2 near_edge = min(local, 1.0 - local);
	float aa = max(max(fwidth(tile_uv.x), fwidth(tile_uv.y)) * 0.78, 0.0005);
	float edge = min(near_edge.x, near_edge.y);
	float seams = stripe(edge, 0.010, aa) * (1.0 - smoothstep(0.05, 0.13, aa));
	float bevel = stripe(abs(edge - 0.020), 0.0028, aa) * (1.0 - smoothstep(0.04, 0.11, aa));
	vec2 bolt = near_edge - vec2(0.075, 0.075);
	float fastener = stripe(length(bolt), 0.013, aa) * (1.0 - smoothstep(0.025, 0.08, aa));
	float brush_freq = plane.y * 283.0 + sin(plane.x * 1.85) * 0.60;
	float brush_aa = fwidth(brush_freq);
	float brushed = 0.5 + 0.5 * sin(brush_freq);
	brushed = mix(brushed, 0.5, smoothstep(0.30, 3.0, brush_aa));
	float grain = lattice_hash(floor(plane * 91.0)) - 0.5;
	grain *= 1.0 - smoothstep(0.10, 0.72, length(fwidth(plane * 91.0)));
	float patch = lattice_hash(cells);
	float grease = 0.5 + 0.5 * sin(plane.x * 1.45 + cos(plane.y * 2.26) * 1.6) * sin(plane.y * 1.19);
	float tone = mix(0.83, 1.07, grease) + grain * 0.11 + (brushed - 0.5) * 0.10;
	if (deck_tile && axis.y > 0.75) {
		tone *= mix(0.83, 1.13, patch);
		tone = (tone * (1.0 - seams * 0.65) + bevel * 0.19) * (1.0 - fastener * 0.30);
		ROUGHNESS = clamp(finish_roughness + fastener * 0.2 + patch * 0.12, 0.0, 1.0);
	} else {
		ROUGHNESS = clamp(finish_roughness + (brushed - 0.5) * 0.17 + grease * 0.07, 0.0, 1.0);
	}
	ALBEDO = finish_color.rgb * tone;
	METALLIC = finish_metallic;
	SPECULAR = 0.53;
}
