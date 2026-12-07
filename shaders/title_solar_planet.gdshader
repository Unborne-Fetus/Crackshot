shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform sampler2D sky_detail : filter_linear_mipmap, repeat_disable;
uniform sampler2D basin_survey : source_color, filter_linear, repeat_disable;
uniform int body_kind = 0;
uniform vec3 local_sun = vec3(-0.45,0.46,0.77);
varying vec3 sphere;

float hash21(vec2 a) {
	return fract(sin(dot(a,vec2(127.1,311.7)))*43758.5453);
}
float field(vec2 a) {
	vec2 i=floor(a);
	vec2 f=fract(a);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+1.0),f.x),f.y);
}

// Average unresolved procedural cells rather than letting tiny planets
// flicker between individual noise peaks while the title camera moves.
float resolved_field(vec2 at, vec2 footprint) {
	float weight=1.0-smoothstep(.24,1.2,length(footprint));
	return weight>.001 ? mix(.5,field(at),weight) : .5;
}

void vertex() {
	sphere = normalize(VERTEX);
}
void fragment() {
	vec3 n=normalize(sphere);
	vec2 projection=n.xy+n.z*vec2(.22,-.17);
	vec2 footprint=fwidth(projection);
	float province=.5;
	if (body_kind==0 || body_kind==3) {
		province=resolved_field(projection*5.6+vec2(4.3,8.6),footprint*5.6)
			+.34*(resolved_field(projection*15.0,footprint*15.0)-.5);
	}
	vec3 base;
	vec3 rim;
	if (body_kind==0) {
		// The playable hemisphere includes samples of actual Ashfall Basin
		// ground, water and relief. The rest of the planet is illustrative.
		vec3 soil=mix(vec3(.25,.11,.062),vec3(.63,.39,.21),province);
		base=mix(vec3(.044,.10,.14),soil,smoothstep(.38,.54,province));
		vec2 survey=n.xy*vec2(.80,-.80)+.5;
		vec2 mask=1.0-smoothstep(vec2(.29),vec2(.50),abs(survey-.5));
		vec3 real_ground=texture(basin_survey,clamp(survey,vec2(.01),vec2(.99))).rgb;
		base=mix(base,real_ground,mask.x*mask.y*smoothstep(.22,.50,n.z));
		rim=vec3(.42,.30,.16);
	} else if (body_kind==1) {
		// Blue/copper ringed giant: same storm atlas packet as basin_sky.
		vec2 bands=vec2(dot(n,vec3(.710,.700,0))+.23*n.z,dot(n,vec3(-.670,.660,.339)));
		vec2 uv=clamp(bands*.468+.5,vec2(.031),vec2(.969));
		vec3 storm=texture(sky_detail,vec2((uv.x+1.0)*.5,uv.y)).rgb;
		base=mix(vec3(.24,.39,.65),vec3(.86,.64,.42),smoothstep(.22,.68,storm.g))*(.64+.69*storm.r);
		rim=vec3(.25,.36,.67);
	} else if (body_kind==2) {
		// Ochre cratered satellite: same relief packet as basin_sky.
		vec2 uv=clamp(n.xy*.468+.5,vec2(.031),vec2(.969));
		vec3 rocky=texture(sky_detail,vec2(uv.x*.5,uv.y)).rgb;
		base=mix(vec3(.41,.15,.091),vec3(.92,.50,.24),smoothstep(.22,.71,rocky.r))*(.70+.43*rocky.r);
		rim=vec3(.48,.19,.085);
	} else {
		// Blue-green verdant body follows the skybox's forest/ocean palette.
		float detail=resolved_field(projection*31.0+2.8,footprint*31.0);
		float land=smoothstep(.47,.54,province);
		vec3 sea=mix(vec3(.029,.10,.19),vec3(.10,.43,.38),detail);
		vec3 forest=mix(vec3(.08,.24,.07),vec3(.48,.66,.26),detail);
		vec2 cloud_scale=vec2(7.0,17.0);
		float cloud_weight=1.0-smoothstep(.24,1.2,length(footprint*cloud_scale));
		// Mean of the thresholded mask, sampled over 100000 points.
		float clouds=.23858;
		if (cloud_weight>.001) {
			clouds=mix(clouds,smoothstep(.59,.76,field(projection*cloud_scale+9.0)),cloud_weight);
		}
		base=mix(mix(sea,forest,land),vec3(.60,.70,.68),clouds*.59);
		rim=vec3(.13,.55,.55);
	}
	float diffuse=smoothstep(-.17,.98,dot(n,normalize(local_sun)));
	float facing=pow(clamp(1.0-abs(n.z),0.0,1.0),3.6);
	ALBEDO=base*(.16+.91*diffuse)+rim*facing*(.20+.42*diffuse);
}
