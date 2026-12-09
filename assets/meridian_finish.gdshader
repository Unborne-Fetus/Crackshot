shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 finish_color : source_color = vec4(0.32, 0.43, 0.48, 1.0);
uniform float finish_roughness = 0.49;
uniform float finish_metallic = 0.34;
uniform bool deck_tile = false;
uniform bool ramp_plating = false;
uniform bool exposed_bare_metal = false;
uniform int surface_family = 0; // 0 painted hardware, 1 ceramic cladding, 2 resilient deck.
uniform sampler2D surface_atlas : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float surf_scale = 0.40;
uniform float surf_weight = 0.0;

uniform bool station_all_steel = false;
// A narrow blend at the room boundary prevents a hard material-shaped light edge.
uniform float station_boundary_blend : hint_range(.05, .75) = .30;
uniform bool station_twin_keels = false;
uniform vec3 station_port_center = vec3(0.);
uniform vec3 station_starboard_center = vec3(0.);
uniform vec3 station_bridge_center = vec3(0.);
uniform bool station_training_steel = false;
uniform int station_shared_steel_id = -1;
uniform vec3 station_steel_finish = vec3(.23,.65,.0);
uniform vec3 station_meridian_origin = vec3(0.0);
uniform float station_steel_night = 0.0;
uniform bool station_finish_detail = false;
// Enabled only by the renderer bindings for the outer hull plates.
uniform bool station_exterior_charcoal = false;
// Positive only on the measured arrival rail. The taper is in rail-local
// metres, where +Y is the uphill end. All other meshes keep their recipe.
uniform float station_arrival_rail_end = 0.0;
varying float arrival_rail_y;
uniform bool station_bridge_matte = false;
// An optical tint over the same steel base; alpha is the tint strength.
uniform vec4 station_treatment_tint : source_color = vec4(1.0,1.0,1.0,0.0);
uniform int station_steel_coating = 0;
varying vec3 hull_pos;
varying vec3 hull_normal;
varying vec2 ramp_metres;

uniform int surface_material_id = -1;
uniform float surface_material_mix : hint_range(0.0, 1.0) = .85;
uniform float surface_material_scale : hint_range(.015, 16.0) = .75;

#include "res://shaders/world_surface_wear.gdshaderinc"
#include "res://shaders/surface_library.gdshaderinc"

void vertex() {
	arrival_rail_y = VERTEX.y;
	hull_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hull_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// The ramp is a normalized box instanced with its real dimensions.
	// Work in sloped local metres rather than projecting lanes over a seam.
	ramp_metres = ramp_plating ? vec2(VERTEX.x*length(MODEL_MATRIX[0].xyz),
		VERTEX.z*length(MODEL_MATRIX[2].xyz)) : vec2(0.0);
}

float lattice_hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * 0.1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float cloud(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(lattice_hash(cell), lattice_hash(cell + vec2(1.0, 0.0)), f.x);
	float b = mix(lattice_hash(cell + vec2(0.0, 1.0)), lattice_hash(cell + vec2(1.0)), f.x);
	return mix(a, b, f.y);
}

// Filter the procedural field toward its statistical mean when the
// authored features are narrower than a screen pixel.
float resolved_cloud(vec2 p, float footprint) {
	float weight=1.0-smoothstep(.23,1.15,footprint);
	return weight>.001 ? mix(.5,cloud(p),weight) : .5;
}

// GLSL pow is undefined for negative bases, even with exponent 2.
// Window reflections can have negative signed distances.
float gaussian(float x) {
	return exp(-x*x);
}

float stripe(float d, float width, float px) {
	return 1.0 - smoothstep(width, width + px, d);
}

