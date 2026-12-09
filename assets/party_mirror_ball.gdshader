shader_type spatial;
render_mode shadows_disabled, cull_disabled, fog_disabled;
uniform float palette_phase = 0.0;
uniform float surface_detail : hint_range(0.0,1.0) = 1.0;
uniform float ball_view_far = 0.0;
// The landmark LOD is separate from the physical globe. A
// shader-only landmark widens its angle after it would become subpixel.
uniform float landmark_deployed : hint_range(0.0, 1.0) = 1.0;
uniform bool folding_tiles = false;
uniform float unfold : hint_range(0.0,1.0) = 1.0;
uniform float shell_radius = 8.0;
uniform float packed_panel_scale = 1.0;
varying float far_detail;
varying vec3 closed_surface;
varying float plate_light;
varying vec3 sphere_radius_view;
vec3 turn_about(vec3 x,vec3 axis,float angle) {
	float co=cos(angle);
	return x*co+cross(axis,x)*sin(angle)+axis*dot(axis,x)*(1.0-co);
}
void vertex() {
	vec3 center=MODEL_MATRIX[3].xyz;
	vec3 local=VERTEX;
	closed_surface=VERTEX;
	// Keep the true curved color lighting independent of flat tile normals.
	sphere_radius_view=(MODELVIEW_MATRIX*vec4(VERTEX,0.0)).xyz;
	plate_light=1.0;
	if (folding_tiles && unfold>=1.0) {
		// The settled globe keeps its authored geometry and flat plate normals.
		// Do not run the packed-panel rotation for every vertex on every frame.
		NORMAL=normalize(CUSTOM0.xyz);
	} else if (folding_tiles) {
		vec3 tile_center=CUSTOM0.xyz;
		float sequence=CUSTOM0.w;
		vec3 packed=CUSTOM1.xyz;
		vec3 normal=normalize(tile_center);
		vec3 up=vec3(0.0,1.0,0.0);
		vec3 raw_axis=cross(normal,up);
		vec3 axis=length(raw_axis)>.001?normalize(raw_axis):vec3(1.0,0.0,0.0);
		// Most plates open first; the pentagonal top layer locks last.
		float p=smoothstep(0.0,1.0,clamp((unfold-sequence*.23)/.77,0.0,1.0));
		float folded_angle=acos(clamp(normal.y,-1.0,1.0))*(1.0-p);
		vec3 fan=normal; fan.y=0.0;
		// Nested plates telescope outward only after the hatch has cleared.
		float panel_scale=mix(packed_panel_scale,1.0,p);
		local=mix(packed,tile_center,p)+turn_about((VERTEX-tile_center)*panel_scale,axis,folded_angle)+fan*(sin(p*3.14159265)*min(12.0,shell_radius*.14));
		NORMAL=turn_about(normal,axis,folded_angle);
		plate_light=.70+.30*p;
	}
	vec3 world_vertex=(MODEL_MATRIX*vec4(local,1.0)).xyz;
	float distance_to_center=length(center-CAMERA_POSITION_WORLD);
	float near_radius=length(MODEL_MATRIX[0].xyz)*shell_radius;
	float landmark_blend=smoothstep(650.0,1350.0,distance_to_center)*landmark_deployed;
	float radius=max(near_radius,distance_to_center*0.0125);
	float expansion=mix(1.0,radius/max(0.01,near_radius),landmark_blend);
	vec4 projected_view=VIEW_MATRIX*vec4(center+(world_vertex-center)*expansion,1.0);
	float center_depth=-(VIEW_MATRIX*vec4(center,1.0)).z;
	// Keep the native depth whenever the viewing range allows it, so
	// ordinary foreground geometry still covers the lit globe.
	if (ball_view_far>0.0 && center_depth>0.0) {
		projected_view.xyz*=min(1.0,ball_view_far*0.90/(center_depth+radius));
	}
	POSITION=PROJECTION_MATRIX*projected_view;
	// Preserve detail on large spheres while they still occupy a substantial
	// angle. The original small decoration retains its old thresholds.
	float detail_scale=max(1.0,near_radius/80.0);
	far_detail=smoothstep(550.0*detail_scale,1500.0*detail_scale,distance_to_center);
}
// Stylized geographic silhouettes in equirectangular UV coordinates.
float continent_distance_squared(vec2 p,vec2 center,vec2 radii,float tilt) {
	vec2 q=p-center;
	q.x=fract(q.x+0.5)-0.5;
	q=mat2(vec2(cos(tilt),sin(tilt)),vec2(-sin(tilt),cos(tilt)))*q;
	vec2 scaled=q/radii;
	return dot(scaled,scaled);
}
// A broad moving highlight still reads as polished mirror tile, but it
// must not be driven by off-surface 12-energy reflection projectors.
// Those lights cast the show onto the rest of the world.
vec3 folding_globe_gloss(vec3 plate_normal, vec3 curved_normal, vec3 viewer,
		vec3 rainbow, vec3 map_light, float coverage, float stage) {
	// Normal follows the actual plate while opening, then gently picks
	// up the curvature of the deployed Earth without removing real seams.
	vec3 normal=normalize(mix(plate_normal,curved_normal,smoothstep(.76,1.0,stage)*.91));
	float sweep=palette_phase*6.2831853;
	vec3 key=normalize(vec3(.37*cos(sweep),.41+.09*sin(sweep),1.0));
	float reflected=max(0.0,dot(normal,normalize(viewer+key)));
	float gloss=.13*smoothstep(.54,.97,reflected)+.17*pow(reflected,24.0);
	float map_peak=max(map_light.r,max(map_light.g,map_light.b));
	return mix(vec3(.78,.88,1.0),rainbow,.16)*gloss*coverage*(1.0-clamp(map_peak,0.0,1.0));
}
void fragment() {
	vec2 globe_uv=UV;
	if (folding_tiles) {
		vec3 q=normalize(closed_surface);
		globe_uv=vec2(fract(.5+atan(q.z,q.x)/6.2831853),acos(clamp(q.y,-1.0,1.0))/3.14159265);
	}
	// Only the near nonfolding fixture needs the quantized geographic UV.
	vec2 p=globe_uv;
	if (!folding_tiles && far_detail<1.0) {
		p=mix((floor(globe_uv*vec2(48.0,24.0))+0.5)/vec2(48.0,24.0),UV,far_detail);
	}
	// The coastline perturbation is identical for all seven silhouettes.
	float coast=.085*sin(p.x*127.0+p.y*43.0)+.066*sin(p.y*89.0-p.x*59.0);
	float shore_squared=continent_distance_squared(p,vec2(.21,.31),vec2(.11,.16),-.48);
	shore_squared=min(shore_squared,continent_distance_squared(p,vec2(.30,.64),vec2(.067,.19),.30));
	shore_squared=min(shore_squared,continent_distance_squared(p,vec2(.51,.33),vec2(.07,.09),-.2));
	shore_squared=min(shore_squared,continent_distance_squared(p,vec2(.54,.52),vec2(.08,.17),-.12));
	shore_squared=min(shore_squared,continent_distance_squared(p,vec2(.69,.32),vec2(.19,.14),.12));
	shore_squared=min(shore_squared,continent_distance_squared(p,vec2(.82,.71),vec2(.075,.075),-.24));
	shore_squared=min(shore_squared,continent_distance_squared(p,vec2(.34,.16),vec2(.045,.07),.15));
	// The common coast offset commutes with the minimum; only the nearest
	// silhouette needs a square root, including on the distant landmark.
	float shore=sqrt(shore_squared)+coast;
	// A single wide transition supplies both routes instead of a color
	// cutoff at the coast. The original land centers remain saturated.
	float land=1.0-smoothstep(.68,1.30,shore);
	float ice=max(1.0-smoothstep(.06,.13,p.y),smoothstep(.89,.96,p.y));
	vec3 earth=vec3(0.0);
	if (far_detail<1.0) {
		earth=mix(vec3(.035,.19,.52),vec3(.15,.48,.16),land);
		earth=mix(earth,vec3(.73,.85,.92),ice);
	}
	// Close views reveal geographic relief, coastal shelves and weather
	// on the actual unfolding plates. Fade the extra work out at range
	// so the distant landmark retains its original cheap silhouette.
	float detail=surface_detail*(1.0-far_detail);
	float terrain_relief=0.0;
	if (detail>.001) {
		float longitude=p.x*6.2831853;
		float latitude=p.y*3.14159265;
		float sin_latitude=sin(latitude);
		vec3 q=vec3(cos(longitude)*sin_latitude,cos(latitude),sin(longitude)*sin_latitude);
		float ridge_base=1.0-abs(sin(dot(q,vec3(21.0,13.0,17.0))+sin(dot(q,vec3(7.0,-11.0,5.0)))*1.5));
		float ridge_squared=ridge_base*ridge_base;
		float ridge=ridge_squared*ridge_squared;
		float grain=sin(dot(q,vec3(97.0,61.0,-83.0)))*sin(dot(q,vec3(-72.0,113.0,46.0)));
		terrain_relief=land*(ridge*.72+grain*.12);
		float arid=land*smoothstep(.35,.68,sin(q.x*12.0+q.z*7.0)*cos(q.y*9.0))*(1.0-ice);
		vec3 detailed=mix(earth,vec3(.45,.35,.15),arid*.60);
		detailed=mix(detailed,vec3(.52,.54,.45),land*ridge*.42*(1.0-ice));
		float shelf=(1.0-smoothstep(.04,.55,abs(land-.50)))*(1.0-ice);
		detailed=mix(detailed,vec3(.055,.39,.43),shelf*.43);
		detailed*=1.0+grain*.12+terrain_relief*.18;
		float wisps=sin(dot(q,vec3(28.0,13.0,19.0))+2.5*sin(dot(q,vec3(7.0,19.0,-9.0))))*.60+sin(dot(q,vec3(-37.0,11.0,26.0)))*.40;
		float clouds=smoothstep(.48,.86,wisps)*.38;
		detailed=mix(detailed,vec3(.80,.87,.94),clouds);
		earth=mix(earth,detailed,detail);
	}
	// At landmark scale preserve geographic contrast. Once the blend is
	// complete, no tile hash, palette trigonometry, or seam math is needed.
	vec3 landmark_light=mix(vec3(.025,.23,.73),vec3(.14,.73,.14),land);
	landmark_light=mix(landmark_light,vec3(.68,.84,1.0),ice);
	// Fade the saturated map into a shared blue haze where the curved
	// limb turns away. Do not change alpha or depth: terrain and beams
	// must still occlude, or be occluded by, the same physical planet.
	float sphere_facing=max(0.0,dot(normalize(sphere_radius_view),normalize(VIEW)));
	float globe_face=smoothstep(.02,.56,sphere_facing);
	vec3 limb_glow=mix(vec3(.028,.10,.21),vec3(.065,.23,.36),globe_face);
	landmark_light=mix(limb_glow,landmark_light,mix(.38,1.0,globe_face));
	float sphere_shade=mix(.48,1.45,smoothstep(0.0,.82,sphere_facing));
	if (far_detail>=1.0) {
		// Keep geographic emission independent of the proxy's artificial depth.
		ALBEDO=vec3(0.0);
		METALLIC=0.0;
		ROUGHNESS=0.85;
		SPECULAR=0.0;
		EMISSION=landmark_light*sphere_shade*plate_light;
	} else {
		vec3 surface_tone=mix(limb_glow,earth,mix(.34,1.0,globe_face));
		vec2 tiles=globe_uv*(folding_tiles?vec2(80.0,40.0):vec2(48.0,24.0));
		vec2 edge=abs(fract(tiles)-0.5);
		float tile=1.0-smoothstep(0.455,0.49,max(edge.x,edge.y));
		vec2 tile_id=floor(tiles);
		float shade=fract(sin(dot(tile_id,vec2(12.9898,78.233)))*43758.5453);
		float hue=palette_phase+tile_id.x/48.0+tile_id.y/72.0;
		vec3 rainbow=0.55+0.45*cos(6.2831853*(hue+vec3(0.0,0.6666667,0.3333333)));
		vec3 silver=surface_tone*mix(.70,1.30,shade);
		vec3 tiled_albedo=mix(vec3(0.035),mix(silver,rainbow,0.22),tile);
		ALBEDO=tiled_albedo*(1.0-far_detail);
		METALLIC=mix(0.85,0.0,far_detail);
		SPECULAR=mix(0.5,0.0,far_detail);
		ROUGHNESS=mix(clamp(mix(0.68,0.17,tile)+terrain_relief*detail*.24,0.10,0.90),0.85,far_detail);
		vec3 mirror_light=mix(surface_tone,rainbow,mix(.11,.24,globe_face))*tile*1.10*(1.0+terrain_relief*detail*.16);
		if (folding_tiles) {
			// A black zero-specular receiver prevents nearby colored beam and
			// reflection lights from clipping whole tiles. The independent
			// geographic emission, tiled seams and proxy depth are unchanged.
			ALBEDO=vec3(0.0);
			METALLIC=0.0;
			SPECULAR=0.0;
			mirror_light+=folding_globe_gloss(normalize(NORMAL),normalize(sphere_radius_view),
				normalize(VIEW),rainbow,mirror_light,tile,unfold);
		}
		EMISSION=mix(mirror_light,landmark_light*sphere_shade,far_detail)*plate_light;
	}
}
