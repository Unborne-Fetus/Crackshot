shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

global uniform float crackshot_basin_motion_seconds;
uniform float flora_time = -1.0;
#include "res://shaders/basin_foliage_motion.gdshaderinc"
#include "res://shaders/basin_leaf_detail.gdshaderinc"

void vertex() {
	basin_bend_foliage(VERTEX,NORMAL,MODEL_MATRIX,clamp(1.0-COLOR.a,0.0,1.0),
		0.0,1.0,flora_time<0.0 ? crackshot_basin_motion_seconds : flora_time);
}

void fragment() {
	// Maintain the underlying species pigment and standard matte response.
	ALBEDO = COLOR.rgb;
	ROUGHNESS = .88;
	METALLIC = 0.0;
	SPECULAR = .50;
	if (UV.x < -2.9) {
		vec2 leaf = basin_leaf_detail(UV,length(VERTEX));
		ALBEDO *= leaf.x;
		ROUGHNESS = clamp(ROUGHNESS-leaf.y,.76,.92);
	}
}
