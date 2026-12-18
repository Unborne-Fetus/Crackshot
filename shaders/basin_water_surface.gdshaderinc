// Optical surface only. Regular alpha compositing transmits the already
// drawn bed, without a scene color copy, depth sample, or second camera.
// Physical depth is interpolated from the identical terrain triangles.
#ifdef BASIN_OFFSHORE_BLEND
uniform vec4 offshore_bounds;
#endif
uniform float coast_edge_x = -5089.273;
global uniform float crackshot_basin_motion_seconds;
uniform float water_time = -1.0;
uniform float optical_clarity : hint_range(0.0,1.0) = 1.0;
uniform float wilderness_water_finish : hint_range(0.0,1.0) = 0.0;
uniform vec4 wilderness_water_protection=vec4(0.0);
global uniform vec4 crackshot_basin_water_sun;
global uniform vec4 crackshot_basin_water_sky;
global uniform float crackshot_wilderness_wetness;
uniform vec4 disturbance_events[6];
uniform float disturbance_clock = 0.0;
uniform float disturbance_until = -1.0;
varying vec2 surface_at;

#include "res://shaders/basin_ripple_field.gdshaderinc"

float coast_bottom_depth(vec2 p) {
	// Match OpenWorld._west_shelf_depth's depth at the exact tile/plane join.
	float lat = -191.5-p.y;
	float taper = smoothstep(0.0,184.0,lat)*(1.0-smoothstep(1050.0,1450.0,lat));
	float width = (101.0+sin((lat-505.0)*.015)*15.0+sin(lat*.042)*4.4)*taper;
	return max(0.0,width*.1596*taper);
}

// xy = slope, z = narrowly highlighted crest. A compact wave packet
// expands in world space and decays before its ring buffer slot can roll.
vec3 basin_contact_waves(vec2 p) {
	vec3 combined = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		vec4 contact = disturbance_events[i];
		float age = disturbance_clock - contact.z;
		if (contact.w < .01 || age < 0.0 || age >= 1.95) {
			continue;
		}
		vec2 radial = p-contact.xy;
		float speed = mix(1.80,3.05,smoothstep(.55,1.30,contact.w));
		float radius = .11 + age*speed;
		float width = .46 + age*.39;
		float radius_hi = radius+width;
		float distance2 = dot(radial,radial);
		float radius_lo = max(0.0,radius-width);
		if (distance2 > radius_hi*radius_hi || distance2 < radius_lo*radius_lo) {
			continue;
		}
		float distance_at = sqrt(distance2);
		float phase = (distance_at-radius)/width;
		float envelope = max(0.0,1.0-phase*phase);
		float decay = (1.0-smoothstep(.40,1.95,age))*smoothstep(0.0,.10,age);
		float wave = sin(phase*5.65);
		float height = envelope*envelope*decay*contact.w;
		combined.xy += radial/max(distance_at,.11)*wave*height*.31;
		combined.z += (1.0-smoothstep(0.0,1.0,abs(phase)))*height*.85;
	}
	return combined;
}

