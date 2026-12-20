shader_type spatial;
global uniform bool crackshot_high_noon;
render_mode cull_disabled, diffuse_burley;

#include "res://shaders/world_material_cohesion.gdshaderinc"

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
varying float canopy_imprint;

uniform int surface_material_id = -1;
uniform float surface_material_mix : hint_range(0.0, 1.0) = .75;
uniform float surface_material_scale : hint_range(.015, 16.0) = .43;
uniform int surface_ash_material_id = -1;
uniform int surface_dry_sand_id = -1;
uniform int surface_wet_sand_id = -1;
uniform bool use_region_surfaces = false;
uniform float wilderness_ground_finish : hint_range(0.0,1.0) = 0.0;
uniform vec4 wilderness_keep_rect = vec4(0.0);
uniform bool wilderness_surface_debug = false;
uniform float wilderness_close_finish : hint_range(0.0,1.0) = 1.0;
uniform sampler2D wilderness_print_map : filter_linear, repeat_disable;
uniform vec2 wilderness_print_origin = vec2(0.0);
uniform float wilderness_print_epoch = 0.0;
uniform float wilderness_print_until = -1.0;
uniform float wilderness_scan_weight : hint_range(0.0,1.0) = 0.0;
uniform sampler2D wilderness_gravel_scan : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wilderness_dirt_scan : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wilderness_grass_scan : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wilderness_sand_scan : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wilderness_stone_scan : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wilderness_clay_scan : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wilderness_clay_plate_scan : filter_linear_mipmap_anisotropic, repeat_enable;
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
#include "res://shaders/wilderness_grass_regions.gdshaderinc"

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

// Shapes stay inside their own jittered cells, so no neighbor taps or
// square running patterns. Periodic grids never appear as visible seams.
vec3 wilderness_stone_chip(vec2 p) {
	vec2 cell=floor(p);
	float roll=hash_cell(cell+vec2(9.17,2.60));
	float angle=hash_cell(cell+vec2(-3.11,8.17))*6.2831853;
	vec2 at=fract(p)-.50-vec2(hash_cell(cell+vec2(3.1,-1.7))-.5,roll-.5)*.27;
	vec2 orient=vec2(cos(angle),sin(angle));
	vec2 shape=vec2(dot(at,orient),dot(at,vec2(-orient.y,orient.x)));
	shape.x*=mix(1.0,1.51,roll);
	float sz=mix(.14,.38,hash_cell(cell+vec2(7.3,9.1)));
	float distance=length(shape);
	float edge=max(.016,fwidth(distance));
	float profile=1.0-smoothstep(sz*.34,sz+edge,distance);
	float bed=1.0-smoothstep(sz*.81,sz*1.25+edge,length(shape-vec2(.031,-.032)));
	return vec3(profile,bed,roll);
}

float wilderness_grass_fibers(vec2 p) {
	vec2 cell=floor(p);
	float roll=hash_cell(cell+vec2(5.2,7.4));
	float height=hash_cell(cell+vec2(-7.4,-.32));
	vec2 shift=vec2(roll-.5,hash_cell(cell+vec2(-.51,4.92))-.5)*.44;
	vec2 d=fract(p)-.5-shift;
	d.x+=(d.y+.21)*(roll-.50)*1.08;
	float size=mix(.17,.31,height);
	float t=smoothstep(-size,-size*.59,d.y)*(1.0-smoothstep(size*.45,size,d.y));
	float edge=max(.026,fwidth(d.x));
	float blade=(1.0-smoothstep(.019,.062+edge,abs(d.x)))*t;
	return blade*(.14+.86*roll)*smoothstep(.14,.33,height)*(1.0-smoothstep(.18,.45,edge));
}

