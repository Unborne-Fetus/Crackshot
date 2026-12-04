shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Physical UVs: signed metres from the centre and chainage in metres.
// Every open, bore and city road uses this one surface and stripe pattern.
uniform vec4 deck : source_color = vec4(0.258, 0.273, 0.273, 1.0);
uniform vec4 shoulder : source_color = vec4(0.323, 0.300, 0.273, 1.0);
uniform vec4 edge_paint : source_color = vec4(0.76, 0.72, 0.61, 1.0);
uniform vec4 center_paint : source_color = vec4(0.85, 0.65, 0.38, 1.0);
uniform float shoulder_start = 4.32;
uniform float road_half_width = 5.15;
uniform float paint_period = 10.0;
varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float fleck(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract(p.x * p.y);
}

float wear(vec2 p) {
	vec2 i = floor(p);
	vec2 u = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(fleck(i),fleck(i+vec2(1.0,0.0)),u.x),
		mix(fleck(i+vec2(0.0,1.0)),fleck(i+vec2(1.0,1.0)),u.x),u.y);
}

void fragment() {
	float section = abs(UV.x);
	float feather = max(fwidth(UV.x), 0.003);
	float downroad = max(fwidth(UV.y), 0.005);
	float divided = 1.0 - clamp(COLOR.g, 0.0, 1.0);
	float rim = divided * smoothstep(road_half_width - 0.16, road_half_width, section);
	float verge = divided * smoothstep(shoulder_start - 0.16, shoulder_start + 0.42, section);
	float patch = (wear(world_xz*.53)-.5)*1.5 + (wear(world_xz*.092+vec2(18.7,22.1))-.5)*.50;
	float grains = (fleck(floor(world_xz * 41.0)) - 0.5) * (1.0 - smoothstep(0.16, 0.78, length(fwidth(world_xz * 41.0))));
	float track_near = (section - 1.55) * 1.95;
	float track_far = (section - 3.03) * 1.95;
	float track = divided * (exp(-track_near * track_near) + exp(-track_far * track_far));
	vec3 base = mix(deck.rgb, shoulder.rgb, verge) * (0.985 + patch * 0.025 + grains * 0.16 - track * 0.052 - rim * 0.06);

	// Shared pavement may retain the owning lane's center dashes, but no
	// shoulder stripe can cross another branch of the intersection.
	float edge = divided * (1.0 - smoothstep(0.055, 0.055 + feather, abs(section - 4.21)));
	float axispaint = 1.0 - smoothstep(0.082, 0.082 + feather, section);
	float cadence = abs(mod(UV.y + paint_period * 0.5, paint_period) - paint_period * 0.5);
	float dash = 1.0 - smoothstep(1.66, 1.66 + downroad, cadence);
	float clarity = 1.0 - smoothstep(0.19, 0.67, feather);
	float marking = clamp(max(edge, axispaint * dash), 0.0, 1.0) * clarity * (0.86 + grains * 0.10);
	float street = clamp(COLOR.r, 0.0, 1.0);
	ALBEDO = mix(base, mix(center_paint.rgb, edge_paint.rgb, edge), marking * street);
	// Blue vertex channel is used only by compact city crossing decals;
	// the usual road surface and shoulders remain identical.
	ALBEDO = mix(ALBEDO, edge_paint.rgb, clamp(COLOR.b, 0.0, 1.0) * 0.73);
	ROUGHNESS = mix(0.89, 0.95, verge);
	METALLIC = 0.015;
	SPECULAR = 0.24;
	EMISSION = ALBEDO * (0.024 + 0.033 * marking * street);
}
