shader_type canvas_item;
render_mode unshaded;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float sting = 0.;
uniform float darken = .3;
uniform float flash = 0.;
uniform float detail = 1.;

vec3 radiance(vec2 pos, float level){
	vec3 light = textureLod(scene,pos,level).rgb;
	return light*smoothstep(.57,.99,dot(light,vec3(.34,.56,.10)));
}
void fragment() {
	vec2 offset = UV-.5;
	float edge = smoothstep(.045,.53,dot(offset,offset));
	float grain = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))));
	vec3 image = textureLod(scene,SCREEN_UV,0.).rgb;
	float y = dot(image,vec3(.22,.70,.08));
	vec3 shade = vec3(-.024,.014,.045)*(1.-smoothstep(.18,.66,y));
	vec3 color = image + shade + .35*image*(1.-image)*(2.*image-1.);
	if(detail>.5){
		vec3 bloom = radiance(SCREEN_UV,2.)*.18 + radiance(SCREEN_UV,4.)*.32;
		vec2 shift = vec2(.037,0.);
		bloom += (radiance(SCREEN_UV+shift,4.)+radiance(SCREEN_UV-shift,4.))*.097;
		if(detail>1.5){
			bloom += radiance(SCREEN_UV,5.)*.21;
			color += (image-textureLod(scene,SCREEN_UV,1.).rgb)*.14;
		}
		color += bloom*(1.-color)*vec3(1.,.83,.61);
	}
	color += vec3(1.,.59,.23)*flash*.135*(1.-y);
	color = mix(color,vec3(.016,.018,.047),edge*darken);
	color = mix(color,vec3(.69,.038,.025),sting*(edge*.66+.04));
	COLOR = vec4(color+(grain-.5)*.022,1.);
}
