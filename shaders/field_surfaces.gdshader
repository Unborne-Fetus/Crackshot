shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://shaders/world_material_cohesion.gdshaderinc"

uniform vec4 paint : source_color = vec4(1.0);
uniform int finish = 0; // 0 painted metal, 1 cast masonry, 2 tunnel liner, 3 glass, 4 paving.
uniform bool instanced_color = false;
uniform bool exterior_cohesion = false;
uniform bool district_variants = false;
varying flat vec2 district_atlas;
uniform float architectural_scale : hint_range(0.0, 1.0) = 1.0;
varying vec3 world_at;
varying float weather_local_y;
varying vec3 world_normal;
varying flat vec3 bore_axes;
varying vec2 bore_planes;

uniform int surface_material_id = -1;
uniform float surface_material_mix : hint_range(0.0, 1.0) = .76;
uniform float surface_material_scale : hint_range(.015, 16.0) = .51;

#include "res://shaders/world_surface_wear.gdshaderinc"
#include "res://shaders/surface_library.gdshaderinc"

float field_hash(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract(p.x * p.y);
}

float field_mottle(vec2 p) {
	vec2 cell = floor(p);
	vec2 blend = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(field_hash(cell),field_hash(cell+vec2(1.0,0.0)),blend.x),
		mix(field_hash(cell+vec2(0.0,1.0)),field_hash(cell+vec2(1.0,1.0)),blend.x),blend.y);
}

void vertex() {
	district_atlas = INSTANCE_CUSTOM.rg;
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	weather_local_y = VERTEX.y;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	if (finish == 2) {
		vec3 beam = MODEL_MATRIX[0].xyz;
		vec3 post = MODEL_MATRIX[1].xyz;
		vec3 run = MODEL_MATRIX[2].xyz;
		bore_axes = vec3(length(beam),length(post),length(run));
		// Same absolute metre station on either side of a streamed splice,
		// independent of a beam's centre or the tunnel's compass direction.
		vec2 forward = run.xz/max(length(run.xz),.0001);
		bore_planes = vec2(dot(world_at.xz,forward),dot(world_at.xz,vec2(-forward.y,forward.x)));
	}
}

