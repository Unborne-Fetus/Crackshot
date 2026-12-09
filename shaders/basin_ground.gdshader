shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Two small, mipmapped, linear data scans: diffuse value, relief, mineral.
// This uses world-space coordinates across all terrain LOD and bore pieces.
// Surface character should come from porous stone and soft ash beds, not
// directional noise, hard zoning, or a repeating altitude stripe.
uniform sampler2D stone_albedo : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ash_albedo : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float crackshot_basin_motion_seconds;
uniform float rain_wetness : hint_range(0.0,1.0) = 0.0;
uniform float wet_optics_time = -1.0;
uniform float wet_optics_strength : hint_range(0.0,1.0) = 1.0;
varying vec3 ground_pos;
varying vec3 ground_normal;
varying float rain_hollow;

uniform int surface_material_id = -1;
uniform float surface_material_mix : hint_range(0.0, 1.0) = .75;
uniform float surface_material_scale : hint_range(.015, 16.0) = .43;
uniform int surface_ash_material_id = -1;
uniform int surface_dry_sand_id = -1;
uniform int surface_wet_sand_id = -1;
uniform bool use_region_surfaces = false;
uniform float uplift_weathering : hint_range(0.0,1.0) = 1.0;
uniform float north_peak_crust : hint_range(0.0,1.0) = 1.0;
uniform float escarpment_strata : hint_range(0.0,1.0) = 1.0;
uniform float lowland_mineral_color : hint_range(0.0,1.0) = 1.0;
uniform float horizon_province_color : hint_range(0.0,1.0) = 1.0;
uniform float upland_province_color : hint_range(0.0,1.0) = 1.0;
uniform float surface_variation : hint_range(0.0,1.0) = 1.0;
uniform int region_surface_ids[12];

#include "res://shaders/world_surface_wear.gdshaderinc"
#include "res://shaders/surface_library.gdshaderinc"
#include "res://shaders/basin_ripple_field.gdshaderinc"

float hash_cell(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract(p.x * p.y);
}

float field(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f*f*f*(f*(f*6.0-15.0)+10.0);
	return mix(mix(hash_cell(i),hash_cell(i+vec2(1.0,0.0)),u.x),
		mix(hash_cell(i+vec2(0.0,1.0)),hash_cell(i+1.0),u.x),u.y);
}

vec2 turn_tile(vec2 p) {
	return mat2(vec2(0.922,0.387),vec2(-0.387,0.922))*p;
}

// Two evaporite shelves in the Chitin Reef, aligned to the long axes
// of the authored brine basins. Units in the same surface world coordinates.
// Shelves are not painted onto the rest of the open world or road meshes.
vec2 brine_stratum(vec2 pos, float deposit, float bowls, float mill, float slope) {
	// OpenWorld.BASINS[2,4], with world z = NORTH - map y.
	vec2 shelf_at = pos.x > 0.0 ? vec2(930.0,-3541.5) : vec2(-1900.0,-4051.5);
	vec2 stretch = pos.x > 0.0 ? vec2(428.0,730.0) : vec2(530.0,740.0);
	vec2 q = (pos-shelf_at) / stretch;
	float radius_sq = dot(q,q);
	if (radius_sq > 1.95 || radius_sq < .34) {
		return vec2(0.0);
	}
	float radius = sqrt(radius_sq);
	float lower_shelf = smoothstep(.60,.79,radius);
	float wedge = 1.0-smoothstep(1.11,1.39,radius);
	float patches = smoothstep(.27,.68,bowls*.58+deposit*.34+mill*.08);
	// Wash lines bend with the shore, while wind and rock cut gaps in them.
	// Their world widths run over metres, not pixels.
	float phase = radius*44.0 + (deposit-.5)*1.36 + (bowls-.5)*.58
		+ q.x*q.y*4.8 + q.y*q.y*2.4;
	float edge = sin(phase);
	float gully = 1.0-smoothstep(.06,.27,slope);
	float shelf = lower_shelf*wedge*gully;
	// A raised-looking chalk rind follows the higher banks. Inset wash
	// lines stay faint; darker, oxidized margins break the wide patches.
	float rind = smoothstep(.56,.88,edge);
	float crust = shelf*patches*(smoothstep(-.60,.16,edge)*.61+rind*.39);
	float dark = shelf*patches*smoothstep(.10,.52,-edge);
	return vec2(crust,dark);
}

