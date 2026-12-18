shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://shaders/basin_leaf_detail.gdshaderinc"
#include "res://shaders/wilderness_brush_response.gdshaderinc"
#include "res://shaders/world_material_cohesion.gdshaderinc"

global uniform float crackshot_basin_motion_seconds;
varying vec2 soil_at;
varying float growth_tip;

void vertex() {
	vec3 pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	soil_at=pos.xz;
	growth_tip=1.0-COLOR.a;
	float t=crackshot_basin_motion_seconds;
	float push=sin(t*1.50+dot(pos.xz,vec2(.38,.19)))+
		.38*sin(t*2.5+pos.z*.43);
	VERTEX.xz+=vec2(.103,.074)*push*growth_tip*growth_tip;
	wilderness_brush_bend(VERTEX,MODEL_MATRIX,pos,growth_tip,.36);
}

void fragment() {
	float depth=length(VERTEX);
	vec2 tissue=basin_leaf_detail(UV,depth);
	float outside=abs(-UV.x-3.5);
	float ridge=exp(-23.0*outside)*(1.0-smoothstep(.065,.24,fwidth(UV.x)));
	vec2 deposit=field_sediment(soil_at);
	vec3 hue=field_mineral_coat(COLOR.rgb,deposit,.64-.44*growth_tip,.58);
	ALBEDO=hue*tissue.x*(.73+.37*growth_tip+.24*ridge);
	ROUGHNESS=clamp(.87-.13*growth_tip-tissue.y,.68,.92);
	SPECULAR=.27;
	BACKLIGHT=ALBEDO*vec3(.98,1.04,.80)*(.12+.21*growth_tip);
	AO=.65+.35*growth_tip;
}
