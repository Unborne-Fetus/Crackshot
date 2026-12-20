shader_type canvas_item;
render_mode unshaded;
// A single opt-in full-view color grade, behind gameplay and menu UI.
uniform sampler2D scene_tex : hint_screen_texture, repeat_disable, filter_linear;
float value(vec3 c){return dot(c,vec3(.2126,.7152,.0722));}
vec3 grade(vec3 c,vec2 uv,vec2 px) {
	float l=value(c);
	float dx=value(texture(scene_tex,uv+vec2(px.x,0.0)).rgb)-value(texture(scene_tex,uv-vec2(px.x,0.0)).rgb);
	float dy=value(texture(scene_tex,uv+vec2(0.0,px.y)).rgb)-value(texture(scene_tex,uv-vec2(0.0,px.y)).rgb);
	float edge=smoothstep(.16,.35,max(abs(dx),abs(dy)));
	float warmth=c.r-max(c.g,c.b);
	float pigment=smoothstep(.115,.34,warmth);
	// Separate warm ink, middle red and light paper without erasing the relief
	// within each family. Only the largest contrast changes get an ink keyline.
	vec3 ink=vec3(.046,.030,.029),burnt=vec3(.39,.079,.053);
	vec3 crimson=vec3(.77,.106,.075),paper=vec3(1.,.938,.798);
	vec3 neutral=mix(ink,burnt,smoothstep(.09,.37,l));
	neutral=mix(neutral,paper,smoothstep(.28,.71,l));
	vec3 printed=mix(ink,crimson,smoothstep(.045,.275,l));
	printed=mix(printed,vec3(.89,.31,.22),smoothstep(.34,.64,l)*.74);
	vec3 base=mix(neutral,printed,pigment);
	float highlight=smoothstep(.73,.97,l)*(1.-pigment);
	base=mix(base,paper,highlight*.55);
	float grain=(fract(sin(dot(floor(uv/px),vec2(14.13,57.71)))*5934.319)-.5)*.015;
	float fine_edge=edge*.22*(1.-smoothstep(.76,.94,l));
	return clamp(mix(base,ink,fine_edge)+vec3(grain),0.,1.);
}
void fragment() {
	COLOR=vec4(grade(texture(scene_tex,SCREEN_UV).rgb,SCREEN_UV,SCREEN_PIXEL_SIZE),1.0);
}
