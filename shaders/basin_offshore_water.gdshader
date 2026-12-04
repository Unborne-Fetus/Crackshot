shader_type spatial;
render_mode blend_mix, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

#define BASIN_OFFSHORE_BLEND
#include "res://shaders/basin_water_surface.gdshaderinc"
