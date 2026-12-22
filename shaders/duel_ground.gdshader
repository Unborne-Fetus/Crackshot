shader_type spatial;
uniform sampler2D sand : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float rain = 0.;
uniform float wind = 0.;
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
	float grooves = sin(path*84.+patch*5.);
	float grit = texture(gravel,ground*1.92).b;
	float darken = (1.-edge*.45-track*(.28+.062*grooves))*(.82+.37*grit);
	vec3 base = mix(vec3(.19,.078,.038),vec3(.69,.39,.166),patch);
	base = mix(base,vec3(.18,.104,.074),stones*.62);
	float wet = rain*smoothstep(.44,.55,patch+.19*track);
	ALBEDO = base * (.54+.9*grain.b) * darken * (1.-rain*.27-wet*.36);
	ROUGHNESS = mix(.92,.155,wet);
	vec2 relief = grain.rg;
	if(wet>.0){
		vec2 cell = ground*2.2;
		float seed = fract(sin(dot(floor(cell),vec2(25.13,57.78)))*923.31);
		vec2 offset = fract(cell)-.5;
		float r = length(offset);
		float age = fract(wind*1.23+seed);
		float wave = sin(r*88.-age*42.)*(1.-smoothstep(.0,.09,abs(r-age*.45)));
		relief = mix(relief,vec2(.5)+offset*wave*(1.-age)*1.95,wet*.92);
	}
	NORMAL_MAP = vec3(relief,1.);
	NORMAL_MAP_DEPTH = mix(.88,.21,wet);
	SPECULAR = .23+.44*wet;
}
