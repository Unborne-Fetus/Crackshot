shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 paint : source_color = vec4(1.0);
uniform int finish = 0; // 0 painted metal, 1 cast masonry, 2 tunnel liner, 3 glass, 4 paving.
uniform bool instanced_color = false;
uniform float architectural_scale : hint_range(0.0, 1.0) = 1.0;
varying vec3 world_at;
varying vec3 world_normal;

float field_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract(p.x * p.y);
}

float field_mottle(vec2 p) {
	vec2 cell = floor(p);
	vec2 blend = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(field_hash(cell),field_hash(cell+vec2(1.0,0.0)),blend.x),
		mix(field_hash(cell+vec2(0.0,1.0)),field_hash(cell+vec2(1.0,1.0)),blend.x),blend.y);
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
	if (finish == 2) { size = horizontal ? vec2(5.65, 4.65) : vec2(4.7, 2.55); }
	if (finish == 3) { size = vec2(1.96, 1.48); }
	if (finish == 4) { size = vec2(6.1, 4.4); }
	vec2 coord = plane / size;
	if (finish == 1) { coord.x += 0.50 * mod(floor(coord.y), 2.0); }
	vec2 local = fract(coord);
	vec2 edge_pos = min(local, 1.0 - local);
	float edge = min(edge_pos.x, edge_pos.y);
	float pixel = max(length(fwidth(coord)), 0.0004);
	// Panel marks fade on chamfers. Texture grain stays continuous where
	// faces change projection; ribs should look shaped, not UV-seamed.
	float planar = smoothstep(.78,.98,max(axis.x,max(axis.y,axis.z)));
	float resolved = (1.0 - smoothstep(0.04, 0.17, pixel)) * planar;
	float seam = (1.0 - smoothstep(0.008, 0.008 + pixel, edge)) * resolved;
	float rim = (1.0 - smoothstep(0.003, 0.003 + pixel, abs(edge - 0.023))) * resolved;
	float bolt = (1.0 - smoothstep(0.009, 0.009 + pixel, length(edge_pos - vec2(0.055)))) * resolved;
	float dust = field_hash(floor(plane * 32.0)) - 0.50;
	dust *= 1.0 - smoothstep(0.15, 0.80, length(fwidth(plane * 32.0)));
	float patch = field_hash(floor(coord));
	// Weathering stays softly varied and matte. Avoid the old periodic
	// sine at shallow camera angles, which made walls read like fabric.
	vec3 mix_axis = axis*axis*axis*axis;
	mix_axis /= max(dot(mix_axis,vec3(1.0)),0.001);
	float stain = 0.0;
	if (mix_axis.x>.001) {
		stain += mix_axis.x*field_mottle(world_at.zy*vec2(.23,.11));
	}
	if (mix_axis.y>.001) {
		stain += mix_axis.y*field_mottle(world_at.xz*vec2(.23,.11));
	}
	if (mix_axis.z>.001) {
		stain += mix_axis.z*field_mottle(world_at.xy*vec2(.23,.11));
	}
	dust *= planar;
	patch = mix(.5,patch,planar);
	float weather = (0.93 + patch * 0.08 + dust * 0.075) * (0.94 + stain * 0.12);
	float seam_value = finish == 2 ? 0.33 : 0.42;
	vec3 base = paint.rgb * (instanced_color ? COLOR.rgb : vec3(1.0));
	ALBEDO = base * (mix(0.98,weather,architectural_scale) * (1.0 - seam * seam_value * architectural_scale)
		+ (rim * 0.105 + bolt * 0.115) * architectural_scale);
	ROUGHNESS = finish == 0 ? 0.57 + patch * 0.25 : 0.90;
	METALLIC = finish == 0 ? 0.18 : 0.03;
	SPECULAR = 0.37;
	if (finish == 2) {
		ALBEDO = mix(ALBEDO, base * vec3(.87, .98, 1.10),
			.22 * smoothstep(.30,.81,stain));
		ROUGHNESS = .84 + stain*.12;
	}
	if (finish == 3) {
		float mir = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
		float lit = smoothstep(0.79, 0.92, patch) * (1.0 - seam);
		float sill = smoothstep(0.78, 0.81, local.y) * (1.0 - smoothstep(0.84, 0.88, local.y));
		ALBEDO = mix(base * vec3(0.40, 0.66, 0.75), vec3(0.29, 0.54, 0.62), 0.20 + mir * mix(.35,.64,architectural_scale));
		ALBEDO = mix(ALBEDO, vec3(0.11, 0.083, 0.063), seam * 0.83 * architectural_scale);
		ROUGHNESS = 0.26 + seam * 0.48 + (1.0 - architectural_scale) * .15;
		METALLIC = 0.29;
		EMISSION = vec3(0.14, 0.075, 0.029) * lit * (0.37 + 0.55 * sill);
	}
}
