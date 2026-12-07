shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Satin mahogany for contact and portal inlays only. The stock runs along
// the long dimension of the fitted piece, regardless of building rotation.
varying vec3 mill_pos;
varying flat float mill_seed;
varying flat float upright_stock;

float pore_hash(vec2 p) {
	p = fract(p*vec2(.1031,.11369));
	p += dot(p,p.yx+19.19);
	return fract(p.x*p.y);
}
float fiber_field(vec2 p) {
	vec2 a = floor(p);
	vec2 f = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(pore_hash(a),pore_hash(a+vec2(1.0,0.0)),f.x),
		mix(pore_hash(a+vec2(0.0,1.0)),pore_hash(a+vec2(1.0)),f.x),f.y);
}

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	mill_pos = VERTEX*size;
	mill_seed = pore_hash(floor(MODEL_MATRIX[3].xz*11.0));
	upright_stock = step(size.x,size.y);
}

void fragment() {
	// Mill-space meter units: long interlocked ribbons, slight cross grain,
	// with close vessel pores filtered away before they could shimmer.
	float run = mix(mill_pos.x,mill_pos.y,upright_stock);
	float across = mix(mill_pos.y,mill_pos.x,upright_stock);
	vec2 stock = vec2(across+.63*mill_pos.z+mill_seed*.216,run+mill_seed*4.0);
	vec2 footprint=fwidth(stock);
	float broad_weight=1.0-smoothstep(.23,1.15,length(footprint*vec2(24.0,1.18)));
	float broad = mix(.5,fiber_field(stock*vec2(24.0,1.18)),broad_weight);
	float twist_weight=1.0-smoothstep(.23,1.15,length(footprint*vec2(9.5,.58)));
	float twist = mix(.5,fiber_field(stock*vec2(9.5,.58)+vec2(5.1,19.4)),twist_weight);
	float fiber_axis = stock.x*158.0+(broad-.5)*.84+(twist-.5)*1.21;
	float fibers = sin(fiber_axis*6.2831853);
	float width = max(fwidth(fiber_axis),footprint.x*158.0);
	float close_detail = 1.0-smoothstep(.17,1.05,width);
	float ribbon = smoothstep(.23,.78,broad*.66+twist*.34);
	vec3 heart = mix(vec3(.126,.038,.024),vec3(.292,.104,.060),ribbon);
	float feather = .964+fibers*.115*close_detail;
	ALBEDO = heart*feather;
	METALLIC = 0.0;
	ROUGHNESS = .47 + (1.0-ribbon)*.095;
	SPECULAR = .30;
}