void vertex() {
	surface_at = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

void fragment() {
	vec2 p = surface_at;
	float t = water_time < 0.0 ? crackshot_basin_motion_seconds : water_time;
	float distance_view = length(VERTEX);
	float footprint = length(fwidth(p));
	float resolved = (1.0-smoothstep(.15,1.32,footprint))*(1.0-smoothstep(120.0,340.0,distance_view));
	float depth_here = max(0.0,UV.x);
#ifdef BASIN_OFFSHORE_BLEND
	float open_ocean = smoothstep(0.0,440.0,coast_edge_x-p.x);
	depth_here = mix(coast_bottom_depth(p),31.0,open_ocean);
#else
	// On the last twenty metres of a wet coastal tile, lerp only the data
	// used for transmission to the matching offshore value. Geometry,
	// swells and wave phases all retain their exact continuous positions.
	float seam = 1.0-smoothstep(0.0,20.0,max(0.0,p.x-coast_edge_x));
	if (seam > .001) {
		depth_here = mix(depth_here,coast_bottom_depth(p),seam*smoothstep(.45,2.25,depth_here));
	}
#endif
	vec4 ripple = vec4(0.0,0.0,.50,0.0);
	if (resolved > .001) {
		ripple = basin_ripple_field(p,t);
	}
	vec3 eye = normalize(mat3(INV_VIEW_MATRIX)*normalize(VIEW));
	vec2 slope = ripple.xy * resolved;
	// Hand the unresolved fine ripples over to much longer swells.
	// Both water meshes use the same world-space phase, so their join
	// remains continuous. Filter the broad waves independently to avoid
	// aliasing at grazing angles; nearby clarity and contact waves remain.
	float swell_visibility = (1.0-resolved)*(1.0-smoothstep(2.5,14.0,footprint))*(1.0-smoothstep(900.0,1600.0,distance_view));
	float swell_crest = 0.0;
	if (swell_visibility > .001) {
		vec2 main_axis = vec2(.60,.80);
		vec2 cross_axis = vec2(-.80,.60);
		float phase_a = dot(p,main_axis)*.115-t*.46;
		float phase_b = dot(p,cross_axis)*.171+t*.32;
		slope += (main_axis*(.034*cos(phase_a))+cross_axis*(.018*cos(phase_b)))*swell_visibility;
		swell_crest = (.68*sin(phase_a)+.32*sin(phase_b))*swell_visibility;
	}
	float ring = 0.0;
	if (disturbance_clock < disturbance_until && distance_view < 68.0 && depth_here > .008 && resolved > .05) {
		vec3 contact = basin_contact_waves(p);
		float contact_visibility = resolved*(1.0-smoothstep(33.0,68.0,distance_view));
		slope += clamp(contact.xy,vec2(-.70),vec2(.70))*contact_visibility;
		ring = min(1.0,contact.z)*contact_visibility;
	}
	vec3 face = normalize(vec3(-slope.x,1.0,-slope.y));
	float angle_cos = max(0.0,dot(face,eye));
	// Permit seeing the undersurface while swimming. Geometry is still
	// a flat, non-colliding water layer at the actual gameplay waterline.
	if (eye.y < 0.0) {
		face = -face;
		angle_cos = max(0.0,dot(face,eye));
	}
	float grazing = clamp(1.0-angle_cos,0.0,1.0);
	float edge2 = grazing*grazing;
	float fresnel = .021 + .979*edge2*edge2*grazing;
	vec3 reflected = reflect(-eye,face);
	vec2 keep = max(wilderness_water_protection.xy-p,p-wilderness_water_protection.zw);
	float nature = wilderness_water_finish*smoothstep(16.0,68.0,max(keep.x,keep.y));
	float active_sky=clamp(crackshot_basin_water_sky.w,0.0,1.0)*nature;
	vec3 actual_sun = normalize(crackshot_basin_water_sun.xyz+vec3(.0001,0.,0.));
	vec3 sun = mix(vec3(-.30,.64,-.73),actual_sun,active_sky);
	float sun_energy=mix(1.0,crackshot_basin_water_sun.w,active_sky);
	float day=mix(1.0,smoothstep(.14,.87,sun_energy),active_sky);
	float sun_alignment = max(0.0,dot(reflected,sun));
	float high_sky = smoothstep(-.02,.76,reflected.y);
	// A small cool rim and selective warm glints from the same direction
	// as the existing sky's sun. Do not repaint or sample the sky shader.
	vec3 reflection = mix(vec3(.48,.59,.62),vec3(.23,.38,.49),high_sky);
	reflection *= mix(vec3(.44,.55,.74),vec3(1.0),day);
	reflection *= mix(vec3(1.0),mix(vec3(.79),crackshot_basin_water_sky.rgb*1.17,.43),active_sky);
	reflection += vec3(.28,.17,.08)*pow(sun_alignment,16.0)*sun_energy;
	// A restrained moving highlight on the long crests keeps the middle
	// distance alive without changing transmission, shoreline or opacity.
	reflection += vec3(.045,.053,.057)*swell_crest;
	float sun_pool = pow(sun_alignment,mix(68.0,152.0,resolved));
	float broken_rib = smoothstep(.58,.97,ripple.z+abs(ripple.w)*.052);
	float glint = sun_pool*(.73+.66*broken_rib*resolved);
	glint += resolved * broken_rib * smoothstep(.80,.997,sun_alignment)*.026;
	glint *= clamp(sun_energy,.08,1.18);
	// Sparse lace gathers and breaks where depth puts ripples near the
	// bank. Keep the wet sand visible under it, and don't draw a stripe
	// across the shoreline or add a second reflected scene.
	float shallows=smoothstep(.046,.16,depth_here)*(1.0-smoothstep(.33,.61,depth_here));
	float swash=sin(dot(p,vec2(.54,.262))+t*.58+ripple.z*3.1);
	float stitch=cos(dot(p,vec2(-.61,.88))-t*.77+ripple.w*.5);
	float foam=nature*shallows*resolved*smoothstep(.53,.95,.55*swash+.30*stitch+.39*ripple.z)
		*mix(.66,1.0,crackshot_wilderness_wetness);
	if (eye.y<0.0) { foam=0.0; }

	// Near normal incidence, a 0.5 m shallow transmits most of the bed.
	// Longer optical paths progressively absorb light; they don't turn
	// milky at head-on angles or invent a hard painted coastal contour.
	float travel = min(43.0,depth_here/max(angle_cos,.28));
	float transmittance = exp(-travel*.086)*optical_clarity;
	vec3 scatter = mix(vec3(.125,.195,.220),vec3(.057,.110,.137),smoothstep(1.25,15.0,depth_here));
	float transmitted = transmittance*(1.0-fresnel);
	float alpha = clamp(1.0-transmitted+glint*.09+ring*.055+foam*.20, .003, 1.0);
	vec3 fluid = scatter*(1.0-transmittance)*(1.0-fresnel)
		+ reflection*fresnel + vec3(1.23,.97,.70)*glint*.55
		+ vec3(.39,.49,.53)*ring*.073 + vec3(.77,.85,.84)*foam*.13*mix(.47,1.0,day);
	ALBEDO = fluid/max(alpha,.018);
	// Land occludes the flat surface normally. The last centimetres
	// feather only the optical response to prevent a drawn shoreline.
	float wet = smoothstep(.005,.11,depth_here);
#ifdef BASIN_OFFSHORE_BLEND
	float border = min(p.x-offshore_bounds.x,min(p.y-offshore_bounds.z,offshore_bounds.w-p.y));
	vec4 far_point = INV_PROJECTION_MATRIX*vec4(0.0,0.0,CLIP_SPACE_FAR,1.0);
	float far_m = abs(far_point.z)/max(abs(far_point.w),.000001);
	float distance_fade = smoothstep(.65,.94,-VERTEX.z/max(far_m,300.0));
	float border_fade = 1.0-smoothstep(0.0,360.0,border);
	float shore_fade = smoothstep(280.0,520.0,offshore_bounds.y-p.x);
	vec3 ray_world = mat3(INV_VIEW_MATRIX)*normalize(VERTEX);
	float horizon_fade = 1.0-smoothstep(.0025,.030,abs(ray_world.y));
	wet *= 1.0-max(max(distance_fade,border_fade),horizon_fade)*shore_fade;
#endif
	ALPHA = alpha * wet;
}
