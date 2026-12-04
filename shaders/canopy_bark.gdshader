shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform int bark_material_id = -1;
uniform float bark_mix : hint_range(0.0,1.0) = .84;
varying vec3 bark_up;

#include "res://shaders/surface_library.gdshaderinc"

void vertex() {
	bark_up = normalize((MODELVIEW_MATRIX * vec4(0.0,1.0,0.0,0.0)).xyz);
}

void fragment() {
	// Leaf faces keep their authored pigment and matte material. Only the
	// actual ringed trunk sides have nonnegative bark UVs.
	ALBEDO = COLOR.rgb;
	ROUGHNESS = .88;
	METALLIC = 0.0;
	SPECULAR = .50;
	if (UV.x>=0.0 && bark_material_id>=0 && bark_mix>0.0) {
		vec2 grain = UV.yx;
		vec2 dx = dFdx(grain);
		vec2 dy = dFdy(grain);
		SurfaceFinish bark = surface_book_sample(bark_material_id,grain,dx,dy);
		float amount = bark_mix * bark.coverage * (1.0 - smoothstep(36.0,92.0,length(VERTEX)));
		float depth = dot(bark.tint,vec3(.262,.621,.117));
		// Contrast from the real oil-grain tile; existing six species
		// palette colors remain visible and are not painted wood-orange.
		float grain_value = mix(.69,1.26,smoothstep(.08,.56,depth));
		ALBEDO = mix(ALBEDO, ALBEDO * grain_value, amount);
		ROUGHNESS = mix(.88,clamp(.66+bark.orm.g*.28,.69,.94),amount);
		AO = mix(1.0,bark.orm.r,amount*.56);
		vec3 nn = normalize(NORMAL);
		vec3 vy = normalize(bark_up);
		vec3 hoop = cross(vy,nn);
		NORMAL = surface_book_normal(nn,vy,hoop,bark.normal_xy,amount*.58);
	}
}
