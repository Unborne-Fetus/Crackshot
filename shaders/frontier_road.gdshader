shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/world_material_cohesion.gdshaderinc"

// Physical UVs: signed metres from the centre and chainage in metres.
// One cast mineral surface shared by exposed routes, bores and settlements.
uniform vec4 deck : source_color = vec4(0.34, 0.265, 0.385, 1.0);
uniform vec4 shoulder : source_color = vec4(0.42, 0.287, 0.312, 1.0);
uniform vec4 edge_inlay : source_color = vec4(0.455, 0.76, 0.72, 1.0);
uniform vec4 throat_inlay : source_color = vec4(0.33, 0.57, 0.64, 1.0);
uniform float shoulder_start = 4.32;
uniform float road_half_width = 5.15;
uniform float beacon_period = 10.0;
uniform float pavement_character : hint_range(0.0,1.0) = 1.0;
uniform float guide_strength : hint_range(0.0,1.0) = 1.0;
uniform float shoulder_detail : hint_range(0.0,1.0) = .65;
uniform float promenade_aggregate : hint_range(0.0,1.0) = 1.0;
varying vec2 world_xz;

uniform int surface_material_id = -1;
uniform float surface_material_mix : hint_range(0.0, 1.0) = .84;
uniform float surface_material_scale : hint_range(.015, 16.0) = .80;
uniform int surface_shoulder_material_id = -1;

#include "res://shaders/world_surface_wear.gdshaderinc"
#include "res://shaders/surface_library.gdshaderinc"

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float fleck(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract(p.x * p.y);
}

float wear(vec2 p) {
	vec2 i = floor(p);
	vec2 u = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(fleck(i),fleck(i+vec2(1.0,0.0)),u.x),
		mix(fleck(i+vec2(0.0,1.0)),fleck(i+vec2(1.0,1.0)),u.x),u.y);
}

// Survey studs are short material inserts, paired across the shoulders.
// Both axes fade before approaching the pixel frequency; no thin stripe
// stretches down the route or across the middle of a junction.
float bevel_mask(float distance, float width, float footprint) {
	return (1.0-smoothstep(width-footprint,width+footprint,distance))
		*(1.0-smoothstep(width*.65,width*1.9,footprint));
}

