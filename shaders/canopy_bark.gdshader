shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/world_material_cohesion.gdshaderinc"

global uniform float crackshot_basin_motion_seconds;
uniform float flora_time = -1.0;
uniform bool museum_preview = false;
// World instances share a pause-aware clock; museum previews keep TIME.
uniform bool use_environment_clock = false;
// One mipmapped tap contains tangent relief (RG) and fissure pigment (B).
// Keep this data linear; RGB is not a display-color image.
uniform sampler2D bark_relief : filter_linear_mipmap_anisotropic, repeat_disable;
varying float bark_phase;
varying flat float bark_kind;
varying flat vec2 bark_scale;
#include "res://shaders/basin_foliage_motion.gdshaderinc"
#include "res://shaders/basin_leaf_detail.gdshaderinc"

varying vec3 leaf_rest_world;
varying vec3 botanical_world;
varying flat float leaf_eye_room;

varying vec2 earth_at;
varying float earth_bark_height;

void vertex() {
	earth_at = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	earth_bark_height = VERTEX.y;
	leaf_rest_world = vec3(0.0);
	botanical_world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	leaf_eye_room = (!museum_preview && use_environment_clock) ? basin_eye_room_active(eye) : 0.0;
	// Per-tree offsets preserve the cylinder seam and avoid copied scars.
	bark_kind=UV2.y;
	// Whole-number around-trunk repeats join at the seam. Tying the length
	// to actual tree height keeps the grain from smearing up tall trunks.
	bark_scale = vec2(clamp(floor(length(MODEL_MATRIX[0].xz)*.39+.5),1.0,4.0),
		clamp(length(MODEL_MATRIX[1].xyz)*.105,0.85,2.15));
	bark_phase=fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.411,.615)))*1991.37);
	// Individual crowns keep their trunk and branch joins. The inert
	// rest pose varies only out on the leaves, never at their socket.
	if (!museum_preview && use_environment_clock && UV.x < -2.9) {
		float flex = smoothstep(.10,1.0,UV.y)*smoothstep(.18,.59,VERTEX.y);
		float fork = fract(sin(dot(MODEL_MATRIX[3].xz,vec2(.201,-.434)))*7319.);
		vec2 growth = vec2((bark_phase-.5)*.105,(fork-.5)*.096);
		VERTEX.xz += flex*growth;
		VERTEX.y += (fork-.5)*.064*flex;
	}
	if (!museum_preview) {
		if (use_environment_clock && crackshot_leaf_shot_end.w > 0.0 && UV.x < -2.9) {
			leaf_rest_world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
		}
		basin_bend_foliage(VERTEX,NORMAL,MODEL_MATRIX,clamp(1.0-COLOR.a,0.0,1.0),
			1.0,UV2.x,flora_time<0.0 ? (use_environment_clock ? crackshot_basin_motion_seconds : TIME) : flora_time, use_environment_clock, eye, leaf_eye_room);
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = .88;
	METALLIC = 0.0;
	SPECULAR = .50;
	BACKLIGHT=vec3(0.0);
	if (UV.x < -2.9) {
		if (basin_eye_room_clip(VERTEX,FRAGCOORD.xy,leaf_eye_room)) { discard; }
		float depth = length(VERTEX);
		if (!museum_preview && use_environment_clock && crackshot_leaf_shot_end.w > 0.0) {
			vec2 puncture = basin_leaf_puncture(leaf_rest_world,UV,depth);
			if (puncture.x > .5) { discard; }
			ALBEDO *= 1.0 - puncture.y*.43;
		}
		vec2 leaf = basin_leaf_detail(UV,depth);
		if (!museum_preview && use_environment_clock && depth<29.0) {
			NORMAL=basin_leaf_vein_normal(UV,normalize(NORMAL),VERTEX,depth,.71);
		}
		if (!museum_preview && use_environment_clock) {
			float blade_tip = smoothstep(.28,.98,UV.y);
			float amber = .52 + .48*blade_tip;
			BACKLIGHT = ALBEDO*vec3(1.15,1.0,.74)*(.10+.22*blade_tip)*amber;
		}
		if (!museum_preview && use_environment_clock) {
			vec2 leaf_uv = vec2(-UV.x-3.0,UV.y);
			float wing = abs(leaf_uv.x-.5);
			float phased = dot(floor(botanical_world.xz*.25),vec2(.177,.381));
			float marbling = sin(leaf_uv.x*12.0+leaf_uv.y*5.8+phased)*
				sin(leaf_uv.y*15.2-wing*12.1-phased);
			float fine = 1.0-smoothstep(.06,.24,max(fwidth(leaf_uv.x),fwidth(leaf_uv.y)));
			float lip = smoothstep(.31,.49,wing);
			float young = smoothstep(.44,.97,leaf_uv.y);
			vec3 shade = mix(vec3(.60,.71,.71),vec3(1.17,1.10,.90),young);
			float vein = exp(-32.0*wing)*fine;
			ALBEDO *= shade*(1.0+.29*marbling*fine-.22*lip*fine+.25*vein);
			vec2 sediment = field_sediment(botanical_world.xz);
			ALBEDO = field_mineral_coat(ALBEDO,sediment,.18+.39*lip*(1.0-young),.76);
		}

		vec2 blade = vec2(-UV.x-3.0,UV.y);
		vec2 footprint = fwidth(blade);
		float side = abs(blade.x-.5);
		// Broad pigment survives at bridge viewing distance. Fine pores and
		// forked veins fade with the projected leaf size, not just distance.
		float readable = 1.0-smoothstep(.045,.15,max(footprint.x,footprint.y));
		float venation = 1.0-smoothstep(22.,96.,depth);
		float fork = blade.y*14.0-side*(3.4+side*7.5);
		float spread = max(.018,fwidth(fork));
		float branches = (1.0-smoothstep(.022,.068+spread,abs(fract(fork+.5)-.5))) *
			(1.0-smoothstep(.12,.37,spread)) * smoothstep(.08,.20,side);
		float margin = smoothstep(.31,.50,side);
		float pigment = sin(blade.y*16.0+blade.x*7.2)*sin(blade.x*8.4-blade.y*9.6);
		ALBEDO *= leaf.x*(1.0+.075*readable*pigment-.108*margin*readable-.097*branches*venation);
		ROUGHNESS = clamp(ROUGHNESS-leaf.y+.045*margin*readable-.033*branches*venation,.74,.96);
		if (!museum_preview && use_environment_clock) {
			vec2 earth = field_sediment(earth_at);
			float powder = smoothstep(.16,.63,blade.y)*(.24+.49*margin)*(.58+.42*earth.y);
			ALBEDO = field_mineral_coat(ALBEDO,earth,powder,.67);
			float luminance = dot(ALBEDO,vec3(.2126,.7152,.0722));
			ALBEDO = mix(ALBEDO,vec3(luminance)*vec3(1.07,1.,.91),powder*.28*crackshot_field_cohesion);
		}
	}
	// Bark sidewalls alone have wrapped positive UVs. Mapped foliage uses
	// its separate negative range; seed cores and trunk ends stay untextured.
	float detail = 1.0-smoothstep(37.0,108.0,length(VERTEX));
	if (UV.x>=0.0 && detail>.001) {
		vec2 original = UV*bark_scale + vec2(bark_phase,1.699*bark_phase);
		// A slow continuous phase warp breaks repeat ladders as the grain
		// winds around the tree, including across the authored UV seam.
		original.x += .073*sin(original.y*3.1+bark_phase*9.0)+.036*sin(original.y*7.4);
		original.y += .12*sin(UV.x*6.2831853+bark_phase*12.0);
		vec2 atlas_size = vec2(768.0,512.0);
		// Individual trees use one of three compatible grains, not only
		// different offsets in the exact same texture within a grove.
		float profile = mod(bark_kind+(bark_phase<.56 ? 0.0 : (bark_phase<.79 ? 1.0 : 5.0)),6.0);
		vec2 cell = vec2(mod(profile,3.0),floor(profile/3.0));
		// Tile-local wrapping with periodic gutters. Explicit gradients
		// avoid selecting a distant mip on a wrap seam.
		vec2 bark_uv = (cell*256.0+24.0+fract(original)*208.0)/atlas_size;
		vec2 uv_dx = clamp(dFdx(original)*208.0,vec2(-14.0),vec2(14.0))/atlas_size;
		vec2 uv_dy = clamp(dFdy(original)*208.0,vec2(-14.0),vec2(14.0))/atlas_size;
		vec3 relief = textureGrad(bark_relief,bark_uv,uv_dx,uv_dy).rgb;
		vec3 direction_x = dFdx(VERTEX);
		vec3 direction_y = dFdy(VERTEX);
		vec2 uv_x = dFdx(UV);
		vec2 uv_y = dFdy(UV);
		vec3 along = direction_x*uv_y.x-direction_y*uv_x.x;
		vec3 across = direction_x*uv_y.y-direction_y*uv_x.y;
		float polarity = uv_x.x*uv_y.y-uv_x.y*uv_y.x < 0.0 ? -1.0 : 1.0;
		vec3 n = normalize(NORMAL);
		vec3 t = across-n*dot(across,n);
		vec3 b = -along-n*dot(-along,n);
		t *= polarity*inversesqrt(max(dot(t,t),1e-14));
		b *= polarity*inversesqrt(max(dot(b,b),1e-14));
		vec2 bump = (relief.rg*2.0-1.0)*detail*1.68;
		NORMAL = normalize(n+t*bump.x+b*bump.y);
		float cork = relief.b;
		float body = smoothstep(.16,.86,cork);
		float pigment = mix(.68,1.34,body);
		vec3 mineral = mix(vec3(.082,.047,.020),vec3(.040,.062,.087),step(.5,mod(bark_kind+1.0,2.0)));
		vec3 limestone = mineral*.48*smoothstep(.60,.88,cork);
		ALBEDO = mix(COLOR.rgb,COLOR.rgb*pigment+limestone,detail);
		ROUGHNESS = mix(.88,.97-.22*body,detail);
		SPECULAR = mix(.50,.32,detail);
	}
	if (!museum_preview && use_environment_clock && UV.x>=0.0) {
		vec2 dust = field_sediment(earth_at);
		float contact = (1.0-smoothstep(.08,.40,earth_bark_height))*(.44+.56*dust.y);
		ALBEDO = field_mineral_coat(ALBEDO,dust,contact,.96);
		// Lichen hugs the shaded, low split bark and takes its mineral
		// tint from the same deposits as loose stone and the ground.
		float colony = smoothstep(.54,.78,field_sediment_noise(earth_at*.92)*.59+dust.y*.41);
		float lichen = contact*colony*(1.0-smoothstep(21.,66.,length(VERTEX)));
		vec3 lichen_tint = mix(vec3(.88,1.01,.85),vec3(1.09,1.14,.84),dust.x);
		ALBEDO *= mix(vec3(1.0),lichen_tint,lichen*.86);
		ROUGHNESS = mix(ROUGHNESS,max(ROUGHNESS,.95),contact*.31*crackshot_field_cohesion);
	}
}
