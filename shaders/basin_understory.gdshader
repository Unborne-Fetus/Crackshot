shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform float crackshot_basin_motion_seconds;
uniform float flora_time = -1.0;
uniform bool museum_preview = false;
#include "res://shaders/basin_foliage_motion.gdshaderinc"
#include "res://shaders/basin_leaf_detail.gdshaderinc"

varying float site_pigment;

varying vec3 leaf_rest_world;
varying flat float leaf_eye_room;
varying vec3 leaf_authored_eye_offset;

void vertex() {
	leaf_rest_world = vec3(0.0);
	vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	leaf_eye_room = (!museum_preview) ? basin_eye_room_active(eye) : 0.0;
	leaf_authored_eye_offset = vec3(0.0);
	if (leaf_eye_room > .5 && UV.x < -2.9) {
		leaf_authored_eye_offset = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz-eye;
	}
	if (museum_preview) {
		site_pigment=.5;
	} else {
	// Stable individual growth habits without animations, new instances, or
	// changes to authored ground placement. Hold every planted root fixed.
	vec2 site=MODEL_MATRIX[3].xz;
	float phase=fract(sin(dot(site,vec2(.117,.083)))*4375.1);
	float habit=fract(sin(dot(site,vec2(.409,-.267)))*1941.7);
	float shoot=max(0.0,VERTEX.y);
	float grow=smoothstep(0.0,.78,shoot);
	float width=max(length(MODEL_MATRIX[0].xz),length(MODEL_MATRIX[2].xz));
	float bounded=min(1.0,.95/max(width,.18));
	vec2 lean=vec2(phase-.5,habit-.5)*(.33*bounded);
	float crown_scale=1.0+(habit-.5)*.65*bounded;
	float spread=1.0+grow*(crown_scale-1.0);
	float height=length(MODEL_MATRIX[1].xyz);
	float habit_height=(phase-.52)*.86*min(1.0,.49/max(height,.18));
	// Transform the normal by the inverse transpose of the shape warp.
	float d_grow=shoot<.78 ? (6.0*shoot/.78)*(1.0-shoot/.78)/.78 : 0.0;
	vec2 sideways=d_grow*(VERTEX.xz*(crown_scale-1.0)+lean);
	NORMAL.xz/=spread;
	NORMAL.y=(NORMAL.y-dot(NORMAL.xz,sideways))/(1.0+habit_height*(grow+shoot*d_grow));
	NORMAL=normalize(NORMAL);
	VERTEX.xz=VERTEX.xz*spread+lean*grow;
	VERTEX.y+=shoot*grow*habit_height;
	site_pigment=phase;
	if (crackshot_leaf_shot_end.w > 0.0 && UV.x < -2.9) {
		leaf_rest_world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	}
	basin_bend_foliage(VERTEX,NORMAL,MODEL_MATRIX,clamp(1.0-COLOR.a,0.0,1.0),
		0.0,1.0,flora_time<0.0 ? crackshot_basin_motion_seconds : flora_time, true, eye, leaf_eye_room);
	}
}

void fragment() {
	// Maintain the underlying species pigment and standard matte response.
	// The same species can age toward russet or keep pale new leaves.
	vec3 age = mix(vec3(1.10,.83,.69),vec3(.76,1.04,1.16),site_pigment);
	ALBEDO = COLOR.rgb*(museum_preview ? vec3(1.0) : age);
	ROUGHNESS = .88;
	METALLIC = 0.0;
	SPECULAR = .50;
	if (UV.x < -2.9) {
		// Growth and bending can retreat one edge of a broad blade straight
		// away from the eye without moving it out of the line of sight.
		// Also clear its original contact footprint, but only while the
		// displaced surface is still in the immediate foreground.
		float eye_distance_sq = dot(VERTEX,VERTEX);
		if (eye_distance_sq < .65*.65) {
			eye_distance_sq = min(eye_distance_sq,dot(leaf_authored_eye_offset,leaf_authored_eye_offset));
		}
		if (basin_eye_room_clip_distance(eye_distance_sq,FRAGCOORD.xy,leaf_eye_room)) { discard; }
		float depth = length(VERTEX);
		if (!museum_preview && crackshot_leaf_shot_end.w > 0.0) {
			vec2 puncture = basin_leaf_puncture(leaf_rest_world,UV,depth);
			if (puncture.x > .5) { discard; }
			ALBEDO *= 1.0 - puncture.y*.43;
		}
		vec2 leaf = basin_leaf_detail(UV,depth);
		ALBEDO *= leaf.x;
		ROUGHNESS = clamp(ROUGHNESS-leaf.y,.76,.92);
	}
}
