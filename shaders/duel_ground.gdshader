shader_type spatial;
uniform sampler2D sand : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 ground;
void vertex(){
	ground = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
void fragment(){
	vec4 fine = texture(sand, ground * .24);
	float patch = texture(sand, ground * .033).b;
	float rut = abs(abs(ground.x + .08 * sin(ground.y)) - 2.);
	float track = 1. - smoothstep(.055,.16,rut);
	ALBEDO = mix(vec3(.24,.092,.049),vec3(.65,.35,.175),patch) * (.65+.72*fine.b-.19*track);
	ROUGHNESS = .95;
	NORMAL_MAP = vec3(fine.rg,1.);
	NORMAL_MAP_DEPTH = .58;
}
