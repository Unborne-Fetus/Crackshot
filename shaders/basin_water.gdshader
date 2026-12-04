shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Mineral shallows reflect the Ashfall sky without a screen copy or
// a separate depth pass. All water tiles sample this same moving field.
uniform vec4 deep_water : source_color = vec4(0.115,0.260,0.272,1.0);
uniform vec4 grey_sky : source_color = vec4(0.39,0.53,0.56,1.0);
varying vec2 surface_at;

void vertex() {
	surface_at = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

void fragment() {
	vec2 p = surface_at;
	float t = TIME;
	float fade = 1.0 - smoothstep(.08,1.35,length(fwidth(p)));
	float broad_shift = sin(dot(p,vec2(.039,-.025)) + t*.16);
	float cross_shift = sin(dot(p,vec2(.025,.048)) - t*.19);
	float long_a = dot(p,vec2(.153,.204)) + t*.47 + broad_shift*1.7;
	float long_b = dot(p,vec2(-.226,.095)) + t*.56 + cross_shift*1.65;
	float short_a = dot(p,vec2(.54,-.43)) + t*.84 + sin(long_b)*.66;
	float short_b = dot(p,vec2(.49,.78)) + t*.91 + sin(long_a)*.73;
	float aslope = cos(long_a)*.014*fade + cos(short_a)*.016*fade;
	float bslope = cos(long_b)*.013*fade + cos(short_b)*.013*fade;
	vec3 n = normalize(NORMAL + mat3(VIEW_MATRIX)*vec3(aslope,0.0,bslope));
	float horizon = pow(clamp(1.0 - abs(dot(n,normalize(VIEW))),0.0,1.0),4.6);
	float color_break = 1.0 + (broad_shift*cross_shift)*.035;
	float tiny = .5+.5*sin(short_a+short_b);
	ALBEDO = mix(deep_water.rgb*color_break, grey_sky.rgb, .09+.71*horizon);
	NORMAL = n;
	ROUGHNESS = .36 - .12*horizon + tiny*.09*fade;
	SPECULAR = .29;
	EMISSION = grey_sky.rgb*(.015 + .14*horizon);
}
