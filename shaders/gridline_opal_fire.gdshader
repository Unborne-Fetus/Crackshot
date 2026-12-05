shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

uniform bool blue_opalite = false;
varying vec3 stone_site;
void vertex() {
	stone_site = VERTEX;
}

vec2 hash22(vec2 cell) {
	vec3 h=fract(cell.xyx*vec3(.1031,.11369,.13787));
	h+=dot(h,h.zxy+19.19);
	return fract((h.xx+h.yz)*h.zy);
}

float mist(vec2 p) {
	vec2 q=floor(p);
	vec2 u=fract(p);
	u=u*u*(3.0-2.0*u);
	return mix(mix(hash22(q).x,hash22(q+vec2(1,0)).x,u.x),
		mix(hash22(q+vec2(0,1)).x,hash22(q+vec2(1,1)).x,u.x),u.y);
}

vec3 spectrum(float h) {
	// Saturated spectral color, [crimson→yellow→green→cyan→purple]. The
	// strongest green/cyan and magenta signatures read through the glaze.
	vec3 color=clamp(abs(fract(h+vec3(0.0,.666667,.333333))*6.0-3.0)-1.0,0.0,1.0);
	return mix(vec3(.045),color*.94+vec3(.03),.93);
}

vec4 fracture_cells(vec2 at,vec3 eye,float facing,float offset) {
	vec2 cell=floor(at);
	vec2 local=fract(at);
	float nearest=10.0;
	float rival=10.0;
	vec2 seed=vec2(0.);
	vec2 peak=vec2(0.);
	for (int j=-1;j<=1;j++) {
		for (int i=-1;i<=1;i++) {
			vec2 step_at=vec2(float(i),float(j));
			vec2 jitter=hash22(cell+step_at+vec2(offset,2.8));
			vec2 r=step_at+.16+.68*jitter-local;
			// A little asymmetry breaks the silhouette of neighboring grains.
			float d=dot(r*vec2(1.0,.75),r*vec2(1.0,.75));
			if(d<nearest) {
				rival=nearest; nearest=d; seed=jitter; peak=r;
			} else {
				rival=min(d,rival);
			}
		}
	}
	float chip=mist(at*2.24+seed*8.3);
	float broken=smoothstep(.19,.48,chip)*smoothstep(.048,.23,rival-nearest);
	float cluster=smoothstep(.17,.63,mist(at*.46+vec2(5.23,9.19)));
	// Every viewing angle has a subset of microfacets with optical fire.
	// Move the eye and differently oriented patches light up/hue shift.
	float view_phase=dot(eye,vec3(.91,-.45,.72));
	float facet=sin(seed.y*25.133+view_phase*4.64+facing*2.75)*.5+.5;
	float play=.29+.71*smoothstep(.14,.81,facet);
	float hue=fract(seed.x+.237*view_phase+.19*facing+chip*.065);
	float polish=1.0-smoothstep(.21,.80,length(fwidth(at)));
	float mask=broken*cluster*play*polish;
	return vec4(spectrum(hue),mask);
}

void fragment() {
	vec3 n=normalize(NORMAL);
	vec3 v=normalize(VIEW);
	float facing=max(0.,dot(n,v));
	float grazing=pow(1.0-facing,1.65);
	float around=atan(stone_site.z,stone_site.x);
	vec2 at=vec2(stone_site.y*139.0,around*4.4);
	// Slightly irregular sheets with a secondary scale of smaller flashes.
	vec2 drift=vec2(mist(at*.22+5.13),mist(at*.17+9.83))-.5;
	at+=drift*.71;
	vec3 eye=reflect(-v,n);
	vec4 coarse=fracture_cells(at,eye,facing,7.9);
	vec4 fine=fracture_cells(at*1.67+vec2(2.1,-1.7),eye,facing,19.9);
	float silver=mist(at*.22);
	vec3 cloud=vec3(.65,.72,.76)+vec3(.20,.18,.16)*silver;
	// A quiet, clear meniscus channel still crosses the silver mineral
	// base. Patches reach all sides, rather than being confined to edges.
	float sightline=smoothstep(.56,.94,facing)
		*(1.0-smoothstep(.003,.035,abs(stone_site.z)));
	float fire=clamp(.98*coarse.a+.54*fine.a,0.,.91)*(1.0-.51*sightline);
	vec3 flashes=(coarse.rgb*coarse.a+.57*fine.rgb*fine.a)
		/max(.001,coarse.a+.57*fine.a);
		if (blue_opalite) {
		cloud=mix(vec3(.12,.38,.69),vec3(.48,.80,.91),silver*.75);
		flashes=mix(flashes,flashes*vec3(.52,.92,1.10)+vec3(.03,.09,.16),.36);
	}
	ALBEDO=mix(cloud,flashes,min(.90,fire*1.34));
	ROUGHNESS=.185+.08*grazing+.045*silver-.055*fire;
	METALLIC=0.;
	SPECULAR=.79;
	ALPHA=.26+.28*grazing+.29*fire-.093*sightline;
}
