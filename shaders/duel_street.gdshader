shader_type spatial;
// Batches share one weathered finish. Custom data carries tint and surface type.
uniform sampler2D grain : repeat_enable,filter_linear_mipmap;
uniform float lamps = 0.;
uniform float rain = 0.;
varying vec3 pos;
varying vec3 axis;
varying vec4 swatch;
void vertex(){
	pos = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	axis = abs(normalize(MODEL_NORMAL_MATRIX*NORMAL));
	swatch = INSTANCE_CUSTOM;
}
void fragment(){
	vec2 p = axis.y>.8 ? pos.xz : vec2(axis.x>.6?pos.z:pos.x,pos.y);
	float type = swatch.a;
	float knots = texture(grain,p*.22).b;
	float dust = texture(grain,p*.51).b;
	float v = texture(grain,p*vec2(.17,2.2)+knots*.028).b;
	float ao = .6+.4*smoothstep(0.,.77,pos.y);
	vec3 base = swatch.rgb;
	float rough = .84;
	if(type<.5) {
		// Board ends, chipped paint, knots and fine grain.
		float s = p.y*4.67;
		float seam = smoothstep(.0,.037,min(fract(s),1.-fract(s)));
		float stain = fract(sin(floor(s)*78.1)*142.3);
		base *= (.64+.54*v+.25*stain)*(.55+.45*seam);
		base = mix(base,vec3(.35,.188,.078),smoothstep(.57,.83,v*.6+dust*.4)*.66);
		vec2 grain_uv = vec2(p.x*.59+stain,fract(s));
		vec2 delta = fract(grain_uv)-vec2(.52,.46);
		float ring = length(delta*vec2(2.3,1.6));
		float curls = sin(64.*ring+17.*knots);
		float nail = 1.-smoothstep(.015,.036,length((fract(grain_uv)-vec2(.05,.32))*vec2(6.,1.)));
		base *= 1.+.15*curls*exp(-ring*4.)-.24*exp(-ring*9.)-.53*nail;
		rough = .73-.17*v;
	} else if(type<1.5) {
		base *= (.67+knots*.3+dust*.42);
		rough = .47;
		METALLIC = .36;
	} else if(type<2.5) {
		float layer = sin(pos.y*4.3 + knots*2. + pos.x*.2);
		base *= (.74+layer*.067+dust*.44);
	} else {
		float pane = sin(p.x*25.)*.09+sin(p.y*6.2)*.12;
		float gradient = .45+.55*abs(cos(p.y*1.84));
		float warmth = (.73+pane)*gradient;
		base *= .34+warmth*.4;
		EMISSION = base * (lamps+.05)*3.85*warmth;
		EMISSION += vec3(.08,.12,.19)*pow(1.-abs(dot(VIEW,NORMAL)),2.);
		rough = .22;
	}
	ALBEDO = base * ao;
	ROUGHNESS = rough*(1.-.35*rain);
}
