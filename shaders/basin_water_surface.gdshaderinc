// Mineral shallows reflect the Ashfall sky without a screen copy or
// a separate depth pass. All water tiles sample this same moving field.
#ifdef BASIN_OFFSHORE_BLEND
uniform vec4 offshore_bounds;
#endif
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
	float swell = cos(long_a);
	float aslope = swell*.014*fade + cos(short_a)*.016*fade;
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

	// Western shoals: draw one continuous mineral shelf on both the coast
	// tiles and the existing offshore plane. Air and inland pools retain
	// their original look. This is a broad shoal bed and wave crests, not a
	// false razor edge claiming to follow the exact terrain intersection.
	// World x of the shoreline is about -5000 m, and world z is
	// NORTH(-191.5 m) minus the shelf's north/south map offset.
	if (p.x > -5550.0 && p.x < -4890.0 && p.y > -1641.5 && p.y < -191.5) {
		float coast = smoothstep(-1641.5,-1300.0,p.y) * (1.0-smoothstep(-375.5,-191.5,p.y));
		coast *= 1.0-smoothstep(-4950.0,-4890.0,p.x);
		float bend = broad_shift*21.0 + cross_shift*8.0;
		float distance_to_sand = -p.x-4990.0 + bend;
		float bank = (1.0-smoothstep(32.0,195.0,distance_to_sand))*coast;
		float outer = smoothstep(42.0,102.0,distance_to_sand)*(1.0-smoothstep(135.0,260.0,distance_to_sand))*coast;
		vec3 minerals = mix(vec3(.24,.51,.51),vec3(.57,.71,.61),bank*.65);
		ALBEDO = mix(ALBEDO,minerals,bank*.72*(1.0-horizon*.61));
		ALBEDO = mix(ALBEDO,vec3(.11,.28,.36),outer*.43*(1.0-horizon*.48));
		// Already moving wave phase drives broad near-shore crests. Their
		// envelope softens with the pixel footprint at the horizon.
		float crest = smoothstep(.64,.94,swell)*bank*fade;
		ALBEDO = mix(ALBEDO,vec3(.61,.76,.72),crest*.27);
		ROUGHNESS = mix(ROUGHNESS,.32,bank*.29+crest*.28);
	}

#ifdef BASIN_OFFSHORE_BLEND
	// Only the decorative offshore plane blends. The playable water
	// tiles keep their opaque lighting and depth behavior.
	float border = min(p.x-offshore_bounds.x,min(p.y-offshore_bounds.z,offshore_bounds.w-p.y));
	vec4 far_point = INV_PROJECTION_MATRIX*vec4(0.0,0.0,CLIP_SPACE_FAR,1.0);
	float far_m = abs(far_point.z)/max(abs(far_point.w),.000001);
	float distance_fade = smoothstep(.65,.94,-VERTEX.z/max(far_m,300.0));
	float border_fade = 1.0-smoothstep(0.0,360.0,border);
	float shore_fade = smoothstep(280.0,520.0,offshore_bounds.y-p.x);
	vec3 ray_world = mat3(INV_VIEW_MATRIX)*normalize(VERTEX);
	float horizon_fade = 1.0-smoothstep(.0025,.030,abs(ray_world.y));
	ALPHA = 1.0-max(max(distance_fade,border_fade),horizon_fade)*shore_fade;
#endif

}
