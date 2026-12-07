shader_type spatial;
render_mode diffuse_burley;

// A close view of a small physical model, not a distant view of 10 km of
// ground. Use the live Basin atlas slots at display scale; world-space
// coordinates still decide which province the grain belongs to.
#include "res://shaders/surface_library.gdshaderinc"

uniform int region_surface_ids[12];
uniform int dry_sand_id = -1;
uniform int wet_sand_id = -1;
uniform float basin_span = 10175.0;
uniform vec2 basin_min = vec2(-5087.5,0.0);
uniform float water_level = -3.2;
uniform float texture_influence : hint_range(0.0,1.0) = .86;
uniform float slope_transition : hint_range(.01,.15) = .055;
uniform float relief_shading : hint_range(0.0,1.0) = .60;
uniform float contour_detail : hint_range(0.0,1.0) = .16;
uniform float contour_interval : hint_range(10.0,200.0) = 80.0;
uniform float water_detail : hint_range(0.0,1.0) = .12;

// Integrated coverage of a periodic, centered survey contour.
// The primitive is continuous across negative and positive elevation cycles.
float contour_integral(float coord, float half_width) {
	float shifted = coord+half_width;
	return floor(shifted)*(2.0*half_width)+min(fract(shifted),2.0*half_width);
}

void fragment() {
	vec2 map_at = basin_min + vec2(UV.x,1.0-UV.y)*basin_span;
	vec3 survey = vec3(map_at.x,UV2.x,-map_at.y);
	vec3 survey_cross = cross(dFdx(survey),dFdy(survey));
	// Orient the normal upward without discarding its signed horizontal components.
	// Opposite hillsides must respond differently to the same survey light.
	vec3 survey_normal = length(survey_cross)>0.000001 ? normalize(survey_cross) : vec3(0.0,1.0,0.0);
	if (survey_normal.y<0.0) { survey_normal = -survey_normal; }
	float slope = clamp(1.0-survey_normal.y,0.0,1.0);
	float province_at = map_at.y+sin(map_at.x*.0022)*240.0;
	int region = province_at>8500.0 ? 5 : (province_at>6500.0 ? 4 : (province_at>4240.0 ? 3 : (province_at>2290.0 ? 2 : (province_at>600.0 ? 1 : 0))));
	float edge = min(min(abs(province_at-600.0),abs(province_at-2290.0)),
		min(abs(province_at-4240.0),min(abs(province_at-6500.0),abs(province_at-8500.0))));
	// Let the live biome color carry the transition where the atlas slot
	// changes, as the outdoor ground shader does.
	float region_cover = smoothstep(0.0,150.0,edge);
	// Fade the categorical flat/rock slot boundary through the surveyed
	// pigment, instead of introducing a hard stripe on the miniature.
	float slope_cover = smoothstep(0.0,slope_transition,abs(slope-.19));
	int slot = region_surface_ids[region*2 + (slope>.19 ? 1 : 0)];

	// Keep the marine tint and still waterline readable. On broad flats
	// at the real wet sediment mask, select the same sand as the Basin.
	float water = smoothstep(.12,.83,1.0-COLOR.a);
	float bank = smoothstep(.28,.62,UV2.y)*(1.0-smoothstep(.10,.26,slope));
	float shore_blend = dry_sand_id>=0 && wet_sand_id>=0
		? smoothstep(.30,.70,bank) : 0.0;
	float shore_height = UV2.x-water_level;
	// 10 repeat periods over the table, not thousands of world metres.
	// An irregular offset breaks long tile lines; atlas guard/mips fade
	// subpixel grain as the viewer backs away or looks across the slope.
	vec2 flow = mat2(vec2(.922,.387),vec2(-.387,.922))*UV;
	vec2 swatch_uv = flow*10.0 + vec2(sin(UV.y*21.0)*.23,sin(UV.x*17.0)*.26);
	vec2 du = dFdx(swatch_uv);
	vec2 dv = dFdy(swatch_uv);
	SurfaceFinish finish = surface_book_sample(water<.999 && shore_blend<.999 ? slot : -1,swatch_uv,du,dv);
	float land_weight = finish.coverage*region_cover*slope_cover*(1.0-shore_blend);
	float shore_weight = 0.0;
	if (shore_blend>.001 && water<.999) {
		float damp = 1.0-smoothstep(.24,.66,shore_height);
		SurfaceFinish sand = surface_book_sample(damp>.999 ? wet_sand_id : dry_sand_id,swatch_uv,du,dv);
		if (damp>.001 && damp<.999) {
			SurfaceFinish wet = surface_book_sample(wet_sand_id,swatch_uv,du,dv);
			sand.tint = mix(sand.tint,wet.tint,damp);
			sand.orm = mix(sand.orm,wet.orm,damp);
			sand.normal_xy = mix(sand.normal_xy,wet.normal_xy,damp);
			sand.coverage = mix(sand.coverage,wet.coverage,damp);
		}
		shore_weight = sand.coverage*shore_blend;
		float blend = shore_weight/max(land_weight+shore_weight,.0001);
		finish.tint = mix(finish.tint,sand.tint,blend);
		finish.orm = mix(finish.orm,sand.orm,blend);
		finish.normal_xy = mix(finish.normal_xy,sand.normal_xy,blend);
	}
	float cover = (land_weight+shore_weight)*texture_influence*(1.0-water);
	vec3 base = COLOR.rgb;
	vec3 grained = surface_book_tint(base,finish.tint,.82);
	// The color field identifies the biomes; actual albedo has enough
	// weight for the different rock, silt and snow grains to read.
	grained = mix(grained,finish.tint*.83,.54);
	// Broad relief shading uses the actual survey derivative, rather than
	// artificial lines or additional geometry. Keep water and legend ink
	// separate, and retain the province color across the slope transition.
	float ridge = smoothstep(.12,.64,slope);
	float hillside = clamp(dot(survey_normal.xz,normalize(vec2(-.72,.49))),-1.0,1.0);
	float shade = 1.0+relief_shading*(1.0-water)*(-.12*ridge+.19*hillside);
	// Thin, subdued survey contours only on land, using the true bed elevation.
	// Suppress the entire pattern when contours fall below the pixel footprint.
	float contour_coord = UV2.x/contour_interval;
	float contour_px = max(fwidth(contour_coord),.0001);
	// Center the calculation in a single cycle to avoid subtracting large
	// elevation-dependent values. Integrating coverage retains thin ink.
	float contour_center = fract(contour_coord+.5)-.5;
	float contour_coverage = clamp((contour_integral(contour_center+contour_px*.5,.012)
		-contour_integral(contour_center-contour_px*.5,.012))/contour_px,0.0,1.0);
	float contour = contour_coverage*(1.0-smoothstep(.05,.23,contour_px))
		*smoothstep(.025,.18,slope)*(1.0-water);
	// Use bed depth for a gentle shelf transition within the existing level lake.
	float shelf = (1.0-smoothstep(0.0,18.0,max(0.0,water_level-UV2.x)))*water;
	vec3 shaded = mix(base,grained,cover)*shade*(1.0-contour*contour_detail);
	ALBEDO = mix(shaded,shaded*vec3(1.10,1.16,1.10),shelf*water_detail);
	ROUGHNESS = mix(mix(.83,.44+.12*shelf,water),finish.orm.g,cover*.60);
	AO = mix(1.0,finish.orm.r,cover*.44);
	SPECULAR = mix(.22,.32,water);
	NORMAL = surface_book_projected_normal(NORMAL,VIEW_MATRIX,true,false,finish.normal_xy,cover*.24);
}
