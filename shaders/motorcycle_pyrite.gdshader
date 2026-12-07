shader_type spatial;
render_mode cull_disabled;
uniform bool bezel = false;

// Local mineral strata, not a yellow paint overlay. Flat, angular
// microfacets alternate dark sulfate inclusions and brassy planes.
vec2 grain_key(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(.1031,.11369,.13787));
	p += dot(p,p.yzx+19.19);
	return fract((p.xx+p.yz)*p.zy);
}
void fragment() {
	vec2 stone = UV * vec2(23.0,13.5);
	// Fade the crystal microfacets before their footprint exceeds one pixel.
	float footprint = max(fwidth(stone.x),fwidth(stone.y));
	float detail = 1.0-smoothstep(.24,.90,footprint);
	vec2 cell = floor(stone);
	vec2 local = fract(stone);
	float first = 20.0;
	float second = 20.0;
	vec2 facet = vec2(0.0);
	vec2 identity = vec2(0.0);
	if (detail>.001) {
	for (int y=-1;y<=1;y++) {
		for (int x=-1;x<=1;x++) {
			vec2 step_cell=vec2(float(x),float(y));
			vec2 key=grain_key(cell+step_cell);
			vec2 d = step_cell + mix(vec2(.13),vec2(.87),key) - local;
			// Chebyshev crystal grain has flatter, square mineral faces.
			float rank=max(abs(d.x+d.y*.28),abs(d.y-d.x*.13));
			if (rank<first) {
				second=first;
				first=rank;
				facet=d;
				identity=key;
			} else {
				second=min(second,rank);
			}
		}
	}
	}
	float split = smoothstep(-.025,.025,facet.x+facet.y*.48);
	float mineral = mix(.54,smoothstep(.08,.78,identity.x*.71+identity.y*.27+split*.18),detail);
	float seam=(1.0-smoothstep(.012,.066+min(.08,footprint*.20),second-first))*detail;
	vec3 bronze=vec3(.251,.188,.088);
	vec3 brass=vec3(.738,.573,.292);
	vec3 color=mix(bronze,brass,mineral);
	color=mix(color,vec3(.139,.119,.090),.49*seam);
	float strata=smoothstep(.43,.62,abs(fract((stone.x*.15-stone.y*.21+identity.y*.6))-.5));
	color=mix(color,vec3(.86,.72,.45),strata*.16*detail);
	ALBEDO=color*(bezel ? 1.13 : .85);
	METALLIC=.56 + mineral*.23;
	ROUGHNESS=.21 + .15*(1.0-mineral) + .11*seam;
	SPECULAR=.53;
}
