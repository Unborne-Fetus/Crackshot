shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 base_tint : source_color = vec4(.188,.173,.153,1.0);
uniform float base_roughness = .43;
varying vec3 cabinet_point;

float ink(vec3 p) {
	p = fract(p * vec3(.1031,.11369,.13787));
	p += dot(p,p.yzx + 19.19);
	return fract((p.x+p.y)*p.z);
}

float fleck(vec3 at) {
	vec3 cell = floor(at);
	vec3 f = fract(at);
	f = f*f*(3.0-2.0*f);
	vec4 a = vec4(ink(cell),ink(cell+vec3(1,0,0)),ink(cell+vec3(0,1,0)),ink(cell+vec3(1,1,0)));
	vec4 b = vec4(ink(cell+vec3(0,0,1)),ink(cell+vec3(1,0,1)),ink(cell+vec3(0,1,1)),ink(cell+vec3(1,1,1)));
	return mix(mix(mix(a.x,a.y,f.x),mix(a.z,a.w,f.x),f.y),mix(mix(b.x,b.y,f.x),mix(b.z,b.w,f.x),f.y),f.z);
}

void vertex() {
	cabinet_point = VERTEX;
}

void fragment() {
	// Pressed phenolic: slight warm resin swirls and smaller wood-flour
	// stipple, not plated steel or exposed natural wood. Details live in
	// cabinet coordinates, so adjoining curves and the front stay coherent.
	vec3 body = cabinet_point * vec3(18.0,35.0,30.0);
	float swirls = fleck(body + vec3(0.0,3.7,5.6));
	vec3 pulp = cabinet_point*480.0;
	float fade = 1.0-smoothstep(.24,1.0,length(fwidth(pulp)));
	float grain = fade > .001 ? (fleck(pulp)-.5)*fade : 0.0;
	float resin = smoothstep(.21,.84,swirls)-.5;
	ALBEDO = base_tint.rgb*(1.0+resin*vec3(.69,.35,.13)+grain*.35);
	ROUGHNESS = clamp(base_roughness + resin*.27 + grain*.22,.25,.72);
}
