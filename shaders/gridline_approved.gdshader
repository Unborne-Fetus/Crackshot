shader_type spatial;
render_mode cull_disabled;
uniform vec4 finish_color : source_color = vec4(.5,.36,.22,1.);
uniform int finish_kind = 0;
uniform bool super_shell = false;
uniform float reservoir = 1.0;
uniform vec2 fluid_tilt = vec2(0.0);
varying vec3 model_pos;
varying vec3 model_normal;

float stock_hash(vec2 x) {
	vec3 p=fract(x.xyx*vec3(.1031,.11369,.13787));
	p+=dot(p,p.yzx+19.91);
	return fract((p.x+p.y)*p.z);
}
float stock_field(vec2 uv) {
	vec2 cell=floor(uv);
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(uv));
	return mix(mix(stock_hash(cell),stock_hash(cell+vec2(1.,0.)),f.x),
		mix(stock_hash(cell+vec2(0.,1.)),stock_hash(cell+vec2(1.,1.)),f.x),f.y);
}

void vertex() {
	model_pos=VERTEX;
	model_normal=NORMAL;
}
instance uniform float held_rain_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 col=finish_color.rgb;
	ROUGHNESS=.48;
	METALLIC=.23;
	if (finish_kind==1) {
		// Keep the grain aligned to each panel and wrap over its bevels.
		float side=smoothstep(.18,.84,abs(normalize(model_normal).x));
		vec2 q=vec2(model_pos.z,mix(abs(model_pos.x),model_pos.y,side));
		float drift=stock_field(q*vec2(8.,28.)+vec2(3.7,8.));
		float figure=stock_field(q*vec2(5.,15.)+vec2(11.4,2.));
		float irregular=stock_field(q*vec2(12.,87.)+vec2(2.,10.));
		float phase=q.y*157.+(drift-.5)*3.3+(figure-.5)*4.2+(irregular-.5)*1.2;
		float footprint=max(.001,fwidth(phase));
		float visible_detail=1.-smoothstep(.19,.81,footprint);
		float pore=(1.-smoothstep(.08,.23,abs(fract(phase)-.5)))*visible_detail;
		float heart=mix(.70,1.43,smoothstep(.19,.83,figure*.63+drift*.37));
		col*=heart*(1.-.22*pore);
		ROUGHNESS=.43+.083*pore;
		METALLIC=.025;
	} else if (finish_kind==2) {
		float side=smoothstep(.2,.82,abs(normalize(model_normal).x));
		vec2 p=vec2(model_pos.z,mix(abs(model_pos.x),model_pos.y,side))*181.;
		float show_weave=1.-smoothstep(.24,.90,max(fwidth(p.x),fwidth(p.y)));
		float alt=step(2.,mod(floor(p.x)-floor(p.y),4.));
		float u=fract(mix(p.x,p.y,alt));
		float strand=smoothstep(.06,.30,u)*(1.-smoothstep(.66,.96,u));
		col*=mix(.87,.69+.15*alt+.22*strand,show_weave);
		ROUGHNESS=mix(.48,.44-.09*strand,show_weave);
		METALLIC=.09;
	} else if (finish_kind>=3) {
		float edge=1.0-clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.0,1.0);
		float satin=stock_field(model_pos.zy*vec2(37.,42.));
		float hues=clamp(edge*.83+(satin-.22)*.33,0.0,1.0);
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
		float aa=max(.0015,fwidth(model_pos.y-height));
		float edge_line=1.0-smoothstep(.0016,.0035+aa,abs(model_pos.y-height));
		float below=1.0-smoothstep(height-.003,height+.003,model_pos.y);
		col=mix(vec3(.37,.41,.51),sheen,.34+.29*edge);
		col=mix(col,vec3(.22,.44,.50),below*.38);
		col=mix(col,vec3(.62,.90,.83),edge_line*.82);
		ROUGHNESS=.20;
		METALLIC=.22;
		SPECULAR=.56;
		EMISSION=col*.12+sheen*(.06+.11*edge)+vec3(.050,.066,.073)*edge_line;
	}
	ALBEDO=col;
	if (finish_kind < 3) {
		ROUGHNESS = mix(ROUGHNESS, min(ROUGHNESS, .23), held_rain_amount*.78);
		SPECULAR = mix(.5, .66, held_rain_amount*.75);
	}
}
