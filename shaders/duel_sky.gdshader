shader_type sky;

float noise(vec2 p) {
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	vec2 i = floor(p);
	vec4 corners = vec4(0., 1., 57., 58.) + dot(i, vec2(1., 57.));
	vec4 n = fract(sin(corners) * 43758.54);
	return mix(mix(n.x,n.y,f.x),mix(n.z,n.w,f.x),f.y);
}

void sky() {
	float h = max(0., EYEDIR.y);
	vec3 col = mix(vec3(1.,.67,.37),vec3(.88,.39,.24),smoothstep(.02,.32,h));
	col = mix(col,vec3(.19,.23,.36),smoothstep(.24,.75,h));
	vec2 p = EYEDIR.xz / (h+.05) * vec2(1.,6.);
	float dust = noise(p)*.56 + noise(p*2.)*.26 + noise(p*5.)*.18;
	col += vec3(.23,.19,.12) * smoothstep(.51,.78,dust) * smoothstep(.1,.25,h);
	float d = distance(EYEDIR,normalize(vec3(.259,.265,-1.)));
	col += vec3(.55,.33,.08)*exp(-5.*d);
	COLOR = mix(vec3(1.,1.,.83),col,smoothstep(.093,.097,d));
}
