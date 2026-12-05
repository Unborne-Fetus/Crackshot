shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Use the existing species pigments until the replacement bark is approved.
global uniform float crackshot_basin_motion_seconds;
uniform float flora_time = -1.0;
#include "res://shaders/basin_foliage_motion.gdshaderinc"

void vertex() {
	basin_bend_foliage(VERTEX,NORMAL,MODEL_MATRIX,clamp(1.0-COLOR.a,0.0,1.0),
		1.0,UV2.x,flora_time<0.0 ? crackshot_basin_motion_seconds : flora_time);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = .88;
	METALLIC = 0.0;
	SPECULAR = .50;
}
