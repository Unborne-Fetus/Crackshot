// Exterior surfaces inherit the same two mineral fields. World-space
// coordinates keep the deposit continuous across streamed cell seams,
// but the receiving surface decides where it traps or sheds sediment.
global uniform float crackshot_field_cohesion;

float field_sediment_hash(vec2 p) {
	vec3 q=fract(vec3(p.xyx)*.1031);
	q+=dot(q,q.yzx+31.73);
	return fract((q.x+q.y)*q.z);
}
float field_sediment_noise(vec2 p) {
	vec2 i=floor(p);
	vec2 w=fract(p);
	w=w*w*(3.-2.*w);
	return mix(mix(field_sediment_hash(i),field_sediment_hash(i+vec2(1.,0.)),w.x),
		mix(field_sediment_hash(i+vec2(0.,1.)),field_sediment_hash(i+1.),w.x),w.y);
}
vec2 field_sediment(vec2 p) {
	float iron=field_sediment_noise(p*.014+vec2(19.6,8.2));
	float wind=field_sediment_noise(p*.21+vec2(-7.7,21.3));
	return vec2(iron,wind);
}
vec3 field_mineral_coat(vec3 color,vec2 deposit,float hold,float amount) {
	// Relative color, not an opaque uniform layer: preserves warm and
	// cool biomes as well as local polished edges and road markings.
	float coat=clamp(amount*hold*crackshot_field_cohesion,0.,1.);
	vec3 bias=mix(vec3(.87,.96,1.09),vec3(1.17,1.01,.81),smoothstep(.23,.78,deposit.x));
	float grit=mix(.84,1.12,deposit.y);
	return color*mix(vec3(1.),bias*grit,coat);
}
