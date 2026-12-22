shader_type spatial;
render_mode cull_disabled;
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
	float patina = texture(grit,uv*2.1).b;
	float grain = texture(grit,uv*5.).b;
	vec3 pigment = COLOR.rgb;
	float edge = pow(1.-abs(dot(NORMAL,VIEW)),3.4);
	float light = dot(pigment,vec3(.21,.72,.07));
	if(finish<.5){
		vec3 woven = felt * (.29+light*3.1) * (.7+.62*grain);
		float band = smoothstep(.76,.78,fract(rest.y*8.+.03*sin(rest.x*40.)));
		ALBEDO = mix(woven,pigment,clamp(light*1.35,.08,.94))*(1.-.11*band);
		ROUGHNESS = .85;
		EMISSION = felt * edge*.2;
	} else if(finish<3.5){
		vec3 metal = finish<1.5 ? enamel*(.28+light*3.8) : pigment*1.44;
		ALBEDO = metal*(.73+grain*.53);
		METALLIC = finish<1.5?.36:.72;
		ROUGHNESS = .24+patina*.32;
		EMISSION = vec3(.51,.32,.16)*edge*.3 + metal*.12;
	} else {
		ALBEDO = lamp;
		EMISSION = lamp*1.8;
		ROUGHNESS = .15;
	}
}
