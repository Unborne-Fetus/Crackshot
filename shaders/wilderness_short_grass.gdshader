shader_type spatial;
render_mode cull_disabled, diffuse_burley;

#include "res://shaders/wilderness_grass_regions.gdshaderinc"
#include "res://shaders/wilderness_brush_response.gdshaderinc"
global uniform float crackshot_basin_motion_seconds;
varying float blade_height;
varying vec3 native_grass_color;

void vertex() {
	vec3 at = (MODEL_MATRIX*vec4(UV2.x,VERTEX.y,UV2.y,1.0)).xyz;
	vec3 eye=MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float close=1.0-smoothstep(34.0,66.0,length(at-eye));
	float seated=0.0;
	if (close>.005) {
		vec3 base_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
		float steep = smoothstep(.12,.49,1.0-abs(base_normal.y));
		vec2 terrain = wilderness_grass_plane(at.xz);
		float deposit=wildgrass_field(terrain*.0107+vec2(7.7,22.3));
		float bowls=wildgrass_field(terrain*.038+vec2(-11.5,31.2)+deposit*.93);
		float mill=wildgrass_field(terrain*.113+vec2(57.2,-30.4));
		float patch=wildgrass_field(terrain*.048+vec2(-5.2,18.4)+mill*.37);
		float grass=wilderness_grass_region(terrain,patch,bowls,deposit,steep,0.0);
		vec2 beds=wilderness_sand_and_bedrock(terrain,at.y,steep,deposit,bowls);
		grass*=1.0-beds.x-beds.y;
		seated=smoothstep(.75,.988,grass)*close;
	}
	blade_height=UV.y;
	native_grass_color=wilderness_grass_pigment(at.xz);
	VERTEX.xz=mix(UV2,VERTEX.xz,seated);
	VERTEX.y -= UV.x*(1.0-seated);
	float w=sin(crackshot_basin_motion_seconds*2.21+dot(at.xz,vec2(.47,.22)));
	VERTEX.xz+=vec2(.109,.078)*w*blade_height*blade_height*seated;
	wilderness_brush_bend(VERTEX,MODEL_MATRIX,at,seated*blade_height,.144);
}

void fragment() {
	float vigor = dot(COLOR.rgb,vec3(.2126,.7152,.0722));
	float young=smoothstep(.45,.91,vigor);
	vec3 edge=mix(native_grass_color,mix(native_grass_color,vec3(.38,.302,.132),.39),1.0-young);
	ALBEDO=mix(native_grass_color*.42,edge*(.95+.68*vigor),smoothstep(0.,.88,blade_height));
	vec3 face_normal=normalize(cross(dFdx(VERTEX),dFdy(VERTEX))+vec3(.00001));
	if (dot(face_normal,NORMAL)<0.0) face_normal=-face_normal;
	NORMAL=normalize(mix(NORMAL,face_normal,.38));
	SPECULAR=.20;
	ROUGHNESS=.96;
	AO=.70+.30*blade_height;
	BACKLIGHT=ALBEDO*(.13+.24*blade_height);
}
