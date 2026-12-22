shader_type spatial;
uniform sampler2D hardpan : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D hardpan_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D shingle : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D shingle_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D gravel : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float rain = 0.;
uniform float wind = 0.;
varying vec2 ground;
void vertex(){
	ground = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment(){
	vec4 fine = texture(sand,ground*.41);
	vec4 gravelly = texture(gravel,ground*.63);
	float patch = texture(sand,ground*.043).b;
	vec2 uv = ground*.23+vec2(patch-.5)*.134;
	vec2 scree = mat2(vec2(.8,.6),vec2(-.6,.8))*ground*.32;
	vec3 clay = texture(hardpan,uv).rgb;
	vec3 rock = texture(shingle,scree).rgb;
	float path = abs(ground.x+.12*sin(.65*ground.y)+.09*(patch-.5));
	float line = abs(path-1.57);
	float track = 1.-smoothstep(.05,.18,line);
	track += .58*(1.-smoothstep(.055,.17,abs(path-2.21)));
	float edge = smoothstep(1.9,6.1,path+patch*1.5);
	float stones = smoothstep(.34,.78,patch+edge*.46-track*.21+.28*(rock.r-.56));
	float ridge = smoothstep(.048,.103,line)*(1.-smoothstep(.11,.2,line));
	float darken = (1.-edge*.42-track*.26+.084*ridge)*(.69+patch*.6);
	vec3 earth = pow(clay,vec3(2.28))*vec3(3.32,2.68,2.26);
	vec3 pebbles = pow(rock,vec3(2.15))*vec3(.87,.75,.69);
	vec3 base = mix(earth,pebbles,stones);
	float wet = rain*smoothstep(.42,.54,patch+.14*track-.08*stones);
	ALBEDO = base*(.77+.46*fine.b)*darken*(1.-rain*.16-wet*.42);
	ROUGHNESS = mix(.96-.19*gravelly.b,.135,wet);
	vec2 clay_n = texture(hardpan_n,uv).rg-.5;
	vec2 stones_n = texture(shingle_n,scree).rg-.5;
	stones_n = mat2(vec2(.8,.6),vec2(-.6,.8))*stones_n;
	vec2 relief = mix(clay_n,stones_n,stones)+.31*(fine.rg-.5);
	relief.x -= sign(ground.x)*sign(path-1.57)*ridge*.052;
	if(wet>.0){
		vec2 cell = ground*2.2;
		float seed = fract(sin(dot(floor(cell),vec2(25.13,57.78)))*923.31);
		vec2 offset = fract(cell)-.5;
		float r = length(offset);
		float age = fract(wind*1.23+seed);
		float wave = sin(r*88.-age*42.)*(1.-smoothstep(.0,.09,abs(r-age*.45)));
		relief = mix(relief,offset*wave*(1.-age)*.26,wet*.95);
	}
	NORMAL_MAP = vec3(clamp(relief+.5,.0,1.),1.);
	NORMAL_MAP_DEPTH = mix(.96,.58,wet);
	SPECULAR = .21+.46*wet;
}
