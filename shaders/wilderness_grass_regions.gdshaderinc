float wildgrass_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract(p.x * p.y);
}

float wildgrass_field(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f*f*f*(f*(f*6.0-15.0)+10.0);
	return mix(mix(wildgrass_hash(i),wildgrass_hash(i+vec2(1.0,0.0)),u.x),
		mix(wildgrass_hash(i+vec2(0.0,1.0)),wildgrass_hash(i+1.0),u.x),u.y);
}


vec2 wilderness_grass_plane(vec2 p) {
	return mat2(vec2(.922,.387),vec2(-.387,.922))*p;
}

// Canopy imprint is nonnegative: using zero gives a conservative
// subset in the blade shader, where the terrain's UV isn't available.
float wilderness_grass_region(vec2 terrain, float patch, float bowls, float deposit, float steep, float shade) {
	float edge = wildgrass_field(terrain*.51+vec2(-1.9,5.1))-.5;
	float score = patch*.64 + bowls*.27 + shade*.24 + deposit*.12 - steep*.29 + edge*.064;
	return smoothstep(.473,.596,score)*(1.0-steep*.93);
}

// Dry windblown sand occupies sheltered flats; continuous bedrock is
// exposed on slopes. Turf uses the same subtraction in its blade shader.
vec2 wilderness_sand_and_bedrock(vec2 terrain, float altitude, float steep, float deposit, float bowls) {
	float outcrop = wildgrass_field(terrain*.064+vec2(8.1,-3.7));
	float stone = smoothstep(.23,.75,steep*.73 + outcrop*.30);
	float drift = wildgrass_field(terrain*vec2(.038,.061)+vec2(-15.4,3.9)+deposit*.63);
	float hollow = 1.0-smoothstep(44.0,145.0,altitude);
	float score=drift*.70+deposit*.20+(1.0-bowls)*.13-steep*.27;
	float sand=smoothstep(.537,.693,score)*hollow*(1.0-stone);
	return vec2(sand,stone);
}

// Follow the authored six habitats. Nearby clumps vary with soil and
// exposure, not random RGB confetti. These are linear pigment swatches.
vec3 wilderness_grass_pigment(vec2 p) {
	float province=-191.5-p.y+sin(p.x*.0022)*240.0;
	vec3 hue=vec3(.275,.302,.078); // olive and straw under amber trees
	hue=mix(hue,vec3(.245,.176,.317),smoothstep(508.0,692.0,province)); // violet sedge
	hue=mix(hue,vec3(.078,.277,.216),smoothstep(2175.0,2405.0,province)); // brine-green reed
	hue=mix(hue,vec3(.206,.262,.114),smoothstep(4130.0,4350.0,province)); // wine grove moss
	hue=mix(hue,vec3(.351,.217,.074),smoothstep(6390.0,6610.0,province)); // copper dry grass
	hue=mix(hue,vec3(.109,.227,.307),smoothstep(8390.0,8610.0,province)); // ice-blue spindle
	float mixture=wildgrass_field(p*.081+vec2(11.5,3.8));
	vec3 toasted=mix(vec3(.120,.154,.098),vec3(.313,.261,.126),smoothstep(.32,.82,mixture));
	return mix(hue,toasted,.12+.25*smoothstep(.53,.89,mixture));
}
