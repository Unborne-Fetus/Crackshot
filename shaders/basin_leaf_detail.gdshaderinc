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
