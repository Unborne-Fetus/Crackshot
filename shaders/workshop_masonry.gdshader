shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Joints and bevels are geometry. Use an authored continuous finish on
// selected specimens and neutral concrete grain on patterned faces/grout.
uniform int grain_slot = -1;
varying vec3 specimen_local;
varying vec4 specimen_color;
varying flat float specimen_grain;
varying flat float wood_profile;

#include "res://shaders/surface_library.gdshaderinc"

void vertex() {
	specimen_local = VERTEX;
	specimen_color = COLOR;
	// A zero UV channel retains compatibility with older baked geometry.
	specimen_grain = UV.x;
	wood_profile = UV.y;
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
	vec3 position_dx = dFdx(specimen_local)*1.62;
	vec3 position_dy = dFdy(specimen_local)*1.62;
	vec2 dx = horizontal ? position_dx.xz : position_dx.xy;
	vec2 dy = horizontal ? position_dy.xz : position_dy.xy;
	int selected_slot = specimen_grain > 0.5 ? int(round(specimen_grain))-1 : grain_slot;
	bool authored = selected_slot != grain_slot;
	SurfaceFinish grain = surface_book_sample(selected_slot, uv, dx, dy);
	float contrast = dot(grain.tint, vec3(.262,.621,.117));
	float tone = mix(1.0, clamp(.15+contrast*2.65,.48,1.35), grain.coverage*.95);
	float texture_weight = enamel ? 0.23 : (ceramic ? 0.15 : (rubber ? 0.34 : (timber ? 0.30 : (metal ? 0.16 : 1.0))));
	if (authored && metal) {
		texture_weight = 0.48;
	}
	float grain_weight = grain.coverage*texture_weight;
	ALBEDO = specimen_color.rgb*mix(1.0,tone,texture_weight);
	if (timber && wood_profile > 0.5) {
		vec2 p = uv;
		float strength = .10;
		float pitch = 72.0;
		float warp = 1.5;
		if (wood_profile > 2.5 && wood_profile < 3.5) {
			p = mat2(vec2(.82,.57),vec2(-.57,.82))*p;
			pitch = 88.0;
		} else if (wood_profile > 3.5 && wood_profile < 4.5) {
			strength = .035;
			pitch = 48.0;
		} else if (wood_profile > 4.5 && wood_profile < 5.5) {
			p = p.yx;
			pitch = 105.0;
			strength = .12;
		} else if (wood_profile > 5.5 && wood_profile < 6.5) {
			warp = 4.8;
			strength = .16;
			pitch = 54.0;
		} else if (wood_profile > 6.5 && wood_profile < 7.5) {
			pitch = 110.0;
			strength = .17;
			warp = 2.8;
		} else if (wood_profile > 7.5) {
			pitch = 60.0;
			strength = .07;
		}
		float phase = p.x*pitch+sin(p.y*7.0+sin(p.x*3.1))*warp;
		if (wood_profile > 1.5 && wood_profile < 2.5) {
			vec2 block = floor(p*2.0);
			vec2 offset = vec2(sin(dot(block,vec2(5.3,7.1))),cos(dot(block,vec2(3.7,11.1))))*.11;
			vec2 ring = fract(p*2.0)-vec2(.5)+offset;
			phase = length(ring*vec2(1.0,.83))*53.0+sin(ring.y*9.0)*.8;
			strength = .14;
		}
		float band = sin(phase);
		// Fade high frequency marks at glancing angles and long distances.
		float visibility = 1.0-smoothstep(.45,2.8,fwidth(phase));
		ALBEDO *= 1.0 + strength*visibility*(band*.72+sin(phase*.37)*.28);
	}
	if (metal && !authored) {
		float phase=uv.x*188.0+0.16*sin(uv.y*18.0);
		float brushed=sin(phase);
		float visibility=1.0-smoothstep(.45,2.8,fwidth(phase));
		ALBEDO *= 0.98 + 0.025*brushed*visibility;
	}
	METALLIC = metal ? 0.76 : (enamel ? 0.46 : 0.0);
	ROUGHNESS = metal ? 0.39 : (enamel ? 0.42 : (ceramic ? 0.29 : (timber ? 0.63 : (rubber ? 0.91 : mix(.79, grain.orm.g, grain.coverage*.55)))));
	if (timber && wood_profile > .5) {
		if (wood_profile > 3.5 && wood_profile < 4.5) ROUGHNESS = .49;
		if (wood_profile > 4.5 && wood_profile < 5.5) ROUGHNESS = .38;
		if (wood_profile > 6.5 && wood_profile < 7.5) ROUGHNESS = .85;
		if (wood_profile > 7.5) ROUGHNESS = .30;
	}
	// Preserve physical finish classes; blend the actual atlas response
	// only on the authored continuous faces, not neutral mortar.
	if (authored) {
		ROUGHNESS = mix(ROUGHNESS, clamp(grain.orm.g,.18,.94),grain.coverage*.42);
		ALBEDO = mix(ALBEDO, ALBEDO*mix(vec3(1.0),grain.tint/max(.20,contrast),.30),grain.coverage*.42);
	}
	AO = mix(1.0, grain.orm.r, grain_weight*.40);
	NORMAL = surface_book_projected_normal(NORMAL, VIEW_MATRIX, horizontal, false, grain.normal_xy, grain_weight*.42);
}
