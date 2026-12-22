shader_type canvas_item;
render_mode unshaded;
uniform float sting = 0.;
uniform float darken = .3;
void fragment() {
	vec2 offset = UV-.5;
	float edge = smoothstep(.055,.57,dot(offset,offset));
	float grain = fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))));
	COLOR = vec4(mix(vec3(.03,.027,.068),vec3(.61,.041,.028),sting), (.016+edge*darken+grain*.026));
}
