shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

varying vec3 local_at;

float speckle(vec3 p) {
	p = fract(p * vec3(0.1031,0.11369,0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	local_at = VERTEX;
}

void fragment() {
	vec3 grain_at = local_at * vec3(45.0,63.0,76.0);
	float grain = (speckle(floor(grain_at)) - 0.5) * (1.0-smoothstep(0.16,0.83,length(fwidth(grain_at))));
	float bands = 0.5 + 0.5*sin(local_at.y*47.0 + local_at.z*54.0 + cos(local_at.x*24.0)*1.7);
	float mineral = 0.5 + 0.5*sin(local_at.y*8.0 - local_at.x*11.0 + cos(local_at.z*14.0)*2.6);
	float detail = 1.0-smoothstep(0.036,0.135,length(fwidth(local_at)));
	ALBEDO = COLOR.rgb * (0.86 + mineral*0.20 + (grain*0.32 - bands*0.15)*detail);
	ROUGHNESS = clamp(0.65 + mineral*0.20 + bands*0.10,0.0,1.0);
	SPECULAR = 0.28;
}
