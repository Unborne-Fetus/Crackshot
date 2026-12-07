shader_type spatial;
render_mode cull_disabled;
uniform vec2 shear = vec2(0.0);
uniform float pressure = 0.0;
uniform vec3 gravity_sag = vec3(0.0);
uniform vec3 gravity_direction = vec3(0.0,-1.0,0.0);
uniform float seconds = 0.0;
uniform vec2 grip_uv = vec2(.5,.55);
uniform vec2 cloth_span = vec2(.621,.504);
uniform float contact_radius = .15;

void vertex() {
	vec2 relative = (UV-grip_uv)*cloth_span;
	vec2 gravity_plane = gravity_direction.xz;
	float vertical = smoothstep(.28,.85,length(gravity_plane));
	vec2 down = length(gravity_plane)>.001 ? normalize(gravity_plane) : vec2(0.0,1.0);
	vec2 across = vec2(down.y,-down.x);
	float u = dot(relative,across);
	float v = dot(relative,down);
	// The hand pins the centre. A short gathered cap wraps toward the
	// fingertips while the lower half fans into long asymmetric folds.
	float hand = smoothstep(.055,.145,length(relative));
	float upper = 1.0-smoothstep(-.16,.035,v);
	float lower = smoothstep(.01,.23,v);
	float outer = smoothstep(.035,.26,abs(u));
	float fan_width = mix(.49,1.04,smoothstep(-.14,.23,v));
	float wave = sin(u*47.0+v*7.0+.45)+.38*sin(u*85.0-v*11.0);
	float crease = wave*(.010+.024*lower)*hand;
	float gathered_u = u*fan_width + .016*sin(v*10.0+u*15.0)*hand;
	float gathered_v = v*(v<0.0 ? .48 : 1.36)+.10*hand*lower+.022*outer*lower*sin(u*12.0);
	vec2 hanging = across*gathered_u+down*gathered_v;
	VERTEX.xz += (hanging-relative)*vertical*hand;
	float cap_axis = u/.125;
	// Multiplication keeps the signed Gaussian defined on both sides.
	float cap = .047*upper*hand*exp(-cap_axis*cap_axis)*smoothstep(.012,.09,-v);
	float hanging_fold = max(.003,.012+crease+cap+.012*lower*outer);
	VERTEX.y = mix(VERTEX.y,hanging_fold,vertical*hand);
	// Preserve tangential drag and normal contact, rather than stretching
	// the pinned centre or forcing the skirt through the cleaning surface.
	vec2 span=(UV-grip_uv)*vec2(1.0,.81);
	float grip=smoothstep(.12,.30,length(span));
	float edge=smoothstep(contact_radius,.66,length(span))*grip;
	VERTEX.xz+=shear*edge;
	float fold=sin(UV.x*25.0+UV.y*9.0+seconds*5.0);
	VERTEX.y=VERTEX.y*(1.0-pressure*.30*(1.0-vertical))+pressure*edge*fold*.002;
	float bias=dot(down,span);
	float fall=edge*edge*(.82+.18*smoothstep(-.35,.35,bias));
	VERTEX+=gravity_sag*fall*mix(1.0,.38,vertical);
	VERTEX.y=mix(VERTEX.y,max(.002,VERTEX.y),smoothstep(0.0,.25,pressure));
}
void fragment() {
	// Reconstruct the normal from the deformed surface so the actual
	// fold ridges catch light. The stitched edge remains part of the mesh.
	vec3 bent = cross(dFdx(VERTEX),dFdy(VERTEX));
	if (dot(bent,bent)>.000000001) {
		bent=normalize(bent);
		NORMAL=dot(bent,NORMAL)<0.0 ? -bent : bent;
	}
	vec2 weave = UV*vec2(144.0,116.0);
	// Keep the average woven pigment when individual threads are subpixel.
	// Mean of the original waffle function across 100000 phase pairs.
	float weave_weight = 1.0-smoothstep(.55,3.0,max(fwidth(weave.x),fwidth(weave.y)));
	float waffle = .53565;
	if (weave_weight>.001) {
		waffle=mix(waffle,pow(abs(sin(weave.x)*sin(weave.y)),.6),weave_weight);
	}
	float grain=.87+.13*waffle;
	ALBEDO=COLOR.rgb*grain;
	ROUGHNESS=.96;
}
