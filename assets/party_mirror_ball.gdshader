shader_type spatial;
render_mode shadows_disabled;
uniform float palette_phase = 0.0;
void fragment() {
	vec2 tiles=UV*vec2(48.0,24.0);
	vec2 edge=abs(fract(tiles)-0.5);
	float tile=1.0-smoothstep(0.455,0.49,max(edge.x,edge.y));
	float shade=fract(sin(dot(floor(tiles),vec2(12.9898,78.233)))*43758.5453);
	float hue=palette_phase+floor(tiles.x)/48.0+floor(tiles.y)/72.0;
	vec3 rainbow=0.55+0.45*cos(6.2831853*(hue+vec3(0.0,0.6666667,0.3333333)));
	vec3 silver=mix(vec3(0.22),vec3(0.8),shade);
	ALBEDO=mix(vec3(0.035),mix(silver,rainbow,0.40),tile);
	METALLIC=0.85;
	ROUGHNESS=mix(0.68,0.17,tile);
	EMISSION=rainbow*tile*0.32;
}
