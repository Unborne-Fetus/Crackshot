shader_type spatial;
render_mode cull_disabled;
uniform vec4 finish_color : source_color = vec4(.5,.36,.22,1.);
uniform int finish_kind = 0;
uniform bool super_shell = false;
uniform float reservoir = 1.0;
uniform vec2 fluid_tilt = vec2(0.0);
varying vec3 model_pos;

void vertex() {
	model_pos=VERTEX;
}
void fragment() {
	vec3 col=finish_color.rgb;
	ROUGHNESS=.48;
	METALLIC=.23;
	if (finish_kind==1) {
		float w=sin(model_pos.y*730.0+sin(model_pos.z*16.0)*2.7+sin(model_pos.z*42.0+model_pos.y*134.0)*.75);
		float grain=smoothstep(-.55,.56,w);
		col*=mix(.42,1.65,grain);
		ROUGHNESS=mix(.41,.32,grain);
		METALLIC=.04;
	} else if (finish_kind==2) {
		vec2 p=model_pos.zy*200.0;
		float alt=step(2.0,mod(floor(p.x)-floor(p.y),4.0));
		float strand=sin(mix(p.x,p.y,alt)*18.8496);
		col*=.66+.38*alt+.16*strand;
		ROUGHNESS=.48-.10*alt-.035*strand;
		METALLIC=.11;
	} else if (finish_kind>=3) {
		float edge=1.0-clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.0,1.0);
		float hues=clamp(edge+sin(model_pos.y*55.0+model_pos.z*21.0)*.08,0.0,1.0);
		vec3 rose=vec3(.63,.18,.30);
		vec3 cyan=vec3(.11,.55,.63);
		vec3 violet=vec3(.32,.20,.60);
		vec3 sheen=mix(violet,rose,smoothstep(.03,.40,hues));
		sheen=mix(sheen,cyan,smoothstep(.42,.82,hues));
		float height=mix(.025,.072,.70);
		if (finish_kind==4) {
			height=mix(-.166,-.065,clamp(reservoir,0.0,1.0));
		}
		height+=clamp(fluid_tilt.x,-.9,.9)*(model_pos.z+.29)*.34;
		float edge_line=1.0-smoothstep(.0017,.0046,abs(model_pos.y-height));
		float below=1.0-smoothstep(height-.003,height+.003,model_pos.y);
		col=mix(vec3(.33,.37,.45),sheen,.52);
		col=mix(col,vec3(.19,.41,.48),below*.47);
		col=mix(col,vec3(.62,.90,.83),edge_line*.82);
		ROUGHNESS=.20;
		METALLIC=.22;
		SPECULAR=.56;
		EMISSION=col*.15+vec3(.10,.12,.14)*edge_line;
	}
	ALBEDO=col;
}
