shader_type spatial;
uniform float heat_mix = 0.0;
uniform vec4 heat_tint : source_color = vec4(1.0);
uniform float heat_emission = 0.0;
render_mode diffuse_burley, specular_schlick_ggx;

// Original cosmetic presentation; all factors stay in the existing part's
// local metre coordinates, so grain is attached to the animated assembly.
uniform vec4 pigment : source_color = vec4(.28,.41,.46,1.0);
uniform float roughness = .42;
uniform float metalness = .45;
uniform int finish_kind = 0; // anodized metal, oiled grain, matte enamel, composite, optics
uniform float minor_wear = .16;
uniform vec3 extent = vec3(.1,.1,.1);
uniform vec3 center = vec3(0.);
uniform bool decorative_mark = false;
uniform bool sandalwood_inlay = false;
uniform float red_heartwood = 0.0;
varying vec3 p;
varying vec3 n;

void vertex(){
	p=VERTEX;
	n=NORMAL;
}

float hash21(vec2 xy) {
	vec3 h=fract(vec3(xy.xyx)*vec3(.1031,.11369,.13787));
	h+=dot(h,h.yxz+19.19);
	return fract((h.x+h.y)*h.z);
}

float cloud(vec2 xy) {
	vec2 base=floor(xy);
	vec2 a=fract(xy);
	a=a*a*(3.0-2.0*a);
	return mix(mix(hash21(base),hash21(base+vec2(1,0)),a.x),
		mix(hash21(base+vec2(0,1)),hash21(base+vec2(1,1)),a.x),a.y);
}

float bar(float at, float width, float aa) {
	return 1.0-smoothstep(width,width+aa,abs(at));
}

