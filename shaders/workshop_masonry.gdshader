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
	float finish_class = fract(specimen_color.a * 2.0) * 0.5;
	bool enamel = finish_class > 0.16 && finish_class < 0.21;
	bool ceramic = finish_class < 0.16;
	bool metal = finish_class > 0.265 && finish_class < 0.31;
	bool timber = finish_class > 0.31 && finish_class < 0.41;
	bool rubber = finish_class > 0.41;
	vec2 uv = vec2(specimen_local.x, horizontal ? specimen_local.z : specimen_local.y)*1.62;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	SurfaceFinish grain = surface_book_sample(grain_slot, uv, dx, dy);
	float contrast = dot(grain.tint, vec3(.262,.621,.117));
	float tone = mix(1.0, clamp(.15+contrast*2.65,.48,1.35), grain.coverage*.95);
	float texture_weight = enamel ? 0.23 : (ceramic ? 0.15 : (rubber ? 0.34 : (timber ? 0.30 : (metal ? 0.16 : 1.0))));
	float grain_weight = grain.coverage*texture_weight;
	ALBEDO = specimen_color.rgb*mix(1.0,tone,texture_weight);
	if (timber) {
		float fiber = sin(uv.x*146.0 + sin(uv.y*8.0)*2.0)*sin(uv.x*29.0);
		ALBEDO *= 0.98 + 0.04*fiber;
	}
	if (metal) {
		float brushed = sin(uv.x*188.0 + 0.16*sin(uv.y*18.0));
		ALBEDO *= 0.98 + 0.025*brushed;
	}
	METALLIC = metal ? 0.76 : (enamel ? 0.46 : 0.0);
	ROUGHNESS = metal ? 0.39 : (enamel ? 0.42 : (ceramic ? 0.29 : (timber ? 0.63 : (rubber ? 0.91 : mix(.79, grain.orm.g, grain.coverage*.55)))));
	AO = mix(1.0, grain.orm.r, grain_weight*.40);
	NORMAL = surface_book_projected_normal(NORMAL, VIEW_MATRIX, horizontal, false, grain.normal_xy, grain_weight*.42);
}
