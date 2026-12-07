shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

varying vec3 wall_at;
varying vec3 wall_axis;
varying vec2 unit_uv;
varying vec3 cast_bay;

uniform int surface_material_id = -1;
uniform float surface_material_mix : hint_range(0.0, 1.0) = .78;
uniform float surface_material_scale : hint_range(.015, 16.0) = .47;

#include "res://shaders/world_surface_wear.gdshaderinc"
#include "res://shaders/surface_library.gdshaderinc"

float cast_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*0.1031);
	q += dot(q,q.yzx+31.27);
	return fract((q.x+q.y)*q.z);
}

float cast_mottle(vec2 p) {
	vec2 j = floor(p);
	vec2 w = fract(p);
	w = w*w*(3.0-2.0*w);
	return mix(mix(cast_hash(j),cast_hash(j+vec2(1.0,0.0)),w.x),
		mix(cast_hash(j+vec2(0.0,1.0)),cast_hash(j+1.0),w.x),w.y);
}

void vertex() {
	wall_at = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	wall_axis = MODEL_NORMAL_MATRIX*NORMAL;
	unit_uv = UV;
	cast_bay = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	vec3 axis = abs(normalize(wall_axis));
	bool top = axis.y > max(axis.x,axis.z);
	bool side_face = !top && axis.x > axis.z;
	vec2 p = top ? wall_at.xz : (side_face ? wall_at.zy : wall_at.xy);
	vec3 position_dx = dFdx(wall_at);
	vec3 position_dy = dFdy(wall_at);
	vec2 projected_dx = top ? position_dx.xz : (side_face ? position_dx.zy : position_dx.xy);
	vec2 projected_dy = top ? position_dy.xz : (side_face ? position_dy.zy : position_dy.xy);
	float shadow = cast_mottle(p*vec2(.216,.136)+vec2(13.3,71.2));
	float aspect = cast_mottle(p*vec2(.398,.061)+vec2(shadow*.25,19.31));
	// Mild grit is resolved only close enough to see it, never a stripe
	// one pixel wide marching across the wall in the distance.
	float spacing = length((abs(projected_dx)+abs(projected_dy))*23.0);
	float grain = (cast_hash(floor(p*23.0))-.5)*(1.0-smoothstep(.16,.82,spacing));
	// BoxMesh projects each face onto a 3x2 atlas. These shallow seams
	// belong to the physical panels, but disappear at grazing mip scales.
	vec2 uv = fract(unit_uv*vec2(3.0,2.0));
	vec2 side = min(uv,1.0-uv);
	float pixel = max(length(fwidth(unit_uv*vec2(3.0,2.0))),.0002);
	float distance_falloff = 1.0-smoothstep(.013,.095,pixel);
	float edge = min(side.x,side.y);
	float groove = (1.0-smoothstep(.016,.016+pixel,edge))*distance_falloff;
	float bevel = (1.0-smoothstep(.007,.007+pixel,abs(edge-.027)))*distance_falloff;
	float near_at = 1.0-smoothstep(8.0,28.0,length(VERTEX));
	float value = .97 + shadow*.045 + aspect*.034 + grain*.045*near_at;
	value *= 1.0-groove*.125;
	value += bevel*.027;
	// Wide cast bays read as building structure from across the basin.
	// Blend toward each buttress instead of painting a hard grout grid.
	float buttress = float(cast_bay.x < .02) * cast_bay.z;
	float base_course = (1.0-smoothstep(.12,.37,cast_bay.y))*cast_bay.z;
	float close_seat = smoothstep(.02,.14,side.x);
	value *= mix(1.0,.922+close_seat*.115,buttress);
	value *= 1.0-base_course*.145;
	float age = surface_wear(.39*shadow + .47*aspect + .14*base_course,.83);
	ALBEDO = COLOR.rgb * value * mix(vec3(1.0),vec3(.87,.80,.70),age);
	ROUGHNESS = .84 + (.10 * shadow);
	METALLIC = .035;
	SPECULAR = .20;
	vec2 masonry_uv = p * surface_material_scale;
	vec2 masonry_dx = projected_dx*surface_material_scale;
	vec2 masonry_dy = projected_dy*surface_material_scale;
	float masonry_visibility = (surface_book_planar(axis) * (1.0-smoothstep(58.0,135.0,length(VERTEX)))) * surface_material_mix;
	SurfaceFinish masonry = surface_book_sample(masonry_visibility > .001 ? surface_material_id : -1,
		masonry_uv,masonry_dx,masonry_dy);
	float cover = masonry.coverage*masonry_visibility;
	ALBEDO = surface_book_tint(ALBEDO,masonry.tint,cover);
	ROUGHNESS = mix(ROUGHNESS,min(1.0,masonry.orm.g+age*.12),cover*.66);
	if (cover > .001) {
		AO = mix(1.0,masonry.orm.r,cover*.64);
		NORMAL = surface_book_projected_normal(NORMAL,VIEW_MATRIX,top,side_face,masonry.normal_xy,cover*.35);
	}
}
