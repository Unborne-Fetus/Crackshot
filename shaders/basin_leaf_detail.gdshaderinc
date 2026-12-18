// UV.x -3 to -4 encodes across the blade; UV.y runs from root to tip.
// Bark and unmapped stems retain their own shading. No extra textures.
vec2 basin_leaf_detail(vec2 leaf_uv, float depth) {
	vec2 coord = vec2(-leaf_uv.x-3.0,leaf_uv.y);
	float side = abs(coord.x-.5);
	float fade = 1.0-smoothstep(12.0,46.0,depth);
	vec2 footprint = fwidth(coord);
	float edge = max(footprint.x,.012);
	float midrib = (1.0-smoothstep(.018,.034+edge,side)) * (1.0-smoothstep(.075,.21,footprint.x));
	float phase = coord.y*7.0-side*2.4+.12*sin(coord.y*12.0);
	float vein_dist = abs(fract(phase+.5)-.5);
	float vein_width = max(fwidth(phase),.024);
	float veins = (1.0-smoothstep(.032,.062+vein_width,vein_dist))*(1.0-smoothstep(.12,.40,vein_width));
	veins *= smoothstep(.05,.15,side)*(1.0-smoothstep(.37,.50,side));
	float mottling = sin(coord.y*23.0+coord.x*9.0)*sin(coord.x*15.0-coord.y*11.0);
	float grain = mottling*(1.0-smoothstep(.025,.12,max(footprint.x,footprint.y)));
	float tone = 1.0 + fade*(.10*midrib-.095*veins+.032*grain);
	float wax = fade*(.055*midrib+.022*grain);
	return vec2(tone,wax);
}

// Actual low-relief venation, not just a line painted into the pigment.
// The view-space tangent frame stays oriented on turned/drooping blades.
vec3 basin_leaf_vein_normal(vec2 uv,vec3 n,vec3 position,float depth,float strength) {
	vec2 q=vec2(-uv.x-3.0,uv.y);
	float side=abs(q.x-.5);
	float width=max(fwidth(q.x),.006);
	float close=(1.0-smoothstep(7.0,29.0,depth))*(1.0-smoothstep(.056,.16,width));
	float midrib=exp(-side*side/(.00065+width*.015));
	float arm=q.y*9.9-side*(2.69+side*2.7);
	float veins=exp(-abs(fract(arm+.5)-.5)*26.0)*
		smoothstep(.058,.14,side)*(1.0-smoothstep(.32,.48,side))*
		(1.0-smoothstep(.19,.40,fwidth(arm)));
	float relief_height=(midrib*.0086+veins*.0038)*close;
	vec3 dx=dFdx(position);
	vec3 dy=dFdy(position);
	vec3 tangent_x=cross(dy,n);
	vec3 tangent_y=cross(n,dx);
	float determinant=dot(dx,tangent_x);
	vec3 bump=sign(determinant)*(dFdx(relief_height)*tangent_x+dFdy(relief_height)*tangent_y)/
		max(abs(determinant),.00002);
	return normalize(n-bump*min(strength,.18/max(length(bump),.001)));
}
