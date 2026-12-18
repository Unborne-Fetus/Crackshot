shader_type spatial;
render_mode diffuse_burley;
#include "res://shaders/world_material_cohesion.gdshaderinc"

varying vec3 stone_at;
varying vec3 stone_up;
varying float stone_height;
uniform sampler2D split_stone : filter_linear_mipmap_anisotropic, repeat_enable;

void vertex() {
	stone_at=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	stone_up=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	stone_height=UV.y;
}

void fragment() {
	vec3 w=abs(normalize(stone_up));
	vec2 plane = w.y > max(w.x,w.z) ? stone_at.xz :
		(w.x>w.z ? stone_at.zy : stone_at.xy);
	vec2 uv = plane * 1.39;
	vec3 face=texture(split_stone,uv).rgb;
	float depth=length(VERTEX);
	float near_detail=1.0-smoothstep(13.0,55.0,depth);
	vec2 sediment=field_sediment(stone_at.xz);
	float layers=stone_at.y*4.2+stone_at.x*.38+stone_at.z*.26
		+sediment.y*.73;
	float ledges=sin(layers*6.283185);
	float profile=1.0-smoothstep(.16,.7,fwidth(layers));
	float base=1.0-smoothstep(.08,.64,stone_height);
	vec3 hue=field_mineral_coat(COLOR.rgb,sediment,.30+.61*base,.88);
	float crust=smoothstep(.30,.66,face.r)*near_detail;
	float growth=base*smoothstep(.49,.76,sediment.y*.52+face.b*.48);
	ALBEDO=hue*(.65+.22*crust+.46*(1.0-base)+.17*ledges*profile
		+.19*(face.g-.5)*near_detail);
	ALBEDO=mix(ALBEDO,hue*vec3(.87,1.05,.84),growth*.35);
	ROUGHNESS=.97-.15*crust-.12*growth;
	SPECULAR=.23;
	AO=1.0-base*.34;
}
