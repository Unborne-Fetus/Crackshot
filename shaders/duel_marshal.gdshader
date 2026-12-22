shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/duel_surface.gdshaderinc"
uniform sampler2D linen : repeat_enable, filter_linear_mipmap;
uniform sampler2D linen_n : repeat_enable, filter_linear_mipmap;
uniform sampler2D metal_map : repeat_enable, filter_linear_mipmap;
uniform sampler2D metal_map_n : repeat_enable, filter_linear_mipmap;
uniform sampler2D metal_map_r : repeat_enable, filter_linear_mipmap;
uniform vec3 enamel : source_color;
uniform vec3 felt : source_color;
uniform vec3 lamp : source_color;
uniform float finish;
uniform sampler2D grit : repeat_enable, filter_linear_mipmap;
varying vec3 rest;
void vertex(){
	rest = VERTEX;
}
void fragment(){
	vec2 uv = rest.xy + rest.z*vec2(.31,.4);
	vec2 fabric = uv*1.32;
	vec2 plate = uv*.89;
	float patina = texture(metal_map_r,plate).r;
	vec2 bump = vec2(0.);
	vec2 mapping = plate;
	float grain = texture(grit,uv*5.).b;
	vec3 pigment = COLOR.rgb;
	float edge = pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),2.7);
	float key = max(0.,dot(NORMAL,normalize(vec3(-.64,.47,.58))));
	float wear = smoothstep(.42,.72,patina*.32+grain*.68);
	float light = dot(pigment,vec3(.21,.72,.07));
	if(finish<.5){
		vec3 woven = felt * (.29+light*3.1) * (.7+.62*grain);
		float band = smoothstep(.76,.78,fract(rest.y*8.+.03*sin(rest.x*40.)));
		ALBEDO = mix(woven,pigment,clamp(light*1.35,.08,.94))*(1.-.11*band);
		float weave = texture(linen,fabric).g-.67;
		bump = texture(linen_n,fabric).rg*2.-1.;
		mapping = fabric;
		float fade = 1.-smoothstep(.001,.013,length(fwidth(uv)));
		float trim = abs(fract(uv.x*3.7+abs(fract(uv.y*5.)-.5))-.5);
		float embroidery = (1.-smoothstep(.021,.046,trim))*smoothstep(.18,.23,fract(uv.y*5.))*fade;
		ALBEDO *= clamp(.93+.14*grain+3.8*weave,.48,1.46);
		ALBEDO = mix(ALBEDO,vec3(.86,.54,.19),embroidery*.34);
		ROUGHNESS = .85;
		EMISSION = felt * (edge*.31+.066*key);
	} else if(finish<3.5){
		vec3 metal = finish<1.5 ? enamel*(.28+light*3.8) : pigment*1.44;
		vec3 oxidation = texture(metal_map,plate).rgb;
		bump = texture(metal_map_n,plate).rg*2.-1.;
		float tarnish = smoothstep(.39,.61,oxidation.r-oxidation.b);
		ALBEDO = mix(metal,vec3(.235,.091,.034),tarnish*.47)*(.47+grain*.41+oxidation.b*.84);
		METALLIC = finish<1.5?.36:.72;
		ALBEDO = mix(ALBEDO,vec3(.64,.48,.32),wear*(.11+.37*edge));
		ROUGHNESS = .18+patina*.34;
		vec3 reflection = reflect(-VIEW,NORMAL);
		float strip = exp(-abs(reflection.y-.42)*12.);
		vec3 glint = mix(vec3(.34,.54,.86),vec3(1.,.63,.32),key);
		EMISSION = glint*(edge*.38+strip*.14+key*.093) + metal*.15;
	} else {
		ALBEDO = lamp;
		EMISSION = lamp*1.8;
		ROUGHNESS = .15;
	}
	NORMAL = surface_normal(NORMAL,VERTEX,mapping,bump,1.25);
}
