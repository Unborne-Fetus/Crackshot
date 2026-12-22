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
		rough = .69;
	} else if(type<1.5) {
		base *= (.67+knots*.3+dust*.42);
		rough = .47;
		METALLIC = .36;
	} else if(type<2.5) {
		float layer = sin(pos.y*4.3 + knots*2. + pos.x*.2);
		base *= (.74+layer*.067+dust*.44);
	} else {
		EMISSION = base * (lamps+.05)*1.75;
		rough = .22;
	}
	ALBEDO = base * ao;
	ROUGHNESS = rough*(1.-.35*rain);
}
