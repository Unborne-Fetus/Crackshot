shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float base_roughness = .53;
uniform float base_metalness = .43;
uniform int surface_material_id = -1;
uniform float surface_material_mix = .48;
uniform float surface_material_scale = .32;
varying vec3 world_at;
varying vec3 world_normal;
#include "res://shaders/surface_library.gdshaderinc"

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 axis = abs(normalize(world_normal));
	bool floor_face = axis.y > max(axis.x,axis.z);
	bool side_face = !floor_face && axis.x > axis.z;
	vec2 uv = (floor_face ? world_at.xz : (side_face ? world_at.zy : world_at.xy))*surface_material_scale;
	// Differentiate the continuous position, then select the projection.
	// A neighboring face can choose another axis without inflating mip LOD.
	vec3 position_dx = dFdx(world_at)*surface_material_scale;
	vec3 position_dy = dFdy(world_at)*surface_material_scale;
	vec2 dx = floor_face ? position_dx.xz : (side_face ? position_dx.zy : position_dx.xy);
	vec2 dy = floor_face ? position_dy.xz : (side_face ? position_dy.zy : position_dy.xy);
	float weight = surface_book_planar(axis)*surface_material_mix*(1.0-smoothstep(45.0,145.0,length(VERTEX)));
	SurfaceFinish detail = surface_book_sample(weight>.001 ? surface_material_id : -1,uv,dx,dy);
	float cover = detail.coverage*weight;
	ALBEDO = surface_book_tint(COLOR.rgb,detail.tint,cover);
	ROUGHNESS = mix(base_roughness,detail.orm.g,cover*.55);
	METALLIC = mix(base_metalness,detail.orm.b,cover*.42);
	AO = mix(1.0,detail.orm.r,cover*.45);
	NORMAL = surface_book_projected_normal(NORMAL,VIEW_MATRIX,floor_face,side_face,detail.normal_xy,cover*.24);
}
