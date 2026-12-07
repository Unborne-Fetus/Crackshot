// Shared by rigid-trunk canopy and soft understory. Foliage receives
// waves only where the placement code put roots in an authored waterbody.
// Instance tint alpha is a non-transparency channel: 1 land, 0 fully wet.
#include "res://shaders/basin_ripple_field.gdshaderinc"
global uniform vec4 crackshot_leaf_brush_body; // world feet + capsule height
global uniform vec4 crackshot_leaf_brush_tail; // short damped wake + strength

global uniform vec4 crackshot_leaf_shot_origin; // world origin + remaining strength
global uniform vec4 crackshot_leaf_shot_end; // end plus cosmetic puncture life

// One finite decorative line in rest-space, so a leaf keeps its
// small edge as it moves. No texture sampling, mesh or collision data.
vec2 basin_leaf_puncture(vec3 rest_at, vec2 uv_at, float view_distance) {
	float life = crackshot_leaf_shot_end.w;
	if (life <= 0.0 || view_distance > 19.0) {
		return vec2(0.0);
	}
	vec3 offset = rest_at - crackshot_leaf_shot_origin.xyz;
	vec3 ray = crackshot_leaf_shot_end.xyz - crackshot_leaf_shot_origin.xyz;
	float length_sq = dot(ray,ray);
	if (length_sq < .01) {
		return vec2(0.0);
	}
	float projected = dot(offset,ray);
	if (projected < 0.0 || projected > length_sq) {
		return vec2(0.0);
	}
	float along = projected * inversesqrt(length_sq);
	if (along < .62 || along > 18.0) {
		return vec2(0.0);
	}
	vec3 lateral = offset - ray * (projected / length_sq);
	float radius = mix(.032,.046,.5+.5*sin(uv_at.x*53.0+uv_at.y*49.0));
	radius *= life * (1.0-smoothstep(10.0,19.0,view_distance));
	if (radius < .0005) {
		return vec2(0.0);
	}
	float d2 = dot(lateral,lateral);
	float outer = radius*1.46;
	return vec2(float(d2 < radius*radius),
		(1.0-smoothstep(radius*radius,outer*outer,d2))*life);
}

vec2 basin_leaf_push(vec3 at, vec3 feet, float height, float radius, vec2 fallback) {
	vec2 radial = at.xz-feet.xz;
	float reach = length(radial);
	float vertical = 1.0-smoothstep(0.06,0.65,abs(at.y-clamp(at.y,feet.y+.18,feet.y+height)));
	vec2 away = radial + fallback * (1.0-smoothstep(0.0,.19,reach)) * .13;
	return away/max(length(away),.035) * vertical *
		(1.0-smoothstep(radius*.24,radius,reach));
}

// Qualify the main camera before making first-person rendering changes.
// The same global is driven by the body, and spectator cameras stay out.
float basin_eye_room_active(vec3 eye) {
	vec4 body = crackshot_leaf_brush_body;
	vec3 relative = eye - body.xyz;
	return float(body.w > 0.0 && dot(relative.xz,relative.xz) < .88*.88 &&
		relative.y > .25 && relative.y < body.w+.45);
}

// A large blade triangle may span the eye even when all three vertices
// are outside the brush. Remove only the tiny overlapping view volume;
// the projected pattern gives the cut edge a stable, soft transition.
bool basin_eye_room_clip_distance(float distance_sq, vec2 pixel, float enabled) {
	if (enabled < .5 || IN_SHADOW_PASS) {
		return false;
	}
	if (distance_sq >= .39*.39) {
		return false;
	}
	float edge = smoothstep(.30*.30,.39*.39,distance_sq);
	float dither = fract(52.9829189*fract(dot(floor(pixel),vec2(.06711056,.00583715))));
	return edge <= dither;
}

bool basin_eye_room_clip(vec3 at, vec2 pixel, float enabled) {
	return basin_eye_room_clip_distance(dot(at,at),pixel,enabled);
}

