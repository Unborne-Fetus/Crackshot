shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

uniform bool nebula = false;
uniform float screen_aspect = 1.0;

float cell(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float grain(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(cell(i),cell(i+vec2(1.,0.)),f.x),
		mix(cell(i+vec2(0.,1.)),cell(i+vec2(1.)),f.x),f.y);
}
vec3 stars(vec2 p, float chance, float radius) {
	vec2 id=floor(p);
	float seed=cell(id+27.62);
	vec2 offset=vec2(cell(id+5.17),cell(id-18.55))*.64+.18;
	vec2 d=fract(p)-offset;
	float aa=max(fwidth(p.x),fwidth(p.y))*.55;
	float pin=1.0-smoothstep(radius, radius+aa,length(d));
	float glow=exp(-length(d)*29.0)*.16;
	vec3 tint=mix(vec3(.57,.75,1.0),vec3(1.,.84,.65),cell(id-31.4));
	return tint*(pin+glow)*smoothstep(chance,1.,seed);
}
void fragment() {
	vec2 p=(UV-.5)*2.0;
	if (nebula) {
		vec2 q=p*vec2(screen_aspect,1.0);
		// Enough layered structure for a full screen, dim enough to retain
		// the original orbital paths and leave room for the title controls.
		vec2 disc=vec2(q.x+q.y*.62,q.y-q.x*.33);
		float bend=disc.y+.10*sin(disc.x*3.4);
		float cloud=grain(disc*3.7)*.53+grain(disc*7.8+7.4)*.31+grain(disc*15.3+17.8)*.16;
		float dust=grain(vec2(disc.x*9.0,bend*20.0)+6.2);
		float band=exp(-3.5*bend*bend)*smoothstep(.19,.79,cloud);
		vec3 sky=mix(vec3(.13,.20,.42),vec3(.32,.16,.30),smoothstep(-.7,1.2,disc.x));
		sky*=band*(.19+.16*dust);
		sky+=stars(q*42.0+4.5,.78,.037)*.44;
		sky+=stars(q*16.7-7.5,.94,.048)*.81;
		ALBEDO=sky;
		ALPHA=1.0;
	} else {
		float r=length(p);
		float a=atan(p.y,p.x);
		float aa=clamp(fwidth(r),.002,.03);
		float disc=1.0-smoothstep(.61-aa,.61+aa,r);
		vec2 curl=vec2(grain(p*11.5),grain(p*13.5+5.0));
		float cells=grain(p*53.0+curl*4.5);
		float loops=grain(p*15.0+curl*2.0);
		float surface_heat=smoothstep(.14,.91,.44*cells+.56*loops);
		float limb=sqrt(max(0.0,1.0-pow(min(r/.61,1.0),2.0)));
		vec3 face=mix(vec3(.82,.15,.034),vec3(1.0,.90,.52),surface_heat*(.48+.52*limb));
		float ridge=grain(vec2(cos(a),sin(a))*17.0);
		float corona=exp(-(8.5+ridge*6.5)*max(0.0,r-.61))*(1.0-smoothstep(.72,.99,r));
		vec3 flare=mix(vec3(.83,.16,.038),vec3(1.0,.67,.19),ridge);
		ALBEDO=mix(flare,face,disc);
		ALPHA=max(disc,corona*(.22+ridge*.19));
	}
}
