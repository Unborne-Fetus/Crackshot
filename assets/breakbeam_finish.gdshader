shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Breakbeam satin alloy, brass and tigerwood, attached to each existing part's
// local metre coordinates, so grain is attached to the animated assembly.
uniform vec4 pigment : source_color = vec4(.28,.41,.46,1.0);
uniform float roughness = .42;
uniform float metalness = .45;
uniform int finish_kind = 0; // 0 satin alloy or brass; 1 oiled tigerwood
uniform float minor_wear = .16;
uniform vec3 extent = vec3(.1,.1,.1);
uniform vec3 center = vec3(0.);
uniform bool decorative_mark = false;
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
		// Grain follows the cosmetic stock and pump length. A low-frequency
		// warp bends the alternating dark heartwood ribbons; relatively
		// narrow transition widths keep the tiger stripe silhouette crisp.
		float bow = sin(uv.x*18.0 + uv.y*39.0)*.35;
		bow += sin(uv.x*9.0 + uv.y*87.0 + sin(uv.x*11.0)*1.2)*.16;
		float drift = (cloud(vec2(uv.x*13.0,uv.y*180.0))-.5)*.34;
		float sweep = uv.y*71.0 + bow + drift;
		float line_id=floor(sweep);
		float line_strength=hash21(vec2(line_id,4.61));
		float ribbon = abs(fract(sweep)-mix(.40,.58,hash21(vec2(line_id,2.4))));
		float aa = clamp(fwidth(sweep)*.50,.019,.17);
		float split = mix(.072,.196,line_strength) + .078*cloud(vec2(uv.x*22.0,uv.y*108.0));
		float heart = (1.0-smoothstep(split-aa,split+aa,ribbon))*mix(.52,1.0,line_strength);
		float edge = 1.0-smoothstep(.011,.046,abs(ribbon-(split+.049)));
		float pores = cloud(vec2(uv.x*27.0,uv.y*1005.0)+vec2(1.9,bow*1.8));
		float chip = smoothstep(.76,.93,handling)*smoothstep(.57,.81,freckles)*polish;
		vec3 honey = tint*vec3(1.12,1.06,.97);
		vec3 dark = tint*vec3(.33,.24,.20);
		tint=mix(honey,dark,heart*.88);
		tint=mix(tint,tint*vec3(.80,.67,.59),edge*.29*close_detail);
		tint=mix(tint,honey*vec3(1.23,1.18,1.06),chip*.17);
		tone *= .89+.17*broad+.13*pores*close_detail;
		rough=mix(.43,.55,heart)+.052*(pores-.5)*close_detail - chip*.056;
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
	ALBEDO=clamp(tint*tone,vec3(0.),vec3(1.));
	ROUGHNESS=clamp(rough,.14,.96);
	METALLIC=metal;
	SPECULAR=finish_kind==1 ? .35 : .47;
}
