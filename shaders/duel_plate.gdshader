shader_type spatial;
uniform sampler2D grit : repeat_enable, filter_linear_mipmap;
varying vec3 p;

void vertex(){
	p = VERTEX;
}

void fragment(){
	// A rolled rim, recessed center and fine horizontal tooling marks.
	vec2 margin = min(UV,1.-UV) * vec2(2.1,1.);
	float edge = min(margin.x,margin.y);
	float rim = 1.-smoothstep(.012,.047,edge);
	float seam = 1.-smoothstep(.003,.013,abs(edge-.07));
	float grain = texture(grit,p.xy*vec2(5.,35.)).b;
	float dirt = texture(grit,p.xy*2.4).b;
	float wear = smoothstep(.45,.86,grain*.6+dirt*.4);
	vec3 steel = mix(vec3(.071,.127,.205),vec3(.29,.38,.48),grain*.74);
	ALBEDO = mix(steel,vec3(.87,.75,.55),rim*(.36+.63*wear))*(1.-seam*.75);
	ROUGHNESS = .24+.26*dirt;
	METALLIC = .69;
	float strip = exp(-abs(reflect(-VIEW,NORMAL).y-.32)*8.);
	EMISSION = steel*(.24+.22*grain)+vec3(.12,.17,.21)*strip+rim*vec3(.16,.12,.081);
}
