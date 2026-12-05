shader_type spatial;
render_mode cull_disabled;
uniform vec2 shear = vec2(0.0);
uniform float pressure = 0.0;
uniform float seconds = 0.0;
void vertex() {
	vec2 centered=UV-vec2(.5);
	float edge=smoothstep(.15,.70,length(centered));
	// The centre follows the hand; the loose edges trail and wrinkle.
	VERTEX.xz+=shear*edge;
	float fold=sin(UV.x*25.0+UV.y*9.0+seconds*5.0);
	VERTEX.y=max(.002,VERTEX.y*(1.0-pressure*.48)+pressure*edge*fold*.002);
}
void fragment() {
	float grain=.95+.05*sin(UV.x*420.0)*sin(UV.y*360.0);
	ALBEDO=COLOR.rgb*grain;
	ROUGHNESS=.96;
}
