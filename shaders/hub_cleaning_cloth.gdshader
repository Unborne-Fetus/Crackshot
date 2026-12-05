shader_type spatial;
render_mode cull_disabled;
uniform vec2 shear = vec2(0.0);
uniform float pressure = 0.0;
uniform vec3 gravity_sag = vec3(0.0);
uniform float seconds = 0.0;
uniform vec2 grip_uv = vec2(.5,.55);
uniform float contact_radius = .15;
void vertex() {
	vec2 centered=UV-vec2(.5);
	vec2 span=(UV-grip_uv)*vec2(1.0,.81);
	float grip=smoothstep(.12,.30,length(span));
	float edge=smoothstep(contact_radius,.66,length(span))*grip;
	// The centre follows the hand; the loose edges trail and wrinkle.
	VERTEX.xz+=shear*edge;
	float fold=sin(UV.x*25.0+UV.y*9.0+seconds*5.0);
	VERTEX.y=VERTEX.y*(1.0-pressure*.48)+pressure*edge*fold*.002;
	float bias=dot(normalize(vec2(gravity_sag.x,gravity_sag.z)+vec2(.00001)),span);
	float fall=edge*edge*(.82+.18*smoothstep(-.35,.35,bias));
	VERTEX+=gravity_sag*fall;
	// The supported footprint stays near the contact plane. The outer
	// fabric can drape tangentially but never penetrates the plane.
	VERTEX.y=mix(VERTEX.y,max(.002,VERTEX.y),smoothstep(0.0,.25,pressure));
}
void fragment() {
	float grain=.95+.05*sin(UV.x*420.0)*sin(UV.y*360.0);
	ALBEDO=COLOR.rgb*grain;
	ROUGHNESS=.96;
}
