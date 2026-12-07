shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform float seed = 0.0;
uniform float opacity = 0.0;

void fragment() {
	vec2 at = (UV-.5)*2.;
	float angle = atan(at.y,at.x);
	float fringe = .77 + .08*sin(5.*angle+seed*6.28) + .03*sin(11.*angle-seed*6.28);
	float radius = length(at);
	float shape = 1.-smoothstep(fringe-.11,fringe,radius);
	float center = 1.-smoothstep(.08,.73,radius);
	ALBEDO = mix(vec3(.25,.033,.058),vec3(.107,.018,.031),center*.69);
	ALPHA = opacity*shape*(.62+.17*center);
}