// Western Prism Basin: an old dry wash crossing the open road between
// the relay country and the coast. It is one coherent basin-scale deposit,
// not a texture tile or a prop strip: clay bottom, pale silt fan, and tuff
// benches share the terrain's normal and world coordinates at every LOD.
vec3 prism_wash(vec3 pos, float broad, float fine, float slope) {
	if (pos.x < -3480.0 || pos.x > -1175.0 || pos.z < -1500.0 || pos.z > -630.0) {
		return vec3(1.0);
	}
	float reach = smoothstep(-3480.0,-2870.0,pos.x)*(1.0-smoothstep(-1500.0,-1175.0,pos.x));
	reach *= smoothstep(-1500.0,-1395.0,pos.z)*(1.0-smoothstep(-760.0,-630.0,pos.z));
	float drainage = pos.z + 1053.0 - .172*(pos.x + 1990.0);
	float sweep = 79.0*sin((pos.x+2050.0)*.0043) + 34.0*sin((pos.x+1260.0)*.0087);
	float channel = drainage - sweep + (broad-.5)*19.0+(fine-.5)*4.0;
	float span = 80.0 + 24.0*sin((pos.x+2675.0)*.0048);
	float bank = abs(channel)/span;
	float dry = smoothstep(-1.4,6.0,pos.y);
	float low = 1.0-smoothstep(22.0,54.0,pos.y);
	float upland = 1.0-smoothstep(.16,.61,slope);
	float taper = (1.0-smoothstep(2.1,3.42,bank))*reach*dry;
	float iron = (1.0-smoothstep(.53,1.07,bank))*low*upland;
	float chalk = smoothstep(.64,1.24,bank)*(1.0-smoothstep(1.62,2.24,bank))*mix(.65,1.0,low);
	// Broad banks and a single split bed drift diagonally across the local
	// relief. Keep the edges several metres wide so neither boundaries
	// nor grain crawl under motion even at the coarse terrain horizon.
	float section = pos.y - drainage*.079 + (fine-.5)*2.9 + (broad-.5)*5.2;
	float lower = smoothstep(15.0,21.0,section)*(1.0-smoothstep(29.5,37.0,section));
	float upper = smoothstep(38.0,54.0,section)*(1.0-smoothstep(76.0,101.0,section));
	// One porous pale bed rides on the bank as the low wash runs past.
	// Break it on the steeper scars, and use two soft edges, not striping.
	float bench = smoothstep(19.0,23.5,section)*(1.0-smoothstep(26.5,32.0,section));
	bench *= smoothstep(.61,1.52,bank)*upland*mix(.64,1.0,broad);
	vec3 bed = mix(vec3(1.075,.94,1.035),vec3(.56,.54,.82),iron*.89);
	bed = mix(bed,vec3(1.22,1.29,1.15),chalk*.78);
	bed = mix(bed,vec3(.78,.65,.84),lower*smoothstep(.95,2.55,bank)*.73);
	bed = mix(bed,vec3(1.13,1.015,.84),upper*.57);
	bed = mix(bed,vec3(1.33,1.23,.996),bench*.66);
	return mix(vec3(1.0),bed,taper);
}

// Dry distant soil keeps each province’s character after its near scan
// fades. These are luma-neutral color biases, not a light or a texture.
vec3 province_pigment(float zone) {
	vec3 pigment = vec3(.22,.11,-.31); // Hollow: yellow ochre
	pigment = mix(pigment,vec3(.36,-.095,.105),smoothstep(415.0,785.0,zone)); // Prism: dusty rose
	pigment = mix(pigment,vec3(-.31,.10,.17),smoothstep(2105.0,2475.0,zone)); // Reef: blue-green
	pigment = mix(pigment,vec3(.12,-.15,.34),smoothstep(4055.0,4425.0,zone)); // Aubergine: mauve
	pigment = mix(pigment,vec3(.44,-.10,-.22),smoothstep(6315.0,6685.0,zone)); // Blistered Sea: rust
	return mix(pigment,vec3(-.14,-.025,.38),smoothstep(8315.0,8685.0,zone)); // Halo: slate blue
}

// The same regional palette continues into exposed parent rock. Ground
// weight follows elevation, slope and moisture instead of camera distance.
float ridge_province_weight(float elevation, float incline, float water, float bed) {
	float high = smoothstep(112.0,187.0,elevation);
	float face = smoothstep(.085,.39,incline);
	float exposed_dry = 1.0-smoothstep(.025,.18,water);
	return high*face*exposed_dry*mix(.43,1.0,bed);
}

void vertex() {
	ground_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	ground_normal = MODEL_NORMAL_MATRIX * NORMAL;
	rain_hollow = UV2.y < -7.0 ? UV2.x : 0.0;
}