// A curled basal rosette: dry runners, narrow green leaves and a dark
// central knot. Cell-local jitter keeps its footprint clear of seams.
vec3 turf_rosette(vec2 p) {
	vec2 id=floor(p);
	float seed=hash_cell(id+vec2(1.88,8.63));
	vec2 q=fract(p)-.5-(vec2(seed,hash_cell(id+vec2(4.8,7.1)))-.5)*.25;
	float r=length(q);
	float aa=max(.012,max(length(dFdx(p)),length(dFdy(p))));
	float theta=atan(q.y,q.x)*.95492966+r*(2.8+seed*3.5)+seed*4.1;
	float arm=floor(theta+.5);
	float leaf_len=mix(.16,.35,hash_cell(id+vec2(mod(arm,6.0),3.7)));
	float root=1.0-smoothstep(.06,.20+aa,r);
	float leaf=(1.0-smoothstep(mix(.24,.045,r/leaf_len),.32+aa,abs(fract(theta+.5)-.5)))
		*smoothstep(.024,.060,r)*(1.0-smoothstep(leaf_len*.75,leaf_len,r));
	float end=smoothstep(.52,.93,r/max(.001,leaf_len));
	return vec3(root,leaf,leaf*end)*smoothstep(.19,.50,seed);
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

// Dry distant soil keeps each provinceâ€™s character after its near scan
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
	canopy_imprint = UV.x;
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
	// The stock 1Ã— view does not pay for distant material samples.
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
	// Wind sorts grit into shelves and hollows. Keep slopes more exposed,
	// and never grade the wet sand or the mineral beds into one generic color.
	vec2 surface_dust = field_sediment(ground_pos.xz);
	float dry_shelf = (1.0-smoothstep(.02,.17,COLOR.a))*smoothstep(.38,.94,axis.y);
	float dust_scatter = smoothstep(.23,.78,surface_dust.y*.55+bowls*.29+dusty_patch*.16);
	ALBEDO = field_mineral_coat(ALBEDO,surface_dust,dry_shelf*(.31+.69*dust_scatter),.76);
	float rock_edge = (1.0-axis.y)*smoothstep(.19,.83,mineral_patch);
	// Broad troughs plus little wind-sorted deposits. A metre-scale
	// pattern remains when pores fade; neither changes the biome color.
	float ground_resolution = 1.0-smoothstep(.10,.57,length(fwidth(ground_pos.xz)));
	float drift = field(terrain*.73+vec2(12.8,-6.0));
	float rubble = smoothstep(.48,.72,drift*.64+surface_dust.y*.22+mineral_patch*.14);
	float bank_crust = dry_shelf*(.38+.62*dust_scatter);
	float sediment_relief = bank_crust*(rubble-.37)*(.10+.21*ground_resolution)
		+rock_edge*(surface_dust.y-.45)*.16;
	ALBEDO *= 1.0 + crackshot_field_cohesion*sediment_relief;
	ROUGHNESS = mix(ROUGHNESS,max(ROUGHNESS,.94),dry_shelf*dust_scatter*.54*crackshot_field_cohesion);
	// Separate substrate families instead of spreading the same rubble
	// texture over the whole wilderness. The joins feather narrowly.
	vec2 keep_margin = max(wilderness_keep_rect.xy-p0,p0-wilderness_keep_rect.zw);
	float outdoor_only = smoothstep(16.0,67.0,max(keep_margin.x,keep_margin.y));
	float protect_bank = (1.0-smoothstep(.20,.86,sand_weight))*smoothstep(-.14,.16,-drop);
	float wilderness = wilderness_ground_finish*outdoor_only*protect_bank;
	vec3 soil_regions = vec3(0.0,1.0,0.0); // gravel, exposed dirt, grass
	vec3 strata_regions = vec3(0.0); // windblown sand, solid stone, clay
	if (wilderness>.001) {
		float patch = field(terrain*.048+vec2(-5.2,18.4)+mill*.37);
		float grit_band = field(terrain*.086+vec2(5.1,-12.3)+bowls*.28);
		float steep = smoothstep(.12,.49,incline);
		float shade = clamp(canopy_imprint,0.0,1.0)*dry_shelf;
		float gravel_score = grit_band*.59 + mineral_patch*.19 + steep*.43 - patch*.11;
		vec2 native_beds = wilderness_sand_and_bedrock(terrain,ground_pos.y,steep,deposit,bowls);
		float sand = native_beds.x;
		float bedrock = native_beds.y;
		float remaining = 1.0-sand-bedrock;
		float grass = wilderness_grass_region(terrain,patch,bowls,deposit,steep,shade)*remaining;
		float rawclay=field(terrain*.044+vec2(3.2,15.6));
		float clay_score=rawclay*.65+bowls*.30+deposit*.13-steep*.15;
		// Natural margins interleave: a broad change in coverage, then
		// smaller tongues of sediment break up the edge without outlines.
		float edge_ravel=(field(terrain*.27+vec2(-24.0,11.2))-.5)*.026;
		float clay=smoothstep(.535,.675,clay_score+edge_ravel)*(remaining-grass);
		float gravel = smoothstep(.494,.623,gravel_score-edge_ravel)*(remaining-grass-clay);
		float dirt = 1.0-grass-gravel-sand-bedrock-clay;
		soil_regions = vec3(gravel,dirt,grass);
		strata_regions = vec3(sand,bedrock,clay);

		float resolve = (1.0-smoothstep(15.0,106.0,depth_at))*ground_resolution;
		vec2 gravel_plane = mix(p0,map_plane,smoothstep(.14,.51,incline));
		// Distinct grain at walking distance, with the same soft habitat
		// boundaries as the soil tint and no change to material coverage.
		float province=-191.5-p0.y+sin(p0.x*.0022)*240.0;
		// Grain size, grass tuft frequency, and sediment alignment.
		vec3 habitat=vec3(1.0,.80,.86);
		habitat=mix(habitat,vec3(.82,1.32,.62),smoothstep(508.0,692.0,province));
		habitat=mix(habitat,vec3(.71,.68,.38),smoothstep(2175.0,2405.0,province));
		habitat=mix(habitat,vec3(1.23,.99,1.35),smoothstep(4130.0,4350.0,province));
		habitat=mix(habitat,vec3(1.45,1.46,.59),smoothstep(6390.0,6610.0,province));
		habitat=mix(habitat,vec3(.64,1.17,1.68),smoothstep(8390.0,8610.0,province));
		vec2 loose = gravel_plane*vec2(5.2,6.2)*habitat.x + vec2(surface_dust.x,drift)*1.9;
		vec3 chip = wilderness_stone_chip(loose);
		float chip_lip = chip.y;
		float pebble = chip.x*(.16+.16*chip.z)-chip_lip*.096;
		float bed_phase = ground_pos.y*.72+p0.x*.143+p0.y*.076+drift*.72;
		float bed_d = abs(fract(bed_phase)-.52);
		float bed_clear = (1.0-smoothstep(.13,.48,fwidth(bed_phase)))*steep;
		float fracture = (1.0-smoothstep(.040,.113,bed_d))*bed_clear;
		vec3 stone_tone = mix(vec3(.85,.95,1.07),vec3(1.11,.98,.82),surface_dust.x);
		vec3 gravel_color = mix(ALBEDO,COLOR.rgb,.28)*stone_tone*
			(.96+.094*(grit_band-.37)+pebble*resolve-fracture*.20);
		float scree_light = dot(gravel_color,luma);
		// Open clay remains warm; the exposed chips keep a visibly drier
		// mineral cast even in warm light. Never turn them orange by proxy.
		vec3 weathered_shale = vec3(scree_light)*mix(vec3(.83,.96,1.10),vec3(.99,.95,.82),surface_dust.x);
		gravel_color = mix(gravel_color,weathered_shale,.51);

		// Keep the large read, then bring out centimeter-scale structures
		// only when they are resolvable in a normal walking view.
		float close=wilderness_close_finish*(1.0-smoothstep(11.0,52.0,depth_at))*ground_resolution;
		vec2 soil_uv=turn_tile(p0);
		float earth_pits=0.0;
		float root_shadow=0.0;
		float micro_height=0.0;

		// Dirt has compressed plates, loose crumb and dry runoff marks.
		// Relief comes from the shape of the soil, not the gravel normal.
		float clay_lines = field(turn_tile(p0)*vec2(1.44*habitat.z,.52/habitat.z)+patch*1.27);
		float fine_dust = field(p0*9.2)*resolve;
		float soil_height=0.0;
		float soil_cavity=0.0;
		float soil_lift=0.0;
		float dirt_edge=0.0;
		if (dirt>.014 && resolve>.018) {
			vec2 footprint=turn_tile(p0)*vec2(2.15,3.8);
			float compression=field(footprint*.53+vec2(12.1,-3.2));
			float clods=field(footprint+vec2(compression,clay_lines)*1.43);
			float sugar=field(footprint*4.5+vec2(-5.1,3.4));
			float hardpack=smoothstep(.31,.74,compression*.69+clay_lines*.31);
			soil_cavity=(1.0-smoothstep(.26,.53,clods*.71+sugar*.29))*(.41+.59*hardpack);
			soil_lift=smoothstep(.57,.81,clods*.76+sugar*.24)*(1.0-hardpack*.62);
			dirt_edge=smoothstep(.31,.48,sugar)*(1.0-smoothstep(.51,.64,sugar))*soil_lift;
			soil_height=(soil_lift*.061-soil_cavity*.037+(sugar-.5)*.009)*resolve;
		}
		vec3 earth=mix(vec3(.316,.239,.160),vec3(.226,.155,.105),clay_lines);
		vec3 dirt_color=mix(mix(ALBEDO,COLOR.rgb,.42)*vec3(1.13,.98,.84),earth,.54);
		dirt_color*=.94+deposit*.13+clay_lines*.072+(fine_dust-.18)*.061;
		dirt_color*=1.0+resolve*(.39*soil_lift-.42*soil_cavity+.23*dirt_edge);

		if (dirt>.012 && close>.01) {
			float deposits=field(soil_uv*1.6+vec2(6.44,-2.8));
			vec2 broken=soil_uv*vec2(3.7,4.9)+vec2(clay_lines,deposits);
			float plates=field(broken+vec2(0.0,deposit));
			float flaked=field(soil_uv*vec2(22.5,18.7)+vec2(13.7,1.2));
			float faults=abs(plates-.47+(flaked-.5)*.106);
			float exposed_split=smoothstep(.36,.69,deposits)*smoothstep(.27,.56,flaked);
			float split=(1.0-smoothstep(.016,.072,faults))*exposed_split;
			float lip=(smoothstep(.06,.10,faults)-smoothstep(.10,.156,faults))*exposed_split;
			vec3 lumps=wilderness_stone_chip(soil_uv*vec2(14.3,17.8)+vec2(3.2,6.8));
			float crumbs=lumps.x*smoothstep(.40,.80,lumps.z)*(.39+.61*deposits);
			float grit=field(soil_uv*vec2(37.0,49.0)+vec2(2.0,7.5));
			grit=(grit-.5)*(1.0-smoothstep(.055,.11,length(fwidth(ground_pos.xz))));
			earth_pits=split*.62+lumps.y*.15;
			micro_height+=dirt*close*(.021*lip-.034*split+.019*crumbs+grit*.0025);
			dirt_color*=1.0+close*(.32*lip-.47*split+.52*crumbs+.24*grit);
			dirt_color=mix(dirt_color,dirt_color*vec3(1.15,1.09,.89),close*crumbs*.68);
		}

		// Turf has a shaded root mat, crossing blades and dry tips. Use
		// two warped fiber scales so it doesn't read as a flat green wash.
		vec2 pasture_warp=vec2(field(terrain*1.56+vec2(6.1,2.0)),field(terrain*1.92+vec2(-1.8,9.3)));
		vec2 blade_uv=turn_tile(p0)*vec2(12.6,8.4)*habitat.y+(pasture_warp-.5)*3.1+vec2(patch*.51,drift*.74);
		float stems=wilderness_grass_fibers(blade_uv);
		float bunch=smoothstep(.24,.76,field(p0*.48*habitat.y+vec2(2.1,7.2)));
		float fine_turf=0.0;
		float thatch=0.0;
		float turf_height=0.0;
		if (grass>.014 && resolve>.018) {
			vec2 crossgrain=mat2(vec2(.81,.59),vec2(-.59,.81))*blade_uv;
			fine_turf=wilderness_grass_fibers(crossgrain*1.61+vec2(7.9,20.2));
			float thatch_bed=field(terrain*vec2(1.26,2.13)+pasture_warp*.63+vec2(12.9,4.2));
			thatch=smoothstep(.37,.74,thatch_bed)*(.79-.50*bunch);
			float litter=wilderness_grass_fibers(crossgrain*.67+vec2(thatch_bed*.72,13.62));
			fine_turf+=litter*.66;
			turf_height=(bunch*.021+stems*.014+fine_turf*.008)*resolve;
		}
		vec3 turf_hue=wilderness_grass_pigment(p0);
		float recover=smoothstep(.24,.80,bowls*.57+deposit*.43);
		turf_hue*=mix(vec3(1.08,1.02,.87),vec3(.86,1.03,1.12),recover);
		vec3 grass_color=mix(turf_hue*.53,turf_hue*1.14,bunch);
		vec3 fiber_tint=mix(turf_hue*.94,vec3(.34,.28,.113),thatch*.72);
		grass_color=mix(grass_color,fiber_tint,.34*resolve);
		grass_color*=1.0+resolve*(stems*.60+fine_turf*.40-thatch*.24);
		grass_color*=.90+.20*clamp(dot(ALBEDO,luma)*2.3,0.0,1.0);
		grass_color*=mix(vec3(1.0),vec3(.77,.83,.93),shade*.40);

		if (grass>.012 && close>.01) {
			vec2 tussock_warp=vec2(field(soil_uv*3.6+vec2(9.1,7.2)),field(soil_uv*4.7+vec2(2.1,5.9)));
			vec2 under=soil_uv*vec2(6.4,8.0)*sqrt(habitat.y)+tussock_warp*1.67;
			float tuft_cover=smoothstep(.30,.68,field(soil_uv*vec2(2.5,3.9)+vec2(7.8,2.97)));
			vec3 rosette=turf_rosette(under)*mix(.17,1.0,tuft_cover);
			float bare=smoothstep(.51,.79,field(soil_uv*vec2(2.12,2.88)+vec2(5.2,11.8)))*(.74-.39*bunch);
			float litter=wilderness_grass_fibers(soil_uv.yx*vec2(6.5,-8.3)+pasture_warp*1.9+12.8);
			vec3 dark_mat=turf_hue*vec3(.57,.54,.39);
			vec3 fresh=turf_hue*vec3(1.41,1.46,1.19);
			vec3 dry_runner=mix(turf_hue*1.03,vec3(.31,.216,.086),.58);
			grass_color=mix(grass_color,dark_mat,close*(bare*.57+rosette.x*.32));
			grass_color=mix(grass_color,fresh,close*rosette.y*.73);
			grass_color=mix(grass_color,dry_runner,close*(litter*.75+rosette.z*thatch*.37));
			root_shadow=rosette.x*.52+bare*.25;
			micro_height+=grass*close*(rosette.y*.023-rosette.x*.010+litter*.008-bare*.012);
		}

		// Three extra substrates, not a relabel of the gravel: loose
		// wind ripples, continuous mineral beds and dried clay pans.
		// Two different scales of aeolian ripples: rounded upwind crests
		// and a much steeper slip face, broken by small crosswind waves.
		float wind_swirl = field(terrain*.049+vec2(9.1,23.2));
		float strata_finish=.60*(1.0-smoothstep(11.0,64.0,depth_at))*ground_resolution;
		vec2 along_wind=vec2(dot(p0,vec2(.813,.582)),dot(p0,vec2(-.582,.813)));
		float wind_phase = dot(ground_pos.xz,vec2(.813,.582))*1.39+drift*.58+bowls*.42+wind_swirl*1.72;
		float dune_decay=0.0;
		if (sand>.012 && strata_finish>.01) {
			float crosswash=field(along_wind*vec2(.59,1.8)+vec2(27.1,3.9));
			float drift_break=field(along_wind*vec2(1.43,.69)+vec2(3.27,9.21));
			wind_phase+=(crosswash-.5)*strata_finish*.36+sin(along_wind.y*.89+drift*2.4)*strata_finish*.16;
			dune_decay=smoothstep(.31,.71,drift_break);
		}
		float ripple_foot = fwidth(wind_phase);
		float ripple_mask = (1.0-smoothstep(.055,.31,ripple_foot))*resolve;
		float wave = fract(wind_phase);
		float crest = smoothstep(.025,.54,wave)*(1.0-smoothstep(.55,.79,wave));
		float lip = smoothstep(.50,.62,wave)*(1.0-smoothstep(.63,.79,wave));
		float finer_p = wind_phase*3.9+dot(terrain,vec2(-.45,.76))+deposit*.82;
		float fine_ripples = sin(finer_p*6.2831853)*(1.0-smoothstep(.13,.41,fwidth(finer_p)));
		float erosion = .56+.44*field(terrain*.34+vec2(5.2,1.9));
		float sand_relief = ripple_mask*(crest*.081+fine_ripples*.012)*erosion;
		vec3 sand_color=mix(vec3(.49,.352,.186),vec3(dot(ALBEDO,luma))*vec3(1.18,1.02,.76),.29);
		sand_color *= 1.0 + ripple_mask*(crest*.185 - lip*.31 + fine_ripples*.079)*erosion+(fine_dust-.3)*.058;
		if (sand>.012 && strata_finish>.01) {
			vec2 dune=along_wind+vec2(deposit*1.31,bowls*.88);
			float saltation=field(dune*vec2(4.1,11.6)+vec2(3.31,21.7));
			float coarse=field(dune*vec2(20.2,24.3)+vec2(11.36,5.18));
			float grit=field(dune*vec2(40.2,51.2)+17.2);
			float sorted=smoothstep(.47,.77,coarse*.64+saltation*.36);
			float micro_resolve=1.0-smoothstep(.024,.094,length(fwidth(ground_pos.xz)));
			float slip_grain=(grit-.5)*micro_resolve;
			float pockets=smoothstep(.26,.69,dune_decay*.59+saltation*.41)*(1.0-lip*.72);
			vec3 leeward=mix(vec3(.91,.89,.80),vec3(1.11,1.05,.88),sorted);
			sand_color*=mix(vec3(1.0),leeward,strata_finish*(.24+.47*pockets));
			sand_color*=1.0+strata_finish*(slip_grain*.31+(coarse-.5)*.13-lip*.17*pockets);
			sand_relief+=strata_finish*(.0027*sorted-.0057*pockets*lip);
		}
		vec3 rock_color=mix(ALBEDO,COLOR.rgb,.70)*mix(vec3(.77,.91,1.08),vec3(.94,.88,.77),surface_dust.x);
		rock_color *= .86 + bed_clear*.12 + bed_d*.14 - fracture*.25;
		vec3 clay_color=mix(vec3(.34,.198,.154),vec3(dot(ALBEDO,luma))*vec3(1.12,.74,.62),.48);
		clay_color *= .87 + .22*field(terrain*vec2(.31,.58)+rawclay*1.2);
		vec3 composite=gravel_color*gravel+dirt_color*dirt+grass_color*grass+
			sand_color*sand+rock_color*bedrock+clay_color*clay;
		vec3 settled=mix(composite,composite*vec3(.75,.79,.84),shade*.58);
		ALBEDO = mix(ALBEDO,settled,wilderness*.95);
		ROUGHNESS = mix(ROUGHNESS,.82*gravel+.93*dirt+.97*grass+.94*sand+.84*bedrock+.89*clay,wilderness*.92);
		AO *= 1.0-wilderness*(gravel*chip_lip*.11+grass*bunch*.08+bedrock*fracture*.10)*resolve;

		// Resolved crushed stone displaces the light. Dirt and grass use
		// the geometric frame so they don't inherit nearby rock pores.
		vec3 coarse_normal = normalize((VIEW_MATRIX*vec4(normalize(ground_normal),0.0)).xyz);
		NORMAL = normalize(mix(NORMAL,coarse_normal,wilderness*(dirt*.75+grass*.86+sand*.83+clay*.66+bedrock*.83)));
		vec2 gradient = clamp(vec2(dFdx(pebble),dFdy(pebble)),vec2(-.16),vec2(.16));
		vec3 n = normalize(NORMAL);
		vec3 side_x = normalize(cross(vec3(0.,1.,0.),n)+vec3(.0001,0.,0.));
		vec3 side_y = normalize(cross(n,side_x));
		NORMAL = normalize(n + (side_x*gradient.x+side_y*gradient.y)*wilderness*gravel*resolve*.48);
		if (sand>.001) {
			vec3 up = normalize(NORMAL);
			vec3 u = cross(dy,up);
			vec3 v = cross(up,dx);
			float handed = dot(dx,u);
			vec3 bump = sign(handed)*(u*dFdx(sand_relief)+v*dFdy(sand_relief))/max(abs(handed),.00004);
			NORMAL = normalize(up-bump*min(wilderness*sand,.28/max(length(bump),.001)));
		}
		float terrain_relief=soil_height*dirt+turf_height*grass+micro_height;
		vec3 terrain_up=normalize(NORMAL);
		vec3 relief_u=cross(dy,terrain_up);
		vec3 relief_v=cross(terrain_up,dx);
		float relief_sign=dot(dx,relief_u);
		vec3 relief_bump=sign(relief_sign)*(relief_u*dFdx(terrain_relief)+relief_v*dFdy(terrain_relief))
			/max(abs(relief_sign),.00004);
		NORMAL=normalize(terrain_up-relief_bump*min(wilderness,mix(.36,.54,close)/max(length(relief_bump),.001)));
		AO*=1.0-resolve*wilderness*(dirt*soil_cavity*.24+grass*(1.0-bunch)*.11);
		AO*=1.0-close*wilderness*(dirt*earth_pits*.25+grass*root_shadow*.26);
		// At walking distance, use one packed sample from the matching
		// scanned surface. Never mix the grit texture into clay or turf.
		float certainty = max(max(gravel,max(dirt,grass)),max(sand,max(bedrock,clay)));
		float inspect = wilderness_scan_weight*wilderness*resolve*smoothstep(.55,.93,certainty)*surface_book_planar(axis);
		float scale=.77;
		int family=1;
		if (certainty==gravel) { family=0; scale=.48; }
		else if (certainty==grass) { family=2; scale=1.45; }
		else if (certainty==sand) { family=3; scale=.64; }
		else if (certainty==bedrock) { family=4; scale=.49; }
		else if (certainty==clay) { family=5; scale=.40; }
		vec2 pores = map_plane*scale+vec2(patch,grit_band)*.31;
		vec2 pores_dx = dFdx(pores);
		vec2 pores_dy = dFdy(pores);
		if (inspect>.001) {
			vec4 scan;
			float clay_height = .50;
			if (family==0) {
				scan=textureGrad(wilderness_gravel_scan,pores,pores_dx,pores_dy);
			} else if (family==1) {
				scan=textureGrad(wilderness_dirt_scan,pores,pores_dx,pores_dy);
			} else if (family==2) {
				scan=textureGrad(wilderness_grass_scan,pores,pores_dx,pores_dy);
			} else if (family==3) {
				scan=textureGrad(wilderness_sand_scan,pores,pores_dx,pores_dy);
			} else if (family==4) {
				scan=textureGrad(wilderness_stone_scan,pores,pores_dx,pores_dy);
			} else {
				// Height data pushes raised fragments forward at glancing
				// angles while keeping the physical ground plane fixed.
				vec2 plate_uv=pores+vec2(field(p0*.052+vec2(4.7,19.1)),field(p0*.040+vec2(-1.2,4.3)))*.69;
				vec4 plate=textureGrad(wilderness_clay_plate_scan,plate_uv,pores_dx,pores_dy);
				vec3 ar=surface_side ? vec3(0.0,0.0,1.0) : vec3(1.0,0.0,0.0);
				vec3 br=surface_top ? vec3(0.0,0.0,1.0) : vec3(0.0,1.0,0.0);
				vec3 eye_dir=normalize(INV_VIEW_MATRIX[3].xyz-ground_pos);
				vec2 view_bend=vec2(dot(eye_dir,ar),dot(eye_dir,br))/max(.27,abs(dot(eye_dir,normalize(ground_normal))));
				view_bend=clamp(view_bend,vec2(-.72),vec2(.72));
				// Trace a short relief ray up close, and use only a single
				// shifted sample beyond the range where plate undercuts
				// can be seen. The ray is bounded at grazing view angles.
				if (depth_at<12.0 && inspect>.24) {
					vec2 offset = view_bend*.092*(1.0-smoothstep(7.0,12.0,depth_at));
					vec2 prior_uv=plate_uv;
					float ray_depth=0.0;
					float prior_depth=0.0;
					float prior_voxel=1.0-plate.a;
					for (int layer_step=0;layer_step<5;layer_step++) {
						if (ray_depth>=1.0-plate.a) { break; }
						prior_uv=plate_uv-offset*ray_depth;
						prior_depth=ray_depth;
						prior_voxel=1.0-plate.a;
						ray_depth+=.20;
						plate=textureGrad(wilderness_clay_plate_scan,plate_uv-offset*ray_depth,pores_dx,pores_dy);
					}
					float behind=ray_depth-(1.0-plate.a);
					float before=prior_voxel-prior_depth;
					float weight=clamp(behind/max(.001,behind+before),0.0,1.0);
					vec2 hit=mix(plate_uv-offset*ray_depth,prior_uv,weight);
					plate=textureGrad(wilderness_clay_plate_scan,hit,pores_dx,pores_dy);
				} else {
					plate=textureGrad(wilderness_clay_plate_scan,plate_uv-view_bend*(.53-plate.a)*.072,
						pores_dx,pores_dy);
				}
				clay_height=plate.a;
				vec4 fine=textureGrad(wilderness_clay_scan,pores*1.72,pores_dx*1.72,pores_dy*1.72);
				scan=mix(plate,vec4(fine.rgb,.88),.16);
				scan.a=.89+plate.a*.049;
			}
			float pore_contrast = (scan.b-.50)*(gravel*.51+dirt*.55+grass*.66+sand*.35+bedrock*.45+clay*.42);
			ALBEDO *= 1.0 + pore_contrast*inspect;
			float clay_lip=smoothstep(.40,.74,clay_height);
			float crack=1.0-smoothstep(.22,.51,clay_height);
			float clay_valid=family==5 ? inspect : 0.0;
			ALBEDO *= 1.0+clay_valid*(.21*clay_lip-.42*crack);
			AO *= 1.0-clay_valid*crack*.27;
			ROUGHNESS = mix(ROUGHNESS,clamp(scan.a,.60,.99),inspect*.34);
			vec2 micro_normal = (scan.rg*2.0-1.0)*vec2(1.0,-1.0);
			NORMAL = surface_book_projected_normal(NORMAL,VIEW_MATRIX,surface_top,surface_side,
				micro_normal,inspect*(gravel*.36+dirt*.54+grass*.31+sand*.28+bedrock*.39+clay*.52));
		}
	}
	// Actual surface weights govern the mark: deep in sand and moist
	// soil, briefly matted in turf, nearly absent in gravel and rock.
	if (wilderness>.01 && crackshot_basin_motion_seconds<wilderness_print_until && depth_at<42.0) {
		vec2 print_uv=(ground_pos.xz-wilderness_print_origin)/12.0;
		if (all(greaterThan(print_uv,vec2(.001))) && all(lessThan(print_uv,vec2(.999)))) {
			vec4 mark=texture(wilderness_print_map,print_uv);
			if (mark.a>.015) {
				float born=wilderness_print_epoch+mark.b/max(mark.a,.015)*60.0-30.0;
				float age=max(0.0,crackshot_basin_motion_seconds-born);
				float obedience=dot(soil_regions,vec3(.09,.74,.22))
					+dot(strata_regions,vec3(1.0,.015,.81));
				float hold=dot(soil_regions,vec3(9.0,21.5,5.0))
					+dot(strata_regions,vec3(17.0,4.0,25.0));
				hold*=mix(1.0,1.16,rain_wetness*(soil_regions.y+strata_regions.z));
				float print_strength=wilderness*obedience*(1.0-smoothstep(hold*.35,hold,age))
					*(1.0-smoothstep(21.0,42.0,depth_at));
				ALBEDO*=1.0-print_strength*(mark.r*.51-mark.g*.10);
				AO*=1.0-print_strength*mark.r*.35;
				ROUGHNESS=mix(ROUGHNESS,.73,print_strength*mark.r*.57);
			}
		}
	}
	// Rain darkens porous ground and increases highlights in sheltered
	// depressions. The baked lake mask and depth suppress rainfall on
	// submerged sediment, with a gradual transition across the waterline.
	float exposed_to_rain = 1.0-smoothstep(.02,.25,COLOR.a)*smoothstep(-.08,.16,drop);
	float retention = mix(.25,1.0,smoothstep(.35,.95,axis.y));
	// Clay pans hold rain; sand and loose gravel shed it. Stone keeps
	// a thin film and grass darkens without turning into polished rock.
	float native_retention = dot(soil_regions,vec3(.59,.93,.68))
		+dot(strata_regions,vec3(.41,.80,1.29));
	retention *= mix(1.0,native_retention,wilderness);

	float damp = rain_wetness*exposed_to_rain*retention*mix(.56,.96,bowls);
	// Only real fine terrain hollows get a standing film; a small scale
	// texture shapes the edges but cannot create isolated uphill puddles.
	float pool_threshold = mix(.68,.26,smoothstep(.10,.70,rain_wetness));
	float water_edge = smoothstep(pool_threshold,pool_threshold+.15,rain_hollow);
	float pool = smoothstep(.10,.61,rain_wetness)*exposed_to_rain*mix(1.0,clamp(native_retention,.29,1.0),wilderness)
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
	if (crackshot_high_noon) {
		vec2 world_p=ground_pos.xz;
		float western_tone_luma=clamp(dot(ALBEDO,vec3(.24,.67,.09)),0.0,1.0);
		float view_ink=clamp(dot(normalize(axis),normalize(vec3(.55,.65,-.45))),0.0,1.0);
		float steep=1.0-smoothstep(.54,.87,axis.y);
		float field_grain=field(world_p*.19+vec2(2.7,8.1));
		float near_pass=1.0-smoothstep(24.0,98.0,depth_at);
		float close_pass=(1.0-smoothstep(8.0,36.0,depth_at))*
			(1.0-smoothstep(.17,.45,length(fwidth(world_p))));
		float pale_sand=clamp(strata_regions.x+soil_regions.x*.42,0.0,1.0);
		float clay=clamp(strata_regions.z+soil_regions.y*.59,0.0,1.0);
		vec3 pigment_base=mix(vec3(.70,.44,.25),vec3(.94,.80,.56),pale_sand*.86);
		pigment_base=mix(pigment_base,vec3(.55,.17,.10),clay*.58);
		pigment_base=mix(pigment_base,vec3(.64,.071,.039),steep*.79);
		pigment_base=mix(pigment_base,vec3(.27,.063,.036),steep*(1.0-smoothstep(.26,.59,view_ink))*.61);
		// Broad tilted bedding on rock, subtle wind runnels on sand, and
		// pre-existing relief in dirt. Damp and cast-shadow treatment stay local.
		float strata_phase=ground_pos.y*.76+dot(world_p,vec2(.086,-.051))+field_grain*.76;
		float bedding=smoothstep(.15,.73,sin(strata_phase*3.91)*.5+.5)-.48;
		float ripple=sin(dot(world_p,vec2(1.38,.49))+field_grain*4.1);
		float native_relief=clamp((western_tone_luma-.38)*.83,-.21,.21);
		pigment_base*=1.0+(field_grain-.45)*.15+bedding*steep*near_pass*.19+
			ripple*pale_sand*(1.0-steep)*close_pass*.035+native_relief*near_pass*.73;
		ALBEDO=mix(pigment_base,ALBEDO,.13);
		ROUGHNESS=.95;
		SPECULAR*=.25;
	}
	if (wilderness_surface_debug && wilderness>.01) {
		ALBEDO = vec3(0.0);
		EMISSION = soil_regions*vec3(.86,.94,1.0)+
			strata_regions.x*vec3(.95,.93,.02)+strata_regions.y*vec3(.91,.04,.94)+strata_regions.z*vec3(.02,.92,.93);
	}
}
