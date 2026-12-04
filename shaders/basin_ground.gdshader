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
	float wash = field(rotated*0.012 + vec2(29.3,12.5));
	float pocket = field(xz*0.049 + vec2(13.0,-24.0));
	float stone = smoothstep(0.41,0.71,slope*0.88 + pocket*0.38 + wash*0.23);
	float distance_at = length(VERTEX);
	float close = 1.0-smoothstep(37.0,145.0,distance_at);
	float material_scale = 0.165;
	float rock_x = texture(stone_albedo,turn_tile(ground_pos.zy)*material_scale + vec2(0.61,0.27)).r;
	float rock_y = texture(stone_albedo,rotated*material_scale + vec2(0.17,0.89)).r;
	float rock_z = texture(stone_albedo,turn_tile(ground_pos.xy)*material_scale + vec2(0.42,0.16)).r;
	float rock_grain = dot(vec3(rock_x,rock_y,rock_z),weights)-stone_center;
	float soil_grain = texture(ash_albedo,rotated*0.44 + vec2(0.19,0.33)).r-ash_center;
	float grain = mix(soil_grain,rock_grain,stone);
	// Slow variation controls hue across regions, never a contour map. Rock and
	// ash retain the same world scale on slopes, paths and LOD transitions.
	vec3 weathered = mix(vec3(0.93,0.97,1.02),vec3(1.07,1.01,0.94),wash);
	vec3 dust = mix(vec3(0.98,1.01,1.02),vec3(1.06,1.02,0.95),pocket);
	vec3 surface = COLOR.rgb * mix(dust,weathered,stone);
	ALBEDO = surface * (0.96 + (wash-0.5)*0.13 + clamp(grain,-0.35,0.35)*(0.40 + close*0.43));
	// Height from the same material, reconstructed tangentially in view space.
	// It is subtle and fades before distant texels can produce sheen.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 b1 = cross(dy,normalize(NORMAL));
	vec3 b2 = cross(normalize(NORMAL),dx);
	float determinant = dot(dx,b1);
	vec3 gradient = sign(determinant)*(dFdx(grain)*b1+dFdy(grain)*b2) / max(abs(determinant),0.000004);
	float magnitude = max(length(gradient),0.001);
	NORMAL = normalize(NORMAL - gradient*min(0.022,0.21/magnitude)*close);
	ROUGHNESS = mix(0.97,0.83,stone);
	SPECULAR = 0.19;
}