void fragment() {
	if (finish == 2) {
		// The wide liner pieces are mineral aggregate cast into shuttered
		// bays. The original uniform painted-metal checker marked every
		// RHS brace, pipe and cast/ceiling panel with the same heavy seam.
		vec3 base = paint.rgb * (instanced_color ? COLOR.rgb : vec3(1.0));
		bool top = abs(world_normal.y)>.70;
		vec2 grain = vec2(bore_planes.x,(top ? bore_planes.y : world_at.y));
		float stain = field_mottle(grain*vec2(.26,.15));
		vec2 fine = grain*29.0;
		float dust = (field_hash(floor(fine))-.50)
			*(1.0-smoothstep(.16,.77,length(fwidth(fine))));
		bool bulkhead = bore_axes.y > 5.5 && bore_axes.z > 2.3;
		bool vault = bore_axes.x > 12.5 && bore_axes.z > 2.3;
		float hardware = .94 + stain*.064 + dust*.033;
		ALBEDO = base * hardware;
		ROUGHNESS = .72 + stain*.12;
		METALLIC = .22;
		SPECULAR = .26;
		if (bulkhead || vault) {
			// Dampen under-view roof to keep the frame glare under control.
			// Cast plates use construction lines aligned to the run, with
			// interrupted lifting points rather than thick tiled outlines.
			float row = bulkhead ? bore_planes.x : bore_planes.y;
			float cross = bulkhead ? world_at.y : bore_planes.x;
			vec2 mould = vec2(row/4.64,cross/(bulkhead ? 2.46 : 5.6));
			float aa = max(length(fwidth(mould)),.001);
			mould.x += floor(mould.y)*.267;
			vec2 bay = fract(mould);
			float lip = min(min(bay.x,1.0-bay.x),min(bay.y,1.0-bay.y));
			float snap_in = 1.0-smoothstep(.07,.21,aa);
			float joint = (1.0-smoothstep(.005,.005+aa,lip))*snap_in;
			float catch_light = (1.0-smoothstep(.004,.004+aa,abs(lip-.015)))*snap_in;
			vec2 tie_xy = vec2(abs(bay.x-.5),abs(bay.y-.5));
			float tie_dist = length(tie_xy-vec2(.40,.40));
			float tie = (1.0-smoothstep(.011,.011+aa,tie_dist))*snap_in;
			// Mineral tracks follow gravity rather than the wall's panel grid.
			vec2 roll = vec2(row*.64,cross*.16);
			float damp = field_mottle(roll+vec2(9.0,4.1));
			float chalk = smoothstep(.40,.79,damp)*smoothstep(.28,.78,stain);
			float window = 1.0-smoothstep(.19,1.18,length(fwidth(roll)));
			chalk *= window;
			vec3 aggregate = base * (bulkhead ? vec3(1.12,1.24,1.27) : vec3(.92,1.07,1.12));
			aggregate *= .96 + stain*.115 + dust*.117 - damp*.17*window;
			aggregate = mix(aggregate,base*vec3(1.44,1.42,1.34),chalk*.52);
			ALBEDO = aggregate*(1.0-joint*.21-tie*.24) + base*(catch_light*.10);
			ROUGHNESS = .90-stain*.043;
			METALLIC = .03;
			SPECULAR = .20;
		}
		float age = surface_wear(stain, .65);
		ALBEDO *= mix(vec3(1.0),vec3(.94,.87,.80),age);
		ROUGHNESS = min(1.0,ROUGHNESS + age*.10);
	} else {
		vec3 axis = abs(normalize(world_normal));
		bool horizontal = axis.y > max(axis.x, axis.z);
		vec2 plane = horizontal ? world_at.xz : (axis.x > axis.z ? world_at.zy : world_at.xy);
		vec2 size = vec2(3.1, 1.78);
		if (finish == 1) { size = vec2(2.1, 0.72); }
		if (finish == 3) { size = vec2(1.96, 1.48); }
		if (finish == 4) { size = vec2(6.1, 4.4); }
		vec2 coord = plane / size;
		if (finish == 1) { coord.x += 0.50 * mod(floor(coord.y), 2.0); }
		vec2 local = fract(coord);
		vec2 edge_pos = min(local, 1.0 - local);
		float edge = min(edge_pos.x, edge_pos.y);
		float pixel = max(length(fwidth(coord)), 0.0004);
		// Panel marks fade on chamfers. Texture grain stays continuous where
		// faces change projection; ribs should look shaped, not UV-seamed.
		float planar = smoothstep(.78,.98,max(axis.x,max(axis.y,axis.z)));
		float resolved = (1.0 - smoothstep(0.04, 0.17, pixel)) * planar;
		float seam = (1.0 - smoothstep(0.008, 0.008 + pixel, edge)) * resolved;
		float rim = (1.0 - smoothstep(0.003, 0.003 + pixel, abs(edge - 0.023))) * resolved;
		float bolt = (1.0 - smoothstep(0.009, 0.009 + pixel, length(edge_pos - vec2(0.055)))) * resolved;
		float dust = field_hash(floor(plane * 32.0)) - 0.50;
		dust *= 1.0 - smoothstep(0.15, 0.80, length(fwidth(plane * 32.0)));
		float patch = field_hash(floor(coord));
		// Weathering stays softly varied and matte. Avoid the old periodic
		// sine at shallow camera angles, which made walls read like fabric.
		vec3 mix_axis = axis*axis*axis*axis;
		mix_axis /= max(dot(mix_axis,vec3(1.0)),0.001);
		float stain = 0.0;
		if (mix_axis.x>.001) {
			stain += mix_axis.x*field_mottle(world_at.zy*vec2(.23,.11));
		}
		if (mix_axis.y>.001) {
			stain += mix_axis.y*field_mottle(world_at.xz*vec2(.23,.11));
		}
		if (mix_axis.z>.001) {
			stain += mix_axis.z*field_mottle(world_at.xy*vec2(.23,.11));
		}
		dust *= planar;
		patch = mix(.5,patch,planar);
		float weather = (0.93 + patch * 0.08 + dust * 0.075) * (0.94 + stain * 0.12);
		vec3 base = paint.rgb * (instanced_color ? COLOR.rgb : vec3(1.0));
		ALBEDO = base * (mix(0.98,weather,architectural_scale) * (1.0 - seam * 0.42 * architectural_scale)
			+ (rim * 0.105 + bolt * 0.115) * architectural_scale);
		ROUGHNESS = finish == 0 ? 0.57 + patch * 0.25 : 0.90;
		METALLIC = finish == 0 ? 0.18 : 0.03;
		SPECULAR = 0.37;
		float age = surface_wear(clamp(.54*patch+.42*stain+.14*seam,0.0,1.0), .79);
		ALBEDO *= mix(vec3(1.0), vec3(.82,.77,.69), age);
		ROUGHNESS = min(1.0,ROUGHNESS + age*.14);

		if (finish == 3) {
			float mir = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
			float lit = smoothstep(0.79, 0.92, patch) * (1.0 - seam);
			float sill = smoothstep(0.78, 0.81, local.y) * (1.0 - smoothstep(0.84, 0.88, local.y));
			ALBEDO = mix(base * vec3(0.40, 0.66, 0.75), vec3(0.29, 0.54, 0.62), 0.20 + mir * mix(.35,.64,architectural_scale));
			ALBEDO = mix(ALBEDO, vec3(0.11, 0.083, 0.063), seam * 0.83 * architectural_scale);
			ROUGHNESS = 0.26 + seam * 0.48 + (1.0 - architectural_scale) * .15;
			METALLIC = 0.29;
			ALBEDO *= mix(vec3(1.0),vec3(.84,.85,.81),age*.70);
			ROUGHNESS = min(1.0,ROUGHNESS + age*.14);
			EMISSION = vec3(0.14, 0.075, 0.029) * lit * (0.37 + 0.55 * sill);
		}
	}
	vec3 surface_axis = abs(normalize(world_normal));
	bool surface_top = surface_axis.y > max(surface_axis.x,surface_axis.z);
	bool surface_side = !surface_top && surface_axis.x > surface_axis.z;
	vec2 surface_plane = surface_top ? world_at.xz : (surface_side ? world_at.zy : world_at.xy);
	vec2 structure_uv = surface_plane * surface_material_scale;
	vec3 position_dx = dFdx(world_at)*surface_material_scale;
	vec3 position_dy = dFdy(world_at)*surface_material_scale;
	vec2 structure_dx = surface_top ? position_dx.xz : (surface_side ? position_dx.zy : position_dx.xy);
	vec2 structure_dy = surface_top ? position_dy.xz : (surface_side ? position_dy.zy : position_dy.xy);
	float strength = district_variants ? mix(surface_material_mix,.63,district_atlas.y) : surface_material_mix;
	int atlas_id = district_variants ? int(round(district_atlas.x*255.0))-1 : surface_material_id;
	float structure_visibility = (surface_book_planar(surface_axis) * (1.0-smoothstep(46.0,130.0,length(VERTEX)))) * strength;
	SurfaceFinish structure = surface_book_sample(structure_visibility > .001 ? atlas_id : -1,
		structure_uv,structure_dx,structure_dy);
	float cover = structure.coverage * structure_visibility;
	if (cover > .001) {
		float aging = surface_wear(clamp(.60 + (structure.orm.r-.5)*.60,0.0,1.0),.77);
		if (finish == 3) {
			// Glass can pick up the authored haze without losing night-lit
			// panes, frame borders or the original grazing highlight.
			ALBEDO = surface_book_tint(ALBEDO,structure.tint,cover*.61);
			ROUGHNESS = mix(ROUGHNESS,min(1.0,structure.orm.g+aging*.17),cover*.44);
		} else {
			ALBEDO = surface_book_tint(ALBEDO,structure.tint,cover);
			ROUGHNESS = mix(ROUGHNESS,min(1.0,structure.orm.g+aging*.14),cover*.72);
			METALLIC = mix(METALLIC,structure.orm.b*(1.0-aging*.46),cover*.56);
			AO = mix(1.0,structure.orm.r,cover*.58);
			NORMAL = surface_book_projected_normal(NORMAL,VIEW_MATRIX,surface_top,surface_side,structure.normal_xy,cover*.31);
		}
	}
	if (exterior_cohesion && finish!=3) {
		vec2 dust = field_sediment(world_at.xz);
		float seam_contact = 1.0-smoothstep(-.48,.23,weather_local_y);
		float shelf = smoothstep(.18,.93,world_normal.y);
		float hold = (.29+.47*seam_contact+.24*shelf)*(.46+.54*smoothstep(.24,.85,dust.y));
		float weathered = hold*crackshot_field_cohesion;
		ALBEDO = field_mineral_coat(ALBEDO,dust,hold,.96);
		if (finish==0 || finish==2) {
			// Oxide and grit veil the grazing highlight, most strongly
			// along the contact edge. Tops keep traces of the original metal.
			vec3 oxidized = ALBEDO*mix(vec3(.89,.95,.96),vec3(1.13,.94,.77),dust.x);
			float metal_value = dot(oxidized,vec3(.2126,.7152,.0722));
			vec3 matte_cast = vec3(metal_value)*mix(vec3(.91,1.,1.06),vec3(1.07,1.005,.89),dust.x);
			oxidized = mix(oxidized,matte_cast,.36+.21*seam_contact);
			ALBEDO = mix(ALBEDO,oxidized,weathered*.79);
			METALLIC = mix(METALLIC,METALLIC*.32,weathered);
			SPECULAR = mix(SPECULAR,.20,weathered*.86);
		}
		ROUGHNESS = mix(ROUGHNESS,max(ROUGHNESS,.91),weathered*.75);
	}
}