void basin_bend_foliage(inout vec3 p, inout vec3 n, mat4 model, float wet,
		float canopy, float authored_flex, float seconds, bool brush_enabled, vec3 eye, float eye_active) {
	// Both displacement and its vertical derivative are zero at the roots.
	// The unanimated canopy trunk is also used as the player collision proxy.
	float crown = clamp((p.y-.075)/.66,0.0,1.0);
	if (crown <= 0.0 || authored_flex <= 0.0) {
		return;
	}
	float envelope = mix(1.0,smoothstep(.17,.45,length(p.xz)),canopy);
	float local_flex = authored_flex*envelope;
	if (local_flex <= .0001) {
		return;
	}
	float flexibility = crown*crown*(3.0-2.0*crown)*local_flex;
	float lift_slope = 6.0*crown*(1.0-crown)*local_flex/.66;
	vec2 root = model[3].xz;
	vec2 x_basis = model[0].xz;
	vec2 z_basis = model[2].xz;
	float x_size_sq = max(dot(x_basis,x_basis),.0001);
	float z_size_sq = max(dot(z_basis,z_basis),.0001);
	float size = sqrt(max(x_size_sq,z_size_sq));
	// Wind fronts remain coherent across tiles and random yaw; small local
	// oscillations keep all tips from moving like a single rubber sheet.
	float flow = .64*sin(dot(root,vec2(.014,-.009))-seconds*.89)
		+.29*sin(dot(root,vec2(.083,.073))+seconds*1.41+.61*p.y);
	float side = .39*sin(dot(root,vec2(.061,-.073))-seconds*1.14+1.7*p.y);
	float amplitude = mix(clamp(size*.23,.075,.31),clamp(size*.042,.14,.61),canopy);
	vec2 drift = (vec2(.89,.456)*flow + vec2(-.456,.89)*side)*amplitude;
	float surface_bob = 0.0;
	float drift_limit = 1.24;
	if (wet > .001) {
		// Exactly the phase/position used by the already visible ripple
		// field. The weak slow cross-current never opens gaps at the root.
		vec4 waves = basin_ripple_field(root,seconds);
		vec2 wave_drift = waves.xy*3.75 + vec2(.57,.82)*((waves.z-.5)*.072+waves.w*.018);
		drift = mix(drift,wave_drift*mix(1.0,1.55,canopy),wet);
		surface_bob = wet*(waves.z-.5)*.025/(max(length(model[1].xyz),.01));
	}
	if (brush_enabled && crackshot_leaf_brush_body.w > 0.0 &&
			length(root-crackshot_leaf_brush_body.xz) < size*1.5+2.2) {
		// Per vertex, so a person at leaf height can brush aside a hanging
		// canopy frond without flexing the trunk or another branch above it.
		vec3 at = (model*vec4(p,1.0)).xyz;
		vec2 axis = crackshot_leaf_brush_body.xz-crackshot_leaf_brush_tail.xz;
		vec2 fallback = length(axis)>.025 ? normalize(axis) : vec2(0.0,1.0);
		float height = crackshot_leaf_brush_body.w;
		float radius = mix(1.19,1.78,canopy);
		vec2 contact = basin_leaf_push(at,crackshot_leaf_brush_body.xyz,height,radius,fallback);
		vec2 wake = basin_leaf_push(at,crackshot_leaf_brush_tail.xyz,height,radius, fallback);
		// Favor eye clearance only inside the player brush, not the
		// whole silhouette. Preserve the original wind/wake everywhere else.
		vec3 feet=crackshot_leaf_brush_body.xyz;
		float face_room=(1.0-smoothstep(.24,.66,length(at.xz-feet.xz))) *
			(1.0-smoothstep(.20,.66,abs(at.y-(feet.y+height*.88))));
		drift += (contact*(.96+.62*face_room) + wake*crackshot_leaf_brush_tail.w*.19);
		drift_limit += .32*face_room;
	}
	if (brush_enabled && crackshot_leaf_shot_origin.w > 0.0) {
		vec3 start = crackshot_leaf_shot_origin.xyz;
		vec3 ray = crackshot_leaf_shot_end.xyz - start;
		vec3 root_world = model[3].xyz;
		float length_sq = max(.01,dot(ray,ray));
		float nearest_root = clamp(dot(root_world.xz-start.xz,ray.xz)/max(.01,dot(ray.xz,ray.xz)),0.0,1.0);
		if (length((root_world-start-ray*nearest_root).xz) < size*1.5+1.0) {
			vec3 at = (model*vec4(p,1.0)).xyz;
			float t = clamp(dot(at-start,ray)/length_sq,0.0,1.0);
			vec3 separation = at-start-ray*t;
			float proximity = 1.0-smoothstep(.10,.82,length(separation));
			vec2 pushed = separation.xz + ray.xz*inversesqrt(length_sq)*.23;
			drift += pushed/max(length(pushed),.025)*proximity*crackshot_leaf_shot_origin.w*.54;
		}
	}
	// X/Z basis is orthogonal for existing flora transforms, including the
	// non-uniform height scale. Preserve actual metres and existing yaw.
	drift *= min(1.0,drift_limit/max(.001,length(drift)));
	// Give flexible tips a gentle extra splay as they reach the actual eye,
	// after the body, wind and ripple terms have chosen their displacement.
	vec2 eye_root_delta = root-eye.xz;
	float eye_root_limit = size*1.5+1.0;
	if (brush_enabled && eye_active > .5 && dot(eye_root_delta,eye_root_delta)<eye_root_limit*eye_root_limit) {
		vec3 here = (model*vec4(p,1.0)).xyz;
		vec3 predicted = here + vec3(drift.x*flexibility,surface_bob*length(model[1].xyz)*flexibility,drift.y*flexibility);
		vec2 radial = predicted.xz-eye.xz;
		float reach = length(radial);
		float strength = (1.0-smoothstep(.19,.62,reach))*
			(1.0-smoothstep(.25,.60,abs(predicted.y-eye.y)));
		vec2 root_bias = eye_root_delta;
		root_bias /= max(length(root_bias),.14);
		vec2 away=radial+root_bias*.16*(1.0-smoothstep(.03,.23,reach));
		// The added splay cannot exceed the existing batch's cull margin.
		// Leave a stronger legacy brush vector alone instead of clipping
		// its motion just because the first-person view became active.
		float headroom = max(0.0,1.42/max(flexibility,.01)-length(drift));
		drift += min(.46*strength,headroom)*away/max(.05,length(away));
	}
	vec2 bend = vec2(dot(drift,x_basis)/x_size_sq,dot(drift,z_basis)/z_size_sq);
	p.xz += bend*flexibility;
	p.y += surface_bob*flexibility;
	n.y -= dot(bend,n.xz)*lift_slope;
	n = normalize(n);
}
