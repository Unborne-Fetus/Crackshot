shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Keep the texture small enough for the web. Use actual mipmapped source
// material for the close view and neutralize its contrast out at the skyline.
uniform sampler2D stone_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ash_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float stone_center = 0.44;
uniform float ash_center = 0.46;
varying vec3 ground_pos;
varying vec3 ground_normal;

float hash_cell(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract(p.x * p.y);
}

float field(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f*f*(3.0-2.0*f);
	return mix(mix(hash_cell(i),hash_cell(i+vec2(1.0,0.0)),u.x),
		mix(hash_cell(i+vec2(0.0,1.0)),hash_cell(i+1.0),u.x),u.y);
}

vec2 turn_tile(vec2 p) {
	return vec2(dot(p,vec2(0.9239,-0.3827)),dot(p,vec2(0.3827,0.9239)));
}

void vertex() {
	ground_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	ground_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 n = normalize(ground_normal);
	vec3 weights = pow(max(abs(n),vec3(0.001)),vec3(3.5));
	weights /= weights.x+weights.y+weights.z;
	vec2 xz = ground_pos.xz;
	vec2 rotated = turn_tile(xz);
	float slope = 1.0-abs(n.y);
	// Island-shaped weathering and slope exposure, not elevation stripes.
	// Project the fractured plate texture at a scale large enough to read
	// on the side of a rock outcrop, not only as ground-scale grit.
	float province = field(rotated*0.0071 + vec2(29.3,12.5));
	float pocket = field(rotated*vec2(.038,.026)+vec2(13.0,-24.0)+province*2.5);
	float facet = field(rotated*0.084 + vec2(31.7,-6.0) + pocket*0.85);
	float erosion = pocket*0.54+province*0.29+facet*0.17;
	float stone = smoothstep(0.38,0.70,slope*0.93 + erosion*0.68);
	float distance_at = length(VERTEX);
	float close = 1.0-smoothstep(35.0,172.0,distance_at);
	float material_scale = mix(0.077,0.103,province);
	float rock_x = texture(stone_albedo,turn_tile(ground_pos.zy)*material_scale + vec2(0.61,0.27)).r;
	float rock_y = texture(stone_albedo,rotated*material_scale + vec2(0.17,0.89)).r;
	float rock_z = texture(stone_albedo,turn_tile(ground_pos.xy)*material_scale + vec2(0.42,0.16)).r;
	float rock_grain = dot(vec3(rock_x,rock_y,rock_z),weights)-stone_center;
	float soil_grain = texture(ash_albedo,rotated*0.31 + vec2(0.19,0.33)).r-ash_center;
	float grain = mix(soil_grain,rock_grain,stone);
	// Soil and cliffs have different chroma and structure at terrain
	// scale. A broken mineral tint reads on skyline ridges even after
	// texture mip filtering has removed small crevices.
	float oxidation = smoothstep(.42,.67,province*.60+pocket*.40);
	float fracture = smoothstep(-.19,.13,rock_grain);
	// Geological laminae break up rock slopes. Warp the bands by erosion
	// so ridges show long irregular mineral outcrops, not stripes on the floor.
	float layer_at = ground_pos.y*.078 + rotated.x*.018 + rotated.y*.011 + pocket*1.72 + province*.50;
	float phase = abs(fract(layer_at)-0.50);
	float band_aa = max(fwidth(layer_at),0.009);
	float strata = 1.0-smoothstep(0.11,0.17+band_aa,phase);
	strata *= smoothstep(0.21,0.53,slope) * smoothstep(0.25,0.62,pocket);
	strata *= 1.0-smoothstep(0.15,0.60,band_aa);
	vec3 cool_bedrock = vec3(.74,.88,.99);
	vec3 iron_faces = vec3(1.16,.86,.73);
	vec3 weathered = mix(cool_bedrock,iron_faces,oxidation) * (0.83 + fracture*.19);
	weathered = mix(weathered,weathered * vec3(.80,.91,1.06),strata*.66);
	vec3 drift = mix(vec3(.91,.87,.86),vec3(1.12,1.01,.88),pocket);
	vec3 dust = drift * (0.96 + facet*.09);
	vec3 surface = COLOR.rgb * mix(dust,weathered,stone);
	ALBEDO = surface * (0.92 + (province-0.5)*0.20 + clamp(grain,-0.35,0.35)*(0.22 + close*0.26));
	// Height from the same material, reconstructed tangentially in view space.
	// It is subtle and fades before distant texels can produce sheen.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 b1 = cross(dy,normalize(NORMAL));
	vec3 b2 = cross(normalize(NORMAL),dx);
	float determinant = dot(dx,b1);
	vec3 gradient = sign(determinant)*(dFdx(grain)*b1+dFdy(grain)*b2) / max(abs(determinant),0.000004);
	float magnitude = max(length(gradient),0.001);
	NORMAL = normalize(NORMAL - gradient*min(mix(0.009,0.038,stone),0.16/magnitude)*close);
	ROUGHNESS = mix(0.97,0.83,stone);
	SPECULAR = 0.19;
}
