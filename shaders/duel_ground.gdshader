shader_type spatial;
uniform sampler2D sand : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float rain = 0.;
varying vec2 ground;
void vertex(){
	ground = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
void fragment(){
	vec4 fine = texture(sand, ground * .287);
	vec4 coarse = texture(gravel, ground * .42);
	float patch = texture(sand, ground * .043).b;
	float path = abs(ground.x + .12*sin(.65*ground.y)+.045*patch);
	float track = 1.-smoothstep(.06,.23,abs(path-1.57));
	track += .67*(1.-smoothstep(.05,.19,abs(path-2.26)));
	float edge = smoothstep(1.6,5.7,path + patch*1.6);
	float stones = smoothstep(.42,.82,patch+edge*.52-track*.14);
	vec4 grain = mix(fine,coarse,stones);
	float darken = 1.-edge*.49-track*.3;
	vec3 base = mix(vec3(.19,.078,.038),vec3(.69,.39,.166),patch);
	base = mix(base,vec3(.18,.104,.074),stones*.62);
	float wet = rain*smoothstep(.26,.6,patch+.19*track);
	ALBEDO = base * (.54+.9*grain.b) * darken * (1.-rain*.27-wet*.36);
	ROUGHNESS = mix(.92,.155,wet);
	NORMAL_MAP = vec3(grain.rg,1.);
	NORMAL_MAP_DEPTH = mix(.88,.11,wet);
	SPECULAR = .23+.44*wet;
}
