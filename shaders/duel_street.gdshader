shader_type spatial;
#include "res://shaders/duel_surface.gdshaderinc"
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D timber : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D timber_n : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D timber_r : repeat_enable, filter_linear_mipmap;
uniform sampler2D iron : repeat_enable, filter_linear_mipmap;
uniform sampler2D iron_n : repeat_enable, filter_linear_mipmap;
uniform sampler2D iron_r : repeat_enable, filter_linear_mipmap;
uniform sampler2D cliff : repeat_enable, filter_linear_mipmap;
uniform sampler2D cliff_n : repeat_enable, filter_linear_mipmap;
uniform float lamps = 0.;
uniform float rain = 0.;
uniform float wind = 0.;
varying vec3 pos;
varying vec3 axis;
varying vec4 swatch;
varying vec3 dims;
varying vec3 local;
varying float seed;
void vertex(){
	swatch = INSTANCE_CUSTOM;
	dims = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	vec3 center = MODEL_MATRIX[3].xyz;
	seed = fract(sin(dot(center.xz,vec2(63.47,8.69)))*371.7);
	local = VERTEX*dims;
	if(swatch.a>1.5 && swatch.a<2.5 && length(center.xz)>31.){
		// Break the repeated cylindrical rims of the distant mesas.
		float cut = sin(VERTEX.x*9.+seed*28.)*sin(VERTEX.z*6.+seed*11.);
		VERTEX.xz *= 1.+.19*cut;
		VERTEX.y += cut*.067;
	}
	if(swatch.a>3.5){
		VERTEX.x += max(0.,VERTEX.y+.48)*sin(center.x*4.+wind*2.8+center.z)*.95;
	}
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	axis = abs(normalize(MODEL_NORMAL_MATRIX*NORMAL));
}
void fragment(){
	float type = swatch.a;
	float ao = .53+.47*smoothstep(.0,.66,pos.y);
	vec2 p = axis.y>.72 ? local.xz : vec2(axis.x>axis.z?local.z:local.x,local.y);
	vec2 tile = p+vec2(seed,seed*.57);
	float dust = texture(grain,pos.xz*.171+pos.y*.16).b;
	vec3 base = swatch.rgb;
	vec2 slopes = vec2(0.);
	float rough = .84;
	float depth = 1.;
	if(type<.5){
		// Rotate the cut for upright posts. The UVs travel with the freight train.
		bool upright = dims.y>max(dims.x,dims.z)*1.7;
		tile = (upright?p.yx:p)*vec2(.35,.53)+vec2(seed,seed*.71);
		vec3 scan = texture(timber,tile).rgb;
		float value = dot(scan,vec3(.31,.59,.10));
		float wear = smoothstep(.29,.46,value+.09*dust);
		vec3 raw = vec3(.44,.225,.117)*scan*3.2;
		base = mix(base,raw,.12+.65*wear);
		base *= clamp(.97+5.1*(value-.25),.22,1.55);
		float lip = 1.-smoothstep(.0,.022,min(abs(.5*dims.y-local.y),abs(.5*dims.y+local.y)));
		base += vec3(.036,.022,.009)*lip*(1.-axis.y);
		slopes = texture(timber_n,tile).rg*2.-1.;
		rough = texture(timber_r,tile).r*.54+.33;
		depth = 1.42;
	} else if(type<1.5){
		tile *= .83;
		vec3 scan = texture(iron,tile).rgb;
		float rust = smoothstep(.26,.58,scan.r-scan.b);
		base = mix(base*(.62+scan.b),vec3(.34,.126,.043),rust*.76);
		slopes = texture(iron_n,tile).rg*2.-1.;
		rough = texture(iron_r,tile).r*.6+.14;
		METALLIC = .67-rust*.42;
	} else if(type<2.5){
		tile = vec2(axis.x>axis.z?pos.z:pos.x,pos.y)*vec2(.16,.23)+seed;
		vec3 rock = texture(cliff,tile).rgb;
		float bands = sin(pos.y*3.5+rock.r*4.+pos.x*.15);
		base *= clamp(1.+(rock.r-.38)*3.6+bands*.079,.28,1.6);
		slopes = texture(cliff_n,tile).rg*2.-1.;
		depth = 1.23;
	} else if(type<3.5){
		float gradient = .5+.5*abs(cos(p.y*1.84));
		float warmth = (.64+sin(p.x*25.)*.08+.21*seed)*gradient;
		base *= .29+warmth*.32;
		EMISSION = base*(lamps+.045)*3.38*warmth;
		EMISSION += vec3(.08,.12,.19)*pow(1.-abs(dot(VIEW,NORMAL)),2.);
		rough = .22;
	} else {
		base *= .65+UV.y*.53;
	}
	NORMAL = surface_normal(NORMAL,VERTEX,tile,slopes,depth);
	ALBEDO = base*ao*(.86+.29*dust)*(1.-rain*.18);
	ROUGHNESS = rough*(1.-.4*rain);
}