void fragment() {
	float section = abs(UV.x);
	float feather = max(fwidth(UV.x), 0.003);
	float downroad = max(fwidth(UV.y), 0.005);
	float meridian_finish = 1.0 - clamp(COLOR.a, 0.0, 1.0);
	float divided = 1.0 - clamp(COLOR.g, 0.0, 1.0);
	// Sintered, laminar slate gives way to compressed ash. Keep the tone shift wide
	// enough to read like material, rather than a second painted border.
	// Local aggregate spill makes the shoulder transition less ruler-straight.
	// Keep it within the existing shoulder and preserve junction suppression.
	float shoulder_lod = 1.0-smoothstep(.13,.65,length(fwidth(world_xz*.58)));
	float shoulder_noise = (wear(world_xz*.58+vec2(7.1,19.0))-.5)*.24*shoulder_detail*shoulder_lod;
	float verge = divided * smoothstep(shoulder_start - 0.55 + shoulder_noise, road_half_width - 0.07, section);
	float wash = wear(world_xz * .080 + vec2(18.7,22.1)) - 0.5;
	float bedding = wear(world_xz * .32 + vec2(8.3,-6.7)) - 0.5;
	vec2 pebble_grid = world_xz * 22.0;
	float grain_cover = 1.0 - smoothstep(0.14,0.74,length(fwidth(pebble_grid)));
	float grains = (fleck(floor(pebble_grid)) - 0.5) * grain_cover;
	// A continuous, filtered mineral bed and irregular patches of
	// weathered slate break up the broad flat color without changing UVs.
	float surface_depth = 1.0-smoothstep(35.0,100.0,length(VERTEX));
	float character = pavement_character * surface_depth;
	float patch = smoothstep(-.12,.20,wash);
	float ravel = smoothstep(.02,.35,bedding);
	float exposed = character * (patch*.12 + ravel*.085);
	float grain_detail = grains * character * .15;
	float age = surface_wear(clamp(.5 + wash*.50 + bedding*.50,0.0,1.0), .91);
	// Angular growth cells, not a grid of rectangles. Running the phase
	// from world coordinates hides first/last vertices on every road piece.
	vec2 tilespace = vec2(dot(world_xz,vec2(.29,.14)),dot(world_xz,vec2(-.12,.26)));
	vec2 bed_warp = vec2(wash,bedding)*.54;
	vec2 hex = vec2(1.0,1.7320508);
	vec2 skew = tilespace+bed_warp;
	vec2 cell_a = mod(skew,hex)-hex*.5;
	vec2 cell_b = mod(skew-hex*.5,hex)-hex*.5;
	vec2 cell = dot(cell_a,cell_a)<dot(cell_b,cell_b) ? cell_a : cell_b;
	vec2 abs_cell = abs(cell);
	float seam_pos = max(abs_cell.x,dot(abs_cell,vec2(.5,.8660254)));
	float seam_rate = max(length(fwidth(skew)),.005);
	float join = smoothstep(.465,.49,seam_pos)*(1.0-smoothstep(.06,.27,seam_rate));
	float shard = fleck(floor((skew-cell)*vec2(3.0,2.1)+.5))-.5;
	float shard_lod = 1.0-smoothstep(.1,.7,seam_rate);
	float tone = .99+wash*.15+bedding*.10+grain_detail+shard*.17*shard_lod;
	vec3 strata = mix(vec3(.80,.962,1.185),vec3(1.20,.94,.81),smoothstep(-.28,.28,wash+bedding*.40));
	vec3 base = mix(deck.rgb*strata,shoulder.rgb,verge)*tone;
	base *= mix(vec3(1.0),vec3(.69,.72,.79),join*pavement_character*(1.0-verge*.74)*(1.0-meridian_finish*promenade_aggregate));
	base = mix(base,base*vec3(1.24,1.20,1.12),age*(.35+verge*.28));
	base *= 1.0+pavement_character*surface_depth*(wash*.26+bedding*.18+grain_detail);

	vec2 slate_uv = world_xz * surface_material_scale;
	vec2 slate_dx = dFdx(slate_uv);
	vec2 slate_dy = dFdy(slate_uv);
	float slate_visibility = ((1.0-smoothstep(52.0,140.0,length(VERTEX)))) * surface_material_mix;
	int road_id = (surface_shoulder_material_id >= 0 && verge >= .92) ? surface_shoulder_material_id : surface_material_id;
	SurfaceFinish slate = surface_book_sample(slate_visibility > .001 ? road_id : -1,
		slate_uv,slate_dx,slate_dy);
	float cover = slate.coverage*slate_visibility;
	if (surface_shoulder_material_id >= 0 && slate_visibility > .001 && verge > .30 && verge < .92) {
		SurfaceFinish grit = surface_book_sample(surface_shoulder_material_id,slate_uv,slate_dx,slate_dy);
		float shoulder_weight = smoothstep(.30,.92,verge);
		slate.tint = mix(slate.tint,grit.tint,shoulder_weight);
		slate.orm = mix(slate.orm,grit.orm,shoulder_weight);
		slate.normal_xy = mix(slate.normal_xy,grit.normal_xy,shoulder_weight);
		cover = mix(cover,grit.coverage*slate_visibility,shoulder_weight);
	}
	base = surface_book_tint(base,slate.tint,cover);
	base = mix(base,base*vec3(1.17,1.13,1.08),exposed*(.65+verge*.35));
	// The Meridian walk is charcoal aggregate, not luminous wayfinding.
	// Keep the same slate normal/roughness atlas and world-space grain.
	vec2 grain_space = world_xz * 5.6;
	float grain_lod = 1.0-smoothstep(.24,.82,length(fwidth(grain_space)));
	float cluster = wear(world_xz * 1.48 + vec2(7.3,18.6));
	float aggregate_chip = smoothstep(.51,.76,wear(grain_space + vec2(18.7,3.1)))*grain_lod;
	float graphite = dot(base,vec3(.2126,.7152,.0722));
	float stone_tone = .78 + (cluster-.5)*.25 + grain_detail*2.3 + aggregate_chip*.27;
	float aggregate = clamp(graphite*mix(.82+grain_detail*2.0+bedding*.18,stone_tone,promenade_aggregate),0.0,1.0);
	base = mix(base,aggregate*vec3(.98,1.0,1.025),meridian_finish);

	// Offset the left and right studs: no centerline and no dual painted
	// shoulders. Neutral junction vertex weights still suppress guides.
	float phase = UV.y + (UV.x<0.0 ? 0.0 : beacon_period*.5);
	float station = abs(mod(phase + beacon_period*.5,beacon_period)-beacon_period*.5);
	float pin = bevel_mask(station,.61,downroad);
	float rib_at = abs(section-(3.57+station*.31));
	float rib = pin*bevel_mask(rib_at,.15,feather);
	float stud = bevel_mask(station,.21,downroad)*bevel_mask(abs(section-3.18),.22,feather);
	float street = clamp(COLOR.r,0.0,1.0);
	float guide = clamp(rib+stud*.9,0.0,1.0)*divided*street*guide_strength*(1.0-meridian_finish);
	// City crossing meshes retain a muted mineral threshold rather than
	// an opaque white crosswalk. Never overlay a junction's shoulder.
	float throat = clamp(COLOR.b,0.0,1.0)*.49;
	vec2 roadside = field_sediment(world_xz);
	float drift_edge = smoothstep(shoulder_start-.94+(roadside.y-.50)*.88,road_half_width-.07,section)
		* divided*(1.0-meridian_finish);
	float fall_in = drift_edge*(.50+.50*roadside.y)*(1.-max(guide,throat));
	// Dirt on the outer lip is tied to the same pigment as the ground,
	// not a separate road-colored strip. Keep the original marking blend.
	base = field_mineral_coat(base,roadside,fall_in,.93);
	// Lower the sharp plum cast of exposed road slabs, particularly
	// where their colored aggregate gives way to mineral shoulders.
	float outdoors = (1.0-meridian_finish)*crackshot_field_cohesion;
	float value = dot(base,vec3(.2126,.7152,.0722));
	vec3 slate_cast = mix(vec3(.87,.99,1.075),vec3(1.065,1.02,.92),roadside.x);
	base = mix(base,value*slate_cast,outdoors*(.44+fall_in*.29));
	vec3 gravel = mix(vec3(.32,.37,.37),vec3(.43,.365,.282),smoothstep(.23,.78,roadside.x));
	gravel *= .76+.34*roadside.y+.19*ravel+.14*grain_cover*grains;
	base = mix(base,gravel,outdoors*fall_in*.49);
	base *= 1.0 + fall_in*(roadside.y-.43)*.22*crackshot_field_cohesion;
	ALBEDO = mix(base,edge_inlay.rgb,guide*.80);
	ALBEDO = mix(ALBEDO,throat_inlay.rgb,throat);
	float under_inlay = 1.0-max(guide,throat);
	ROUGHNESS = clamp(mix(mix(.81,.96,verge),min(1.0,slate.orm.g + age*.06),cover*under_inlay*.67)
		+ (exposed*.10 + join*.11*pavement_character)*under_inlay,.55,1.0);
	// Distant pavement keeps the actual authored longitudinal slope, not
	// the varying fine/coarse triangle facets under it. Up close the
	// original geometric surface, rims, and mineral relief stay intact.
	float grade_distance = smoothstep(130.0,340.0,length(VERTEX));
	if (grade_distance > .001 && UV2.x > .10 && UV2.y > .10) {
		vec2 grade_xz = UV2 * 2.0 - 1.0;
		vec3 grade_up = vec3(grade_xz.x,sqrt(max(.0,1.0-dot(grade_xz,grade_xz))),grade_xz.y);
		vec3 view_normal = (VIEW_MATRIX*vec4(grade_up,0.0)).xyz;
		NORMAL = normalize(mix(NORMAL,view_normal,grade_distance));
	}
	if (cover > .001) {
		AO = mix(1.0,slate.orm.r,cover*.35);
		NORMAL = surface_book_projected_normal(NORMAL,VIEW_MATRIX,true,false,slate.normal_xy,cover*under_inlay*.22);
	}
	ROUGHNESS = mix(ROUGHNESS,max(.96,ROUGHNESS),fall_in*.51*crackshot_field_cohesion);
	METALLIC = 0.015;
	SPECULAR = 0.17;
	EMISSION = ALBEDO*.017 + edge_inlay.rgb*guide*.095 + throat_inlay.rgb*throat*.054;
}
