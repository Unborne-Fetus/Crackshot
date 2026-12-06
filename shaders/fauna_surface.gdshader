shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

varying vec3 local_at;
uniform vec4 skin_profile = vec4(52.0,1.0,.72,.095);
uniform float micro_relief : hint_range(0.0,1.0) = .65;

float speckle(vec3 p) {
	p = fract(p * vec3(0.1031,0.11369,0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float weather(vec3 p) {
	vec3 v = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 low = vec4(speckle(v), speckle(v+vec3(1,0,0)), speckle(v+vec3(0,1,0)), speckle(v+vec3(1,1,0)));
	vec4 high = vec4(speckle(v+vec3(0,0,1)), speckle(v+vec3(1,0,1)), speckle(v+vec3(0,1,1)), speckle(v+vec3(1,1,1)));
	return mix(mix(mix(low.x,low.y,f.x),mix(low.z,low.w,f.x),f.y), mix(mix(high.x,high.y,f.x),mix(high.z,high.w,f.x),f.y),f.z);
}

void vertex() {
	local_at = VERTEX;
}

void fragment() {
	// Subtle, object-space pores and uneven patches, not contour stripes.
	vec3 grain_at = local_at * vec3(1.0,1.0,skin_profile.y);
	vec3 fine_at = grain_at * skin_profile.x;
	float fine_weight = (1.0-smoothstep(.20,.86,length(fwidth(fine_at)))) *
		(1.0-smoothstep(10.0,37.0,length(VERTEX)));
	// Interpolate pores rather than switching entire cells at their edges.
	// At distant footprints return to the existing broad pigment only.
	float pore = 0.0;
	if (fine_weight>.001) {
		pore = smoothstep(.57,.82,weather(fine_at))*fine_weight;
	}
	float patina = weather(grain_at*7.2+vec3(3.2,12.9,-4.1));
	ALBEDO = COLOR.rgb * (.91+patina*.17-pore*skin_profile.w);
	ROUGHNESS = clamp(skin_profile.z+(patina-.5)*.16+pore*.06,.43,.99);
	// Derive a shallow surface gradient from the same resolved pore field.
	// View-space position derivatives keep the relief attached to the
	// articulated mesh, with no extra texture fetch or polygon.
	vec3 base_normal = normalize(NORMAL);
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 tx = cross(py,base_normal);
	vec3 ty = cross(base_normal,px);
	float determinant = dot(px,tx);
	float height = -pore * skin_profile.w * .018;
	vec3 gradient = (tx*dFdx(height)+ty*dFdy(height))*sign(determinant)/max(abs(determinant),1e-7);
	float magnitude = length(gradient);
	gradient *= min(1.0,.23/max(magnitude,1e-6));
	NORMAL = normalize(base_normal-gradient*micro_relief*fine_weight);
	SPECULAR = .32;
}
