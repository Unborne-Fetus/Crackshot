shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Object-space detail follows the fitted model and both animated mechanisms.
uniform vec4 base_tint : source_color = vec4(.18, .20, .23, 1.0);
uniform bool custom_finish = false;
uniform int finish = 0; // 0 blued steel, 1 case colors, 2 walnut, 3 brass, 4 silver
varying vec3 surface_point;

float hash(vec3 p) {
	p = fract(p * .1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 a = floor(p);
	vec3 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(mix(hash(a),hash(a+vec3(1,0,0)),f.x),
		mix(hash(a+vec3(0,1,0)),hash(a+vec3(1,1,0)),f.x),f.y),
		mix(mix(hash(a+vec3(0,0,1)),hash(a+vec3(1,0,1)),f.x),
		mix(hash(a+vec3(0,1,1)),hash(a+vec3(1,1,1)),f.x),f.y),f.z);
}

void vertex() {
	surface_point = VERTEX;
}

instance uniform float held_rain_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	SPECULAR = .5;
	vec3 p = surface_point;
	float grain = noise(p * vec3(1700.0, 1150.0, 65.0));
	float broad = noise(p * 78.0);
	ALBEDO = base_tint.rgb * mix(.96, 1.04, grain);
	METALLIC = .88;
	ROUGHNESS = .30 + grain*.05;
	if (finish == 1) {
		// Restrained mottled blue, straw and plum like an aged case-hardened frame.
		float cloud = noise(p*94.0 + vec3(broad*2.2));
		vec3 straw = vec3(.38, .28, .20);
		vec3 blue = vec3(.11, .24, .29);
		vec3 plum = vec3(.29, .18, .23);
		vec3 colors = mix(straw, blue, smoothstep(.32, .64, cloud));
		colors = mix(colors, plum, smoothstep(.60, .79, broad)*.64);
		ALBEDO = mix(base_tint.rgb, colors, .64) * mix(.97, 1.04, grain);
		METALLIC = .78;
		ROUGHNESS = .34 + grain*.10;
	} else if (finish == 2) {
		float bend = noise(p*vec3(34.0, 26.0, 30.0));
		float fibers = noise(p*vec3(55.0, 17.0, 870.0) + vec3(bend*3.8));
		float rings = .5+.5*sin(p.z*1000.0 + p.y*130.0 + bend*13.0);
		float figure = clamp(.22 + fibers*.54 + rings*.10 + broad*.14, 0.0, 1.0);
		ALBEDO = mix(vec3(.070,.019,.009), vec3(.23,.079,.029), figure);
		METALLIC = 0.0;
		ROUGHNESS = .31 + fibers*.13;
		SPECULAR = .38;
	} else if (finish == 3) {
		ALBEDO *= mix(.80, 1.08, broad);
		METALLIC = .82;
		ROUGHNESS = .30 + grain*.12;
	} else if (finish == 4) {
		ALBEDO *= mix(.88, 1.03, broad);
		METALLIC = .92;
		ROUGHNESS = .22 + grain*.11;
	}
	if (custom_finish) {
		if (finish == 2) {
			ALBEDO = base_tint.rgb*(.42+ALBEDO.r*4.);
		} else {
			float edge = pow(1.-max(dot(NORMAL,VIEW),0.),3.);
			float shine = exp(-abs(reflect(-VIEW,NORMAL).y-.4)*13.);
			ALBEDO = base_tint.rgb*(.8+.35*grain);
			EMISSION = base_tint.rgb*(.18+.24*edge)+vec3(.18,.16,.14)*shine;
			ROUGHNESS *= .78;
		}
	}
	ROUGHNESS = mix(ROUGHNESS, min(ROUGHNESS, .23), held_rain_amount*.78);
	SPECULAR = mix(SPECULAR, max(SPECULAR, .66), held_rain_amount*.75);
}