void fragment() {
	vec3 axis=abs(normalize(n));
	bool x_plane=axis.x>=max(axis.y,axis.z);
	bool y_plane=!x_plane && axis.y>axis.z;
	vec2 uv=x_plane ? p.zy : (y_plane ? p.zx : p.xy);
	vec2 long_axis=uv*vec2(35.,1120.);
	float fo=length(fwidth(uv));
	float close_detail=1.0-smoothstep(.001,.007,fo);
	float broad=cloud(uv*49.+vec2(18.7,92.));
	float handling=cloud(uv*112.+vec2(7.4,64.));
	float grain=cloud(long_axis)*.63+cloud(long_axis*vec2(2.3,.64))*.37;
	vec3 tint=pigment.rgb;
	float tone=1.0+(broad-.5)*.11+(handling-.5)*.051;
	float rough=roughness+(grain-.5)*.09*close_detail;
	float metal=metalness;
	vec3 q=abs((p-center)/max(extent,vec3(.005)));
	float edge_distance=x_plane ? min(1.-q.y,1.-q.z) : (y_plane ? min(1.-q.x,1.-q.z) : min(1.-q.x,1.-q.y));
	float polish=(1.0-smoothstep(.04,.18,edge_distance)) * smoothstep(.45,.84,handling);
	float freckles=cloud(uv*821.);
	if (finish_kind==1) {
		// Close, red-brown sandalwood pores. The fibers stretch along the
		// chassis, but no regular high-contrast bands cut across the wood.
		float macro = cloud(uv*vec2(17.0,33.0)+vec2(2.6,1.4));
		float wiggle = (cloud(uv*vec2(13.0,43.0)+vec2(8.6,2.1))-.5)*6.4;
		float fiber = cloud(vec2(uv.x*24.0,uv.y*640.0+wiggle));
		float occasional = cloud(vec2(uv.x*38.0,uv.y*227.0+wiggle*.62));
		float pores = smoothstep(.61,.87,fiber)*close_detail*(.40+.60*macro);
		vec3 sap = tint*vec3(1.18,1.10,.98);
		vec3 heart = tint*vec3(.59,.48,.43);
		tint=mix(heart,sap,.45+.43*macro+.12*occasional);
		float sap_edge=smoothstep(.55,.89,occasional)*.23*min(red_heartwood,1.0);
		tint=mix(tint,tint*vec3(1.37,1.31,1.06),sap_edge);
		if (red_heartwood>1.5) {
			// Red sandalwood: red heartwood stays dominant, with natural
			// orange-red runout in a small fraction of the elongated pores.
			tint=mix(tint*vec3(1.0,.72,.65),tint*vec3(1.08,1.25,1.03),
				smoothstep(.65,.96,occasional)*.53);
			float heart_ribbon=cloud(vec2(uv.x*13.0,uv.y*218.0+wiggle*.66));
			tint *= mix(.67,1.02,smoothstep(.18,.83,heart_ribbon));
		}
		tint *= 1.0-.23*pores;
		tone *= .96+.07*occasional+.085*fiber*close_detail;
		rough = .46+(fiber-.5)*.081*close_detail-polish*.035;
	} else if (finish_kind==5) {
		// Interlocking mahogany ribbon grain, distinct from the red
		// sandalwood strip. Quarter-sawn fibers fold softly at the edges.
		vec2 along=axis.z>.76 ? uv.yx : uv;
		float sweep=cloud(along*vec2(13.,31.)+vec2(5.12,-1.87));
		float fine=cloud(vec2(along.x*34.,along.y*540.0+sweep*3.0));
		float arch=cloud(vec2(along.x*9.0,along.y*133.0+sweep*1.5));
		float ribbons=.5+.5*sin(along.y*128.0+along.x*8.0+sweep*5.30+arch*2.10);
		float pore=smoothstep(.59,.88,fine)*close_detail;
		vec3 nut=tint*vec3(.61,.47,.39);
		vec3 honey=tint*vec3(1.13,1.14,1.09);
		tint=mix(nut,honey,.31+.26*arch+.33*ribbons);
		tint*=1.0-.19*pore;
		rough=.37+.075*(arch-.5)-.054*polish;
	} else if (finish_kind==2) {
		// Satin-baked outer coating, mottling kept low amplitude.
		float speck=cloud(uv*523.);
		tone *= .97+.065*speck*close_detail;
		tint=mix(tint,mix(vec3(.19,.24,.27),tint,.48),polish*minor_wear);
		rough-=polish*minor_wear*.18;
	} else if (finish_kind==3) {
		// Thin molded herringbone with alternating strand height.
		vec2 weave=uv*455.;
		float band=sin(weave.y + 1.63*abs(fract(weave.x*.51)-.5));
		float strand=sin(weave.x)*band;
		tone *= .96+.078*strand*close_detail+.056*freckles*close_detail;
		rough=.74+.10*freckles;
	} else if (finish_kind==4) {
		// Blue optical coating changes hue off axis, not an illuminated decal.
		float falloff=pow(1.0-max(dot(normalize(NORMAL),normalize(VIEW)),0.0),2.0);
		tint=mix(tint,vec3(.145,.053,.248),falloff);
		rough=.17+falloff*.14;
	} else {
		tone *= .96+.12*grain*close_detail;
		tint=mix(tint,tint+vec3(.19,.20,.21),polish*minor_wear);
		rough-=polish*minor_wear*.32;
	}
	if (decorative_mark && x_plane && n.x<-.84 && q.y<.91 && q.z<.88) {
		// Tiny lateral registration stamps, machined into the existing shell.
		vec2 local=(uv-center.zy)/max(extent.zy,vec2(.01));
		float aa=max(.012,length(fwidth(local))*.70);
		float mask=step(-.78,local.x)*step(local.x,-.34)
			*(bar(local.y-.04,.034,aa)+bar(local.y-.20,.025,aa)*step(local.x,-.52));
		float faded=.74+.26*handling;
		tint=mix(tint,mix(tint,vec3(.61,.63,.49),.62),clamp(mask*faded,0.0,1.0));
	}
	ALBEDO=mix(clamp(tint*tone,vec3(0.),vec3(1.)),heat_tint.rgb,heat_mix);
	EMISSION=vec3(.90,.072,.015)*heat_emission;
	ROUGHNESS=clamp(rough,.14,.96);
	METALLIC=metal;
	SPECULAR=finish_kind==3 ? .28 : .47;
}