void fragment() {
	vec3 axis = abs(normalize(hull_normal));
	bool floor_face = axis.y > max(axis.x, axis.z);
	bool side_face = !floor_face && axis.x > axis.z;
	vec2 plane = floor_face ? hull_pos.xz : (side_face ? hull_pos.zy : hull_pos.xy);
	bool deck_face = deck_tile && axis.y > 0.75;
	bool cladding = surface_family == 1 && !floor_face;
	// Soft baked-in character, not a repeating machine-brush sine streak.
	// Fine aggregate is isotropic and disappears before pixel Nyquist.
	vec2 footprint = fwidth(plane);
	float weather = resolved_cloud(plane * 0.38 + vec2(4.7, 12.5), length(footprint*.38));
	float wear = resolved_cloud(plane * 2.95 + vec2(17.2, 2.1), length(footprint*2.95));
	float tiny = (lattice_hash(floor(plane * 47.0)) - 0.5)
		* (1.0 - smoothstep(0.10, 0.67, length(fwidth(plane * 47.0))));
	float atlas = texture(surface_atlas, plane * surf_scale).r;
	float tone = 0.967 + weather * 0.086 + (wear - 0.5) * 0.033 + tiny * 0.027;
	tone *= 1.0 + (atlas - 0.41) * surf_weight * 0.38;
	float physical_wear = (wear - 0.5) * 0.065;
	if (ramp_plating && deck_face) {
		// Low-contrast molded lanes on the slope alone, not the atrium
		// expansion joints. No per-pixel extra texture lookup.
		float lane_distance = abs(abs(ramp_metres.x)-1.41);
		float packed = 1.0-smoothstep(.36,1.09,lane_distance);
		float recess = smoothstep(3.04,3.57,abs(ramp_metres.x));
		float pixel = max(fwidth(ramp_metres.x),.003);
		float marks = stripe(abs(abs(ramp_metres.x)-3.44),.022,pixel)
			* (1.0-smoothstep(.04,.16,pixel));
		float brushed = cloud(ramp_metres*vec2(.24,.069)+vec2(1.9,6.1));
		tone *= (1.0-recess*.14)*(1.0+packed*(.080+.058*brushed));
		tone += marks*.018;
		physical_wear += recess*.055-packed*.075;
	} else if (deck_face || cladding) {
		// Larger plates with staggered joins on the walls and narrow
		// graphite relief around the walking panels. A seam's edge cannot
		// become a bright stripe when several pixels collapse together.
		vec2 panel_size = deck_face ? vec2(2.85, 2.85) : vec2(3.80, 2.10);
		vec2 grid = plane / panel_size;
		if (cladding) {
			grid.x += mod(floor(grid.y), 2.0) * 0.5;
		}
		vec2 cell = floor(grid);
		vec2 local = fract(grid);
		float px = clamp(length(fwidth(plane / panel_size)) * 0.74, 0.00025, 0.16);
		float lod = 1.0 - smoothstep(0.021, 0.105, px);
		vec2 edge2 = min(local, 1.0 - local);
		float edge = min(edge2.x, edge2.y);
		float groove = stripe(edge, deck_face ? 0.0060 : 0.0045, px) * lod;
		float satin_line = stripe(abs(edge - 0.014), 0.0025, px) * lod;
		float screw = stripe(length(edge2 - vec2(0.043)), 0.009, px)
			* (1.0 - smoothstep(0.012, 0.06, px));
		float variation = mix(.5,lattice_hash(cell),1.0-smoothstep(.20,.95,length(footprint/panel_size)));
		tone *= 1.0 + (variation - 0.5) * (deck_face ? 0.079 : 0.084);
		tone *= (1.0 - groove * (deck_face ? 0.23 : 0.31)) * (1.0 - screw * 0.15);
		tone += satin_line * 0.047;
		physical_wear += groove * 0.10 + screw * 0.065 + (variation - 0.5) * 0.065;
	}
	float shade = clamp(.56 * weather + .27 * wear + .17 * atlas, 0.0, 1.0);
	float age = hub_surface_wear(shade, exposed_bare_metal ? 1.0 : (surface_family == 2 ? .69 : .58));
	ALBEDO = clamp(finish_color.rgb * tone, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(finish_roughness + physical_wear, 0.0, 1.0);
	METALLIC = finish_metallic;
	SPECULAR = surface_family == 0 ? 0.39 : 0.30;
	vec2 hub_finish_uv = plane * surface_material_scale;
	vec2 hub_finish_dx = dFdx(hub_finish_uv);
	vec2 hub_finish_dy = dFdy(hub_finish_uv);
	vec3 local_station = hull_pos-station_meridian_origin;
	float atrium_margin = min(min(27.45-abs(local_station.x),20.5-abs(local_station.z)),
		min(local_station.y-8.30,19.43-local_station.y));
	if (station_twin_keels) {
		vec3 port_margin = vec3(26.5, 17.5, 105.0)-abs(hull_pos-station_port_center);
		vec3 starboard_margin = vec3(26.5, 11.5, 105.0)-abs(hull_pos-station_starboard_center);
		vec3 bridge_margin = vec3(67.0, 3.9, 5.1)-abs(hull_pos-station_bridge_center);
		atrium_margin = max(max(min(min(port_margin.x, port_margin.y), port_margin.z),
			min(min(starboard_margin.x, starboard_margin.y), starboard_margin.z)),
			min(min(bridge_margin.x, bridge_margin.y), bridge_margin.z));
	}
	float atrium_weight = station_all_steel ? smoothstep(0.0,station_boundary_blend,atrium_margin) : 0.0;
	bool training_steel = station_training_steel && local_station.y>=-.86 && local_station.y<=13.5;
	float station_weight = training_steel ? 1.0 : atrium_weight;
	bool station_steel = station_weight>.0;
	int finish_id = station_steel ? station_shared_steel_id : surface_material_id;
	float hub_finish_visibility = (surface_book_planar(axis) * (1.0-smoothstep(27.0,80.0,length(VERTEX)))) * surface_material_mix;
	// At the atlas-ID switch, reduce the sampled grain on both sides before
	// blending the local finish, rather than abruptly changing a full-strength texture.
	if (station_all_steel && !training_steel) {
		hub_finish_visibility *= smoothstep(0.0,station_boundary_blend,abs(atrium_margin));
	}
	SurfaceFinish hub_finish = surface_book_sample(hub_finish_visibility > .001 ? finish_id : -1,
		hub_finish_uv,hub_finish_dx,hub_finish_dy);
	float cover = hub_finish.coverage*hub_finish_visibility;
	ALBEDO = surface_book_tint(ALBEDO,hub_finish.tint,cover);
	// Fresh exposed rails retain the deliberately low configured
	// roughness. Add grain around that value, do not replace it.
	if (exposed_bare_metal) {
		ROUGHNESS = clamp(ROUGHNESS+(hub_finish.orm.g-.4)*cover*.20,.105,.98);
	} else {
		ROUGHNESS = mix(ROUGHNESS,hub_finish.orm.g,cover*.67);
		METALLIC = mix(METALLIC,hub_finish.orm.b,cover*.61);
	}
	AO = mix(1.0,hub_finish.orm.r,cover*.69);
	if (exposed_bare_metal) {
		float pits = age * smoothstep(0.37, 0.73, .69 * wear + .31 * atlas);
		float oxide = age * (.38 + .62 * smoothstep(.29, .72, shade));
		vec3 iron_oxide = mix(vec3(.081,.039,.026),vec3(.23,.088,.038),wear);
		ALBEDO = mix(ALBEDO, iron_oxide, oxide * .88 + pits * .06);
		ROUGHNESS = clamp(ROUGHNESS + age * .56 + pits * .16, .105, .94);
		METALLIC = mix(finish_metallic, .10, oxide);
		SPECULAR = mix(.56, .28, oxide);
		AO *= 1.0 - pits * .28;
	} else {
		// Ceramic and deck collect fine dust; finished surfaces slowly scuff.
		ALBEDO = mix(ALBEDO, ALBEDO * vec3(.77,.75,.71), age * .34);
		ROUGHNESS = clamp(ROUGHNESS + age * .15, 0.0, 1.0);
	}
	// The original normal atlas now gives close-up texture rather than
	// throwing bright graphed lines across the whole corridor at a glance.
	if (surf_weight > 0.0 || cover > 0.0) {
		vec2 detail = texture(detail_normal, plane * surf_scale).xy * 2.0 - 1.0;
		vec3 local_u = side_face ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		vec3 local_v = floor_face ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
		vec3 u = (VIEW_MATRIX * vec4(local_u, 0.0)).xyz;
		vec3 v = (VIEW_MATRIX * vec4(local_v, 0.0)).xyz;
		vec3 normal = normalize(NORMAL);
		u -= normal * dot(u, normal);
		v -= normal * dot(v, normal);
		float detail_lod = 1.0 - smoothstep(0.025, 0.105, length(fwidth(plane * surf_scale)));
		vec2 original = detail * surf_weight * .30 * detail_lod;
		vec2 authored = hub_finish.normal_xy * .36;
		vec2 relief = mix(original,authored,cover);
		NORMAL = surface_book_normal(normal,u,v,relief,1.0 + age * (exposed_bare_metal ? .42 : .12));
	}
	if (station_steel) {
		vec3 underlying_albedo = ALBEDO;
		float underlying_roughness = ROUGHNESS;
		float underlying_metallic = METALLIC;
		float underlying_specular = SPECULAR;
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(normalize(NORMAL),0.0)).xyz);
		vec3 q = local_station;
		if (training_steel) {
			// Repeated local fixture bays, not the Atrium canopy reflection
			// stretched across connected wings.
			q = vec3(mod(q.x+8.0,16.0)-8.0,q.y+9.0,mod(q.z+7.0,14.0)-7.0);
		}
		vec3 eye = normalize(CAMERA_POSITION_WORLD-hull_pos);
		vec3 r = reflect(-eye,n);
		// Same alloy, metallic response and color on all parts.
		float value = .56;
		float finish_rough = station_steel_finish.x;
		float steel_grain = (lattice_hash(floor(vec2(plane.x*64.0,plane.y*5.1)))-.5)
			*(1.0-smoothstep(.15,.62,length(fwidth(vec2(plane.x*64.0,plane.y*5.1)))));
		float brushed = mix(.96,1.04,resolved_cloud(plane*vec2(17.5,1.7),length(footprint*vec2(17.5,1.7))));
		float character = clamp(1.0 + .045*(weather-.5) + station_steel_finish.y*(.16*steel_grain+brushed-1.0),.90,1.10);
		float lobe_skew = 1.0;
		if (station_finish_detail) {
			int process = int(station_steel_finish.z);
			vec2 xy = plane;
			if (process==1) {
				// Pressed wall panels have directional tool marks, varying across each plate.
				float f = 1.0-smoothstep(.23,.63,length(fwidth(xy*vec2(4.6,46.0))));
				float hair = cloud(xy*vec2(4.6,46.0))-.5;
				character += .080*hair*f;
				finish_rough += .045*hair*f;
				lobe_skew = .72;
			} else if (process==2) {
				// The exposed edge is buffed, not rendered as a second bright material.
				float shape_wear = resolved_cloud(xy*vec2(1.3,16.5),length(footprint*vec2(1.3,16.5)));
				finish_rough = .096 + .031*shape_wear;
				character += .028*(shape_wear-.5);
				lobe_skew = 1.48;
			} else if (process==3) {
				// Fine mill marks run along the deck; main travel lanes are polished by traffic.
				float f = 1.0-smoothstep(.25,.64,length(fwidth(xy*vec2(39.0,2.3))));
				float line = cloud(xy*vec2(39.0,2.3))-.5;
				float lane = 1.0-smoothstep(1.65,3.40,min(abs(local_station.x),abs(local_station.z)));
				finish_rough += .063-.116*lane+.043*line*f;
				character += .052*line*f;
				lobe_skew = mix(.87,1.13,lane);
			} else if (process==4) {
				vec2 q = xy*41.0;
				float f = 1.0-smoothstep(.15,.60,length(fwidth(q)));
				float peen = lattice_hash(floor(q))-.5;
				character += .084*peen*f;
				finish_rough += .075 + .057*peen*f;
				lobe_skew = .61;
			} else if (process==5) {
				// A shallow crossed hone breaks up the ceiling's broad reflection.
				vec2 h = vec2(xy.x+xy.y,xy.x-xy.y);
				float f = 1.0-smoothstep(.20,.64,length(fwidth(h*18.0)));
				float pass_a = cloud(h*vec2(18.0,1.9))-.5;
				float pass_b = cloud(h*vec2(1.9,18.0))-.5;
				character += .053*(pass_a+pass_b)*f;
				finish_rough += .068+.036*(pass_a+pass_b)*f;
				lobe_skew = .85;
			}
		}
		vec3 tint = mix(vec3(.78,.87,.97),station_treatment_tint.rgb,station_treatment_tint.a);
		int coating = station_steel_coating;
		float coat_metal = .90;
		if (coating==1) {
			float patina = smoothstep(.54,.78,resolved_cloud(plane*.89,length(footprint*.89)))*(.29+.32*age);
			tint = mix(tint,vec3(.33,.46,.31),patina);
			finish_rough = .26 + .09*patina;
		} else if (coating==2) {
			finish_rough = .19 + .048*resolved_cloud(plane*vec2(2.2,19.0),length(footprint*vec2(2.2,19.0)));
		} else if (coating==3) {
			finish_rough = .27 + .033*resolved_cloud(plane*2.0,length(footprint*2.0));
		} else if (coating==4) {
			finish_rough = .135 + .027*resolved_cloud(plane*3.0,length(footprint*3.0));
		} else if (coating==5) {
			// View-stable thin-film bands on only the small bismuth fittings.
			float angle = 1.0-max(0.0,dot(eye,n));
			float hue_phase = 4.2*angle + .83*resolved_cloud(plane*3.0,length(footprint*3.0));
			vec3 film = .61 + .31*cos(vec3(.6,2.63,4.78)+hue_phase);
			tint = mix(tint,film,.68);
			finish_rough = .21;
		} else if (coating==6) {
			vec2 axis_uv = vec2(plane.x+plane.y,plane.x-plane.y)*18.0;
			vec2 weave = fract(axis_uv);
			float interlace = mod(floor(axis_uv.x)+floor(axis_uv.y),2.0);
			float direction = mix(weave.x,weave.y,interlace);
			float strand = smoothstep(.08,.39,direction)*(1.0-smoothstep(.61,.94,direction));
			float aa = 1.0-smoothstep(.15,.67,length(fwidth(axis_uv)));
			tint *= mix(1.0,.63+.63*strand,aa);
			finish_rough = .28 + (.075-.133*strand)*aa;
			coat_metal = .39; // visible laminated finish over the steel core
		}
		// Unified steel must retain the same sampled alloy's fine finish.
		// The preceding generic finish is replaced at full station weight,
		// so apply the atlas here too without introducing a second pigment.
		float alloy_grain = dot(hub_finish.tint,vec3(.2126,.7152,.0722));
		float alloy_relief = mix(1.0,clamp(alloy_grain*1.55,.72,1.18),cover*.65);
		ALBEDO = clamp(tint*value*character*alloy_relief,vec3(.0),vec3(1.0));
		float alloy_rough = (hub_finish.orm.g-.45)*cover*.16;
		ROUGHNESS = clamp(finish_rough + .20*age + abs(physical_wear)*.30+alloy_rough,.10,.54);
		METALLIC = coat_metal;
		SPECULAR = .68;
		// Mirror the main canopy and window banks through the local probe,
		// using only the existing fixtures' layout, not new visible lights.
		float pool = .0;
		float travel = (16.14-q.y)/(r.y+(r.y<0.0?-.001:.001));
		if (travel>.0) {
			vec2 hit = q.xz+r.xz*travel;
			float d = abs(length(hit/vec2(9.3,6.8))-1.0)*7.0;
			if (!training_steel) {
				pool += gaussian(d/(.24+ROUGHNESS*1.25))*.42;
			}
			pool += gaussian((abs(hit.x)-16.2)/(.45+ROUGHNESS*2.1))*.23*(1.0-smoothstep(10.0,15.0,abs(hit.y)));
		}
		vec3 glint_a = normalize((training_steel ? vec3(3.9,14.7,1.2) : vec3(14.0,12.8,7.0))-q);
		vec3 glint_b = normalize((training_steel ? vec3(-3.7,14.2,-3.0) : vec3(-18.0,12.8,-3.0))-q);
		float lobe = pow(max(0.0,dot(r,glint_a)),mix(84.0,14.0,clamp(ROUGHNESS*2.3,0.0,1.0))*lobe_skew) +
			pow(max(0.0,dot(r,glint_b)),mix(115.0,23.0,clamp(ROUGHNESS*2.3,0.0,1.0))*lobe_skew)*.68;
		float window = smoothstep(.26,.88,abs(r.z))*(1.0-smoothstep(.14,.93,abs(r.y)));
		float edge_facing = 1.0-clamp(dot(eye,n),0.0,1.0);
		float fresnel = .43+.57*edge_facing*edge_facing*edge_facing;
		vec3 lamps = mix(vec3(.73,.85,.99),vec3(1.0,.49,.14),station_steel_night);
		vec3 window_tint = mix(vec3(.73,.85,.99),vec3(.18,.25,.41),station_steel_night);
		vec3 reflected = (lamps*(pool+.29*lobe)+window_tint*.125*window)*fresnel*(training_steel ? .59 : 1.0);
		// Local fixture reflections inherit the colored finish, not the light's wavelength.
		vec3 reflection_tint = mix(vec3(1.0),normalize(tint)*1.59,station_treatment_tint.a*.85);
		ALBEDO = mix(underlying_albedo,ALBEDO,station_weight);
		ROUGHNESS = mix(underlying_roughness,ROUGHNESS,station_weight);
		METALLIC = mix(underlying_metallic,METALLIC,station_weight);
		SPECULAR = mix(underlying_specular,SPECULAR,station_weight);
		EMISSION += station_weight*(reflected*reflection_tint + mix(vec3(.049,.059,.071),vec3(.021,.020,.027),station_steel_night)*value*reflection_tint);
		EMISSION += station_weight*tint*.043*station_treatment_tint.a*mix(1.0,.27,station_steel_night);
	}

	// Pigment the ship, not the observer's light rig. Keep fine steel
	// detail and neutral reflected highlights without letting the indoor
	// reflection recipe wash the exterior back to silver.
	if (station_exterior_charcoal) {
		ALBEDO *= vec3(.33,.35,.36);
		ROUGHNESS = max(ROUGHNESS,.29);
		SPECULAR = min(SPECULAR,.44);
		EMISSION *= .45;
	} else if (station_arrival_rail_end > 0.0) {
		float blend = smoothstep(station_arrival_rail_end-2.3,
			station_arrival_rail_end-.13,arrival_rail_y);
		ALBEDO *= mix(vec3(1.0),vec3(.23,.24,.25),blend);
		ROUGHNESS = mix(ROUGHNESS,max(ROUGHNESS,.52),blend);
		SPECULAR = mix(SPECULAR,min(SPECULAR,.34),blend);
		METALLIC = mix(METALLIC,min(METALLIC,.60),blend);
		EMISSION *= mix(1.0,.45,blend);
	}
	// The walkable skybridge roof is painted steel rather than a mirror.
	// Retain the authored texture, but keep sky reflections from driving
	// the entire surface between saturated blue and near black.
	if (station_bridge_matte) {
		float value = dot(ALBEDO,vec3(.2126,.7152,.0722));
		ALBEDO = mix(vec3(value),ALBEDO,.15);
		ALBEDO = max(ALBEDO,vec3(.045));
		METALLIC = min(METALLIC,.16);
		ROUGHNESS = max(ROUGHNESS,.74);
		SPECULAR = min(SPECULAR,.19);
		EMISSION = vec3(dot(EMISSION,vec3(.2126,.7152,.0722))*.20);
	}

}
