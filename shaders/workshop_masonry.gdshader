shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Joints and bevels are geometry. Sample the continuous concrete grain
// (not the finished brick atlas) to avoid drawing false second mortar lines.
uniform int grain_slot = -1;
varying vec3 specimen_local;
varying vec4 specimen_color;

#include "res://shaders/surface_library.gdshaderinc"

void vertex() {
	specimen_local = VERTEX;
	specimen_color = COLOR;
}

void fragment() {
	// The artist assigned one face class per triangle in vertex alpha.
	bool horizontal = specimen_color.a < 0.5;
	vec2 uv = vec2(specimen_local.x, horizontal ? specimen_local.z : specimen_local.y)*1.62;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	SurfaceFinish grain = surface_book_sample(grain_slot, uv, dx, dy);
	float contrast = dot(grain.tint, vec3(.262,.621,.117));
	float tone = mix(1.0, clamp(.15+contrast*2.65,.48,1.35), grain.coverage*.95);
	ALBEDO = specimen_color.rgb*tone;
	ROUGHNESS = mix(.79, grain.orm.g, grain.coverage*.55);
	AO = mix(1.0, grain.orm.r, grain.coverage*.40);
	NORMAL = surface_book_projected_normal(NORMAL, VIEW_MATRIX, horizontal, false, grain.normal_xy, grain.coverage*.42);
}
