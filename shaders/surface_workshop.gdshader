shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform int surface_material_id = -1;
uniform bool surface_instanced_id = false;
uniform bool surface_use_uv = false;
uniform bool surface_emissive = false;
uniform float surface_material_scale : hint_range(.015, 16.0) = .75;
uniform float surface_material_mix : hint_range(0.0, 1.0) = 1.0;
uniform vec4 surface_fallback : source_color = vec4(.31,.35,.39,1.0);
varying vec3 display_world;
varying vec3 display_axis;
varying flat float display_instance;

#include "res://shaders/surface_library.gdshaderinc"

void vertex() {
	display_world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	display_axis = MODEL_NORMAL_MATRIX*NORMAL;
	display_instance = INSTANCE_CUSTOM.x;
}

void fragment() {
	vec3 axis = abs(normalize(display_axis));
	bool floor_face = axis.y >= max(axis.x,axis.z);
	bool side_face = !floor_face && axis.x > axis.z;
	vec2 plane = floor_face ? display_world.xz : (side_face ? display_world.zy : display_world.xy);
	vec2 uv = (surface_use_uv ? UV : plane) * surface_material_scale;
	// Differentiate the continuous coordinates before selecting a face.
	// A neighbouring fragment may choose another axis: differentiating
	// the selected plane would interpret that jump as a huge footprint.
	vec3 world_dx = dFdx(display_world);
	vec3 world_dy = dFdy(display_world);
	vec2 uv_dx = dFdx(UV);
	vec2 uv_dy = dFdy(UV);
	vec2 plane_dx = floor_face ? world_dx.xz : (side_face ? world_dx.zy : world_dx.xy);
	vec2 plane_dy = floor_face ? world_dy.xz : (side_face ? world_dy.zy : world_dy.xy);
	vec2 dx = (surface_use_uv ? uv_dx : plane_dx) * surface_material_scale;
	vec2 dy = (surface_use_uv ? uv_dy : plane_dy) * surface_material_scale;
	int id = surface_instanced_id ? int(floor(display_instance*128.0)) : surface_material_id;
	SurfaceFinish sampled = surface_book_sample(id,uv,dx,dy);
	float mix_at = sampled.coverage*surface_material_mix;
	// Display swatches give a direct reading of original paint/roughness,
	// not the region tint that roads and the landscape intentionally keep.
	ALBEDO = mix(surface_fallback.rgb,sampled.tint,mix_at);
	ROUGHNESS = mix(.64,sampled.orm.g,mix_at);
	METALLIC = sampled.orm.b*mix_at;
	AO = mix(1.0,sampled.orm.r,mix_at);
	vec3 u = side_face ? vec3(0.0,0.0,1.0) : vec3(1.0,0.0,0.0);
	vec3 v = floor_face ? vec3(0.0,0.0,1.0) : vec3(0.0,1.0,0.0);
	vec3 tangent = surface_use_uv ? TANGENT : (VIEW_MATRIX*vec4(u,0.0)).xyz;
	vec3 bitangent = surface_use_uv ? BINORMAL : (VIEW_MATRIX*vec4(v,0.0)).xyz;
	NORMAL = surface_book_normal(NORMAL,tangent,bitangent,sampled.normal_xy,mix_at*.75);
	if ((surface_emissive || (!surface_instanced_id && id >= 30 && id <= 32)) && mix_at > 0.0) {
		EMISSION = surface_book_emission(id,uv,dx,dy) * mix_at;
	}
}