void fragment() {
	vec3 axis = abs(normalize(ground_normal));
	// Continuous, shallow triplanar weights. The three projections use the
	// same scale, so carving a wall deeper cannot smear pixels across it.
	vec3 weights = axis * axis;
	weights /= max(dot(weights,vec3(1.0)),0.001);
	vec2 terrain = turn_tile(ground_pos.xz);
	float deposit = field(terrain*0.0107+vec2(7.7,22.3));
	float bowls = field(terrain*0.038+vec2(-11.5,31.2)+deposit*0.93);
	float mill = field(terrain*0.113+vec2(57.2,-30.4));
	float blend = (1.0-axis.y)*0.46 + deposit*0.29 + bowls*0.20 + mill*0.12;
	float stone = smoothstep(0.26,0.70,blend);

	float depth_at = length(VERTEX);
	float near_detail = 1.0-smoothstep(19.0,82.0,depth_at);
	float wide_detail = 1.0-smoothstep(22.0,121.0,depth_at);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	float footprint_sq = max(dot(dx,dx),dot(dy,dy));
	// Magnification can resolve the same stone scan well beyond the normal
	// walking cutoff. Enable it only for narrow perspective views and only
	// where an actual screen pixel can resolve the world-space pattern.
	// The stock 1× view does not pay for distant material samples.
	float magnified = smoothstep(4.1,11.0,abs(PROJECTION_MATRIX[1][1]));
	float optical_footprint = 1.0-smoothstep(.058,.61,footprint_sq);
	float optical_range = smoothstep(46.0,110.0,depth_at)*(1.0-smoothstep(1580.0,2850.0,depth_at));
	float optical_stone = smoothstep(.10,.52,1.0-axis.y);
	float scan_detail = max(wide_detail,magnified*optical_footprint*optical_range*optical_stone*.78);
	// The planar soil scan only applies where it can remain legible. On
	// steep faces even lighter deposits use tri-planar stone.
	float ash_coverage = (1.0-stone)*smoothstep(0.56,0.87,axis.y);

	// Bend existing bed grain along a reconstructed shallow refracted
	// ray, not a screen image. Dry surfaces, distant faces and tunnels
	// contribute zero; silhouettes and actual geometry stay put.
	vec3 material_pos = ground_pos;
	float focusing = 0.0;
	float drop = -3.2-ground_pos.y;
	float shallow = smoothstep(.025,.16,drop)*(1.0-smoothstep(2.1,7.1,drop));
	float water_optics = shallow * COLOR.a * near_detail * wet_optics_strength;
	float ripple_pixels = footprint_sq;
	if (water_optics > .002) {
		vec3 camera_at = INV_VIEW_MATRIX[3].xyz;
		vec3 incident = normalize(ground_pos-camera_at);
		if (camera_at.y > -3.195 && incident.y < -.10) {
			vec2 interface_at = ground_pos.xz-incident.xz*drop/max(-incident.y,.16);
			float t = wet_optics_time < 0.0 ? crackshot_basin_motion_seconds : wet_optics_time;
			vec4 wave = basin_ripple_field(interface_at,t);
			vec3 ripple_normal = normalize(vec3(-wave.x*1.75,1.0,-wave.y*1.75));
			vec3 calm_ray = refract(incident,vec3(0.0,1.0,0.0),.7502);
			vec3 ripple_ray = refract(incident,ripple_normal,.7502);
			vec2 offset = (ripple_ray.xz/max(-ripple_ray.y,.18)
				-calm_ray.xz/max(-calm_ray.y,.18))*drop;
			material_pos.xz += clamp(offset,vec2(-.21),vec2(.21))*water_optics;
			float resolution = 1.0-smoothstep(.021,.53,ripple_pixels);
			float highlights = smoothstep(.62,.95,wave.z+wave.w*.075);
			focusing = highlights * .22 * water_optics * resolution;
		}
	}
	vec2 scan_at = turn_tile(material_pos.xz);
	vec2 rock_shift = vec2(bowls-.5,mill-.5)*0.26;
	vec2 sx = turn_tile(material_pos.zy*0.117)+vec2(.63,.17)+rock_shift;
	vec2 sy = scan_at*0.117+vec2(.08,.83)+rock_shift;
	vec2 sz = turn_tile(material_pos.xy*0.117)+vec2(.41,.29)+rock_shift;
	// One broad scan for settled ash; do not layer a second, much finer
	// copy over it. Let the larger field describe where dust has collected.
	vec2 ash_drift = vec2(mill-.5,bowls-.5)*.62;
	vec2 ash_uv = scan_at*.267+vec2(.11,.43)+ash_drift;
	// Explicit derivatives keep mip levels defined even when neighboring
	// pixels select different projections. Drop negligible normal axes with
	// a continuous blend, and skip fetches wherever the scan cannot resolve.
	// Bias toward a softer mip instead of bright pore colors flashing as
	// the camera or terrain LOD moves. Reuse the original texture taps.
	vec2 dx_p = dFdx(ground_pos.xz)*1.20;
	vec2 dy_p = dFdy(ground_pos.xz)*1.20;
	vec2 dx_v = dFdx(ground_pos.xy)*1.20;
	vec2 dy_v = dFdy(ground_pos.xy)*1.20;
	float relief_height = 0.0;
	vec3 material_scan = vec3(.52,.5,.5);
	if (scan_detail > 0.0) {
		vec3 tri = max(weights-vec3(.055),vec3(0.0));
		tri /= max(dot(tri,vec3(1.0)),.001);
		vec3 rock = vec3(0.0);
		if (tri.x > 0.0) {
			rock += textureGrad(stone_albedo,sx,turn_tile(vec2(dx_p.y,dx_v.y)*0.117),turn_tile(vec2(dy_p.y,dy_v.y)*0.117)).rgb * tri.x;
		}
		if (tri.y > 0.0) {
			rock += textureGrad(stone_albedo,sy,turn_tile(dx_p*0.117),turn_tile(dy_p*0.117)).rgb * tri.y;
		}
		if (tri.z > 0.0) {
			rock += textureGrad(stone_albedo,sz,turn_tile(dx_v*0.117),turn_tile(dy_v*0.117)).rgb * tri.z;
		}
		vec3 ash = rock;
		if (ash_coverage > 0.0) {
			vec2 da = turn_tile(dx_p*.267);
			vec2 db = turn_tile(dy_p*.267);
			ash = textureGrad(ash_albedo,ash_uv,da,db).rgb;
		}
		material_scan = mix(rock,ash,ash_coverage);
		relief_height = (material_scan.g-.5)*near_detail;
	}

	// Vertex colors still describe the six regions. Share a faint mineral
	// undertone across rock and ash so a deposit reads as a gradual transition
	// in grain/relief rather than as unrelated pink paint on top of a mesh.
	// Broad slanted seams emerge as faint tuff mineral blooms. These are
	// irregular and porous, not contours marching by altitude.
	float mineral_beds = field(vec2(terrain.x*.038+terrain.y*.012,
		ground_pos.y*.081+terrain.y*.011+bowls*.85)+vec2(-31.74,11.65));
	float exposed = stone * smoothstep(.145,.44,1.0-axis.y);
	float oxidized = smoothstep(0.23,0.81,deposit*0.63+bowls*0.37);
	oxidized = mix(oxidized,mineral_beds,exposed*.30);
	vec3 neutral = vec3(dot(COLOR.rgb,vec3(.262,.621,.117)));
	vec3 biomes = mix(neutral,COLOR.rgb,0.84);
	vec3 slate = vec3(.961,1.008,1.065);
	vec3 feldspar = vec3(1.11,1.018,.920);
	vec3 undertone = mix(slate,feldspar,oxidized*0.90+0.05);
	// Reuse the existing mineral fields to give each region local veins
	// of contrasting warm clay, pale dust and cool exposed stone.
	// Preserve stable world-space color across terrain LOD seams.
	float mineral_patch = smoothstep(.28,.73,deposit*.53+mineral_beds*.47);
	float dusty_patch = smoothstep(.55,.86,bowls)*(1.0-exposed*.55);
	vec3 patina = mix(vec3(.88,1.025,1.105),vec3(1.16,1.035,.87),mineral_patch);
	undertone *= mix(vec3(1.0),patina,.63);
	undertone *= mix(vec3(1.0),vec3(1.07,1.055,1.025),dusty_patch*.58);
	float inclusions = (material_scan.b-.50)*scan_detail;
	vec3 mineral = mix(vec3(.999,1.004,1.017),vec3(1.035,1.017,.979),.50+inclusions*.29);
	float close_pores = (material_scan.r-.52)*mix(.72,.55,ash_coverage);
	float relief_tone = close_pores*scan_detail;
	// Light is born in light (mica and calcite) or swallowed by the pits,
	// so the fine shape stays legible without adding overall saturation.
	float weathered_mineral = smoothstep(.010,.074,inclusions)*exposed;
	float deposit_shadow = (deposit-.5)*.094 + (bowls-.5)*.049 + (mineral_beds-.5)*exposed*.13;
	// Mineral bands and the province tint carry the character; the scans
	// are a quieter finish on that palette. This near veil fades out before
	// the existing distant scoped relief takes over.
	float sediment = (smoothstep(.17,.83,mineral_beds)-.5)*mix(.054,.102,exposed)*wide_detail;
	float value = .991 + deposit_shadow + sediment + relief_tone;
	// The powder catches pale sky, while the stone carries a little more of
	// each underlying biome. The difference is small enough to stay cohesive.
	vec3 base = biomes * mix(vec3(.963,.979,.998),vec3(1.042,1.038,1.033),ash_coverage);
	base *= mix(vec3(1.0),vec3(1.037,1.021,.993),weathered_mineral);
	// At the distances where the photo scans are disabled, scopes can
	// still resolve 32 m horizon triangles. Reuse the same world-space
	// mineral fields for subtle broad relief instead of adding mesh or
	// texture work. Suppress relief below the screen sampling frequency,
	// on flat ground and near the water. No camera/LOD branch can move it.
	float horizon_depth = smoothstep(120.0,280.0,depth_at);
	float rock_face = smoothstep(.12,.42,1.0-axis.y)
		* smoothstep(42.0,115.0,ground_pos.y);
	float far_strength = rock_face * (1.0-smoothstep(.36,9.0,footprint_sq));
	float ridge_relief = ((bowls-.5)*1.42 + (mineral_beds-.5)*.87 + (mill-.5)*.61) * horizon_depth;
	// Large landforms were formerly near-uniform on foot: the existing
	// scan drops out long before the skyline. Keep legible, atlas-free
	// erosion at tens to hundreds of metres of spatial wavelength.
	float high_country = smoothstep(33.0,112.0,ground_pos.y);
	float incline = 1.0-axis.y;
	float exposed_rise = smoothstep(.028,.29,incline);
	float broad_wash = smoothstep(.19,.80,deposit*.60+bowls*.40);
	float stone_run = smoothstep(.33,.70,deposit*.42+bowls*.43+mineral_beds*.15);
	float talus = smoothstep(.30,.76,(1.0-bowls)*.57+mill*.29+deposit*.14);
	vec3 high_rock = mix(vec3(.90,.79,1.13),vec3(1.23,.92,.77),broad_wash);
	high_rock = mix(high_rock,vec3(.71,.73,.86),stone_run*.73);
	high_rock = mix(high_rock,vec3(1.22,1.19,1.09),talus*.59);
	float crest_weight = high_country*(.42+.58*exposed_rise)*uplift_weathering;
	base *= mix(vec3(1.0),high_rock,crest_weight*.94);

	// Varied oblique beds terminate in the gully field, rather than
	// following one repeating line of constant altitude. Wider slabs
	// survive scopes and horizon LOD; thin seams fade by pixel area.
	float escarpment = smoothstep(.065,.47,incline)*smoothstep(6.0,34.0,ground_pos.y);
	float bedding_phase = (ground_pos.y+terrain.x*.078-terrain.y*.044
		+(deposit-.5)*35.0+(bowls-.5)*20.0)*.093;
	float bed_fract = fract(bedding_phase);
	float resolve_bed = 1.0-smoothstep(.10,.38,fwidth(bedding_phase));
	float fault = smoothstep(.27,.72,bowls*.48+deposit*.40+mill*.12);
	float seam = (smoothstep(.12,.24,bed_fract)*(1.0-smoothstep(.51,.67,bed_fract)))*resolve_bed*fault;
	float lip = smoothstep(.69,.76,bed_fract)*(1.0-smoothstep(.81,.90,bed_fract))*resolve_bed*fault;
	float gully = smoothstep(.57,.86,(1.0-mineral_beds)*.48+mill*.34+deposit*.18);
	float scarp_weight = escarpment*escarpment_strata;
	base *= mix(vec3(1.0),vec3(.66,.58,.73),seam*scarp_weight*.78);
	base *= mix(vec3(1.0),vec3(1.38,1.21,1.035),lip*scarp_weight*.84);
	base *= mix(vec3(1.0),vec3(.62,.76,.81),gully*scarp_weight*.54);
	// Alpine lichen and dark vent scree on this one mapped summit, visible
	// from the southern approach. Broad, broken runs share world coordinates
	// across terrain tiles and LODs. Leave surrounding summits and walkable
	// lowlands alone, and use the existing terrain draw and noise fields.
	vec2 north_peak = (ground_pos.xz-vec2(745.0,-7090.0))/vec2(290.0,258.0);
	float north_peak_radius = dot(north_peak,north_peak);
	if (north_peak_radius<1.0 && ground_pos.y>160.0) {
		float peak_shoulder = (1.0-smoothstep(.43,1.0,north_peak_radius))
			*smoothstep(160.0,285.0,ground_pos.y)*north_peak_crust;
		float runoff = field(vec2(north_peak.x*5.5+north_peak.y*1.65+(deposit-.5)*1.4,
			north_peak.y*1.83));
		float seams = smoothstep(.36,.68,.72*runoff+.28*bowls);
		float lichen = smoothstep(.47,.74,.49*deposit+.30*bowls+.21*mineral_beds)
			*(1.0-smoothstep(.40,.82,incline))*(1.0-seams*.72);
		base *= mix(vec3(1.0),vec3(.49,.57,.68),seams*peak_shoulder*.85);
		base *= mix(vec3(1.0),vec3(1.44,1.57,1.20),lichen*peak_shoulder*.84);
	}
	// Oxide flats alternate with contour-following chalk banks; at walk height
	// these read as broad patches and at a distance join into distinct bends.
	vec2 salinity = brine_stratum(ground_pos.xz,deposit,bowls,mill,1.0-axis.y);
	float exposed_bank = smoothstep(-3.6,.2,ground_pos.y) * (1.0-smoothstep(28.0,90.0,ground_pos.y));
	salinity *= exposed_bank;
	base *= mix(vec3(1.0),vec3(1.64,1.30,1.14),salinity.x*.84);
	base *= mix(vec3(1.0),vec3(.52,.72,.79),salinity.y*.78);
	ALBEDO = base * undertone * mineral * (value + ridge_relief*far_strength*.046);
	ALBEDO *= prism_wash(ground_pos,deposit,bowls,1.0-axis.y);
	float settling = surface_wear(clamp(.57*deposit+.43*bowls,0.0,1.0),.57);
	ALBEDO *= mix(vec3(1.0), vec3(1.11,1.07,.99), settling * (.37 + .34*axis.y));

	// Preserve the original near texture perturbation. Distant relief
	// uses the same derivative frame and maximum 7.7 degree slope change.
	vec3 n = normalize(NORMAL);
	float scarp_relief = (lip*.79+seam*.31-gully*.44)*scarp_weight;
	float surface_relief = relief_height + ridge_relief + scarp_relief;
	vec2 screen_bump = vec2(dFdx(surface_relief),dFdy(surface_relief));
	if (near_detail > 0.0 || (horizon_depth > 0.0 && far_strength > 0.0)) {
		vec3 b1 = cross(dy,n);
		vec3 b2 = cross(n,dx);
		float determinant = dot(dx,b1);
		vec3 bump = sign(determinant)*(screen_bump.x*b1 + screen_bump.y*b2) / max(abs(determinant),0.000015);
		float magnitude = max(length(bump),0.001);
		float strength = near_detail > 0.0 ? mix(.025,.008,ash_coverage) : far_strength;
		strength = max(strength,scarp_weight*resolve_bed*.72);
		NORMAL = normalize(n-bump*min(strength,.135/magnitude));
	}
	AO = 1.0;
	ROUGHNESS = mix(.88,.97,ash_coverage);
	SPECULAR = 0.14;

	bool surface_top = axis.y > max(axis.x,axis.z);
	bool surface_side = !surface_top && axis.x > axis.z;
	vec2 map_plane = surface_top ? material_pos.xz : (surface_side ? material_pos.zy : material_pos.xy);
	// Irregular swales are anchored to metres, not to chunks, tile UVs
	// or the viewpoint. Vary tile phase/scale without adding atlas taps.
	vec2 p0 = ground_pos.xz;
	vec2 substrate_warp = vec2(bowls + deposit*.35, mill + deposit*.27)-.67;
	vec2 substrate_uv = map_plane * surface_material_scale
		+ surface_variation * substrate_warp * vec2(.84,1.05);
	vec2 substrate_dx = dFdx(substrate_uv);
	vec2 substrate_dy = dFdy(substrate_uv);
	vec2 sand_uv = turn_tile(material_pos.xz)*.84;
	float sand_drift = 0.0;
	if (surface_variation>.001 && COLOR.a>.06 && wide_detail>.001) {
		float swell = field(turn_tile(p0)*.079+vec2(8.1,29.5));
		float channel = field(p0*vec2(.16,.09)+vec2(-6.2,-2.3));
		sand_drift = swell*.63 + channel*.37 - .50;
		vec2 phase_warp = vec2((swell-.5)*2.12 + (channel-.5)*.78,
			(channel-.5)*2.65 - (swell-.5)*.92);
		sand_uv += phase_warp*surface_variation;
	}
	// Choose the atlas mip using the ordinary planar derivatives, not a
	// jump across the water-mask or distance guard. Sand never samples
	// where those gates are in transition to the untextured terrain.
	vec2 sand_dx = turn_tile(dx_p*.70);
	vec2 sand_dy = turn_tile(dy_p*.70);
	// Banks are tied to the baked water influence, not global sea level.
	// Modulate by terrain slope and sediment fields so rock/clay can cut
	// through instead of drawing an identical stripe around every basin.
	float beach_edge = mix(.14,.34,deposit);
	float sand_bank = smoothstep(beach_edge,.57,COLOR.a)
		* smoothstep(.83,.965,axis.y)
		* (1.0-smoothstep(1.65+bowls*1.6,5.8,ground_pos.y+3.2))
		* (1.0-smoothstep(3.9,7.1,drop));
	float damp_band = smoothstep(-.83-bowls*.63,-.14,drop);
	bool sand_active = surface_dry_sand_id >= 0 && surface_wet_sand_id >= 0;
	float sand_weight = sand_active ? sand_bank : 0.0;
	float substrate_visibility = (surface_book_planar(axis) * near_detail) * surface_material_mix *
		(1.0-smoothstep(.53,.98,sand_weight));
	int substrate_id = (surface_ash_material_id >= 0 && ash_coverage >= .85) ? surface_ash_material_id : surface_material_id;
	bool regional = use_region_surfaces && surface_material_id >= 0 && surface_ash_material_id >= 0;
	float zone = regional ? -191.5-ground_pos.z+sin(ground_pos.x*.0022)*240.0 : 0.0;
	if (regional) {
		int region = zone>8500.0 ? 5 : (zone>6500.0 ? 4 : (zone>4240.0 ? 3 : (zone>2290.0 ? 2 : (zone>600.0 ? 1 : 0))));
		float edge = min(min(abs(zone-600.0),abs(zone-2290.0)),min(abs(zone-4240.0),min(abs(zone-6500.0),abs(zone-8500.0))));
		// Feather around province boundaries and irregular slope bands.
		float seam = 1.0-axis.y+(.5-deposit)*.14;
		substrate_visibility *= smoothstep(0.0,130.0,edge)*mix(.48,1.0,smoothstep(.0,.10,abs(seam-.22)));
		substrate_id = region_surface_ids[region*2 + (seam>.22 ? 1 : 0)];
	}
	SurfaceFinish substrate = surface_book_sample(substrate_visibility > .001 ? substrate_id : -1,
		substrate_uv,substrate_dx,substrate_dy);
	float cover = substrate.coverage * substrate_visibility;
	// A second asset is fetched only in real ash/rock transitions; the
	// two fades use the existing terrain classification and world UVs.
	if (!regional && surface_ash_material_id >= 0 && substrate_visibility > .001 && ash_coverage > .12 && ash_coverage < .85) {
		SurfaceFinish ash_finish = surface_book_sample(surface_ash_material_id,
			substrate_uv,substrate_dx,substrate_dy);
		float ash_weight = smoothstep(.12,.85,ash_coverage);
		substrate.tint = mix(substrate.tint,ash_finish.tint,ash_weight);
		substrate.orm = mix(substrate.orm,ash_finish.orm,ash_weight);
		substrate.normal_xy = mix(substrate.normal_xy,ash_finish.normal_xy,ash_weight);
		cover = mix(cover,ash_finish.coverage*substrate_visibility,ash_weight);
	}
	if (cover > .001) {
		ALBEDO = surface_book_tint(ALBEDO,substrate.tint,cover*.71);
		ALBEDO *= 1.0 + surface_variation*(bowls-.5)*cover*.19;
		ROUGHNESS = mix(ROUGHNESS,min(1.0,substrate.orm.g + settling*.10),cover*.45);
		AO = mix(1.0,substrate.orm.r,cover*.60);
		NORMAL = surface_book_projected_normal(NORMAL,VIEW_MATRIX,surface_top,surface_side,substrate.normal_xy,cover*.27);
	}
	if (sand_weight > .001) {
		// Preserve local hue in the distant silhouette but let the actual
		// gold/tidal finish dominate its resolved texture, not dry clay.
		vec3 bank_tone = mix(vec3(.565,.407,.240),vec3(.300,.273,.187),damp_band);
		ALBEDO = mix(ALBEDO,bank_tone,sand_weight*.31);
		if (wide_detail > .001) {
			int sand_id = damp_band < .92 ? surface_dry_sand_id : surface_wet_sand_id;
			SurfaceFinish sand = surface_book_sample(sand_id,sand_uv,sand_dx,sand_dy);
			if (damp_band > .08 && damp_band < .92 && sand.coverage > .001) {
				SurfaceFinish tidal = surface_book_sample(surface_wet_sand_id,sand_uv,sand_dx,sand_dy);
				float tide = smoothstep(.08,.92,damp_band);
				sand.tint = mix(sand.tint,tidal.tint,tide);
				sand.orm = mix(sand.orm,tidal.orm,tide);
				sand.normal_xy = mix(sand.normal_xy,tidal.normal_xy,tide);
			}
			float sand_detail = sand.coverage * sand_weight * wide_detail;
			float sheen = mix(.79,.89,deposit) + sand_drift*surface_variation*.25;
			vec3 sediment_tint = vec3(1.0) + surface_variation*sand_drift*vec3(.10,.049,-.053);
			ALBEDO = mix(ALBEDO,sand.tint*sediment_tint*sheen,sand_detail*.86);
			ROUGHNESS = mix(ROUGHNESS,mix(sand.orm.g,.94,.21),sand_detail*.81);
			AO = mix(AO,sand.orm.r,sand_detail*.69);
			vec3 sand_u = (VIEW_MATRIX*vec4(.922,0.0,-.387,0.0)).xyz;
			vec3 sand_v = (VIEW_MATRIX*vec4(.387,0.0,.922,0.0)).xyz;
			NORMAL = surface_book_normal(NORMAL,sand_u,sand_v,sand.normal_xy,sand_detail*.46);
		}
	}
	// Express dry foothill soil at the scale between an individual pore
	// and the six province colors. Reuse the existing clay and dust fields;
	// this remains visible after the near scan fades, without new fetches.
	// Keep the luma of the fully composited ground, including its atlas.
	float dry_foot = (1.0-smoothstep(.035,.17,COLOR.a))
		* smoothstep(-.5,2.5,ground_pos.y) * (1.0-smoothstep(84.0,156.0,ground_pos.y))
		* smoothstep(.68,.95,axis.y);
	float local_mineral = (mineral_patch-.5)*.73+(dusty_patch-.32)*.36;
	const vec3 luma = vec3(.2126,.7152,.0722);
	vec3 tint = ALBEDO*vec3(.30,-.067,-.34);
	ALBEDO += (tint-vec3(dot(tint,luma)))*(local_mineral*dry_foot*lowland_mineral_color);
	// The close road shoulder and wet banks retain their existing color.
	// Blend broadly through the midground, with the same coordinates and
	// mineral fields for the fine and horizon meshes. No new texture reads.
	float broad_pigment = horizon_province_color * dry_foot *
		smoothstep(105.0,265.0,depth_at) * mix(.72,1.0,mineral_patch);
	if (regional && broad_pigment > .001) {
		vec3 accent = ALBEDO * province_pigment(zone);
		ALBEDO += (accent-vec3(dot(accent,luma))) * broad_pigment;
	}
	// Keep a trace of each province on high faces after their close scan
	// fades: iron-rich rock warms the Blistered Sea; cool slate persists
	// in the Reef and Halo. Soft mineral beds keep this from reading like
	// painted bands. No texture taps or camera-dependent hue.
	if (regional && upland_province_color > .001 && ground_pos.y > 112.0 && incline > .085) {
		float bed = smoothstep(.19,.78,deposit*.40+mineral_beds*.39+gully*.21);
		float pigment_weight = ridge_province_weight(ground_pos.y,incline,COLOR.a,bed) * upland_province_color;
		vec3 accent = ALBEDO * province_pigment(zone);
		ALBEDO += (accent-vec3(dot(accent,luma))) * pigment_weight;
	}
	// Rain darkens porous ground and increases highlights in sheltered
	// depressions. The baked lake mask and depth suppress rainfall on
	// submerged sediment, with a gradual transition across the waterline.
	float exposed_to_rain = 1.0-smoothstep(.02,.25,COLOR.a)*smoothstep(-.08,.16,drop);
	float retention = mix(.25,1.0,smoothstep(.35,.95,axis.y));
	float damp = rain_wetness*exposed_to_rain*retention*mix(.56,.96,bowls);
	// Only real fine terrain hollows get a standing film; a small scale
	// texture shapes the edges but cannot create isolated uphill puddles.
	float pool_threshold = mix(.68,.26,smoothstep(.10,.70,rain_wetness));
	float water_edge = smoothstep(pool_threshold,pool_threshold+.15,rain_hollow);
	float pool = smoothstep(.10,.61,rain_wetness)*exposed_to_rain
		*smoothstep(.90,.99,axis.y)*water_edge*(1.0-smoothstep(83.0,175.0,depth_at));
	if (pool>.001) {
		pool *= mix(.72,1.0,field(terrain*.16+vec2(9.2,18.3)));
	}
	ALBEDO *= mix(vec3(1.0),vec3(.62,.70,.76),damp);
	ALBEDO *= mix(vec3(1.0),vec3(.56,.65,.71),pool*.72);
	ROUGHNESS = mix(ROUGHNESS,.32,damp*.76);
	ROUGHNESS = mix(ROUGHNESS,.075,pool*.94);
	SPECULAR = mix(SPECULAR,.54,max(damp,pool));
	vec3 rain_surface = vec3(0.0,1.0,0.0);
	if (pool>.035 && depth_at<65.0) {
		float storm_time = wet_optics_time<0.0 ? crackshot_basin_motion_seconds : wet_optics_time;
		vec2 small_ripples = basin_ripple_field(ground_pos.xz*2.6,storm_time*1.4).xy;
		rain_surface.xz = -small_ripples*.72;
	}
	NORMAL = normalize(mix(NORMAL,(VIEW_MATRIX*vec4(normalize(rain_surface),0.0)).xyz,pool*.82));
	ALBEDO *= vec3(1.0)+focusing*vec3(.88,1.10,1.15);
}
