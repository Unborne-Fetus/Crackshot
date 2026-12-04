shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float finish_value : hint_range(.0,1.4) = 1.0;
varying vec3 part_local;
varying vec3 original_normal;
void vertex() {
	part_local=VERTEX;
	original_normal=NORMAL;
}

float grain_hash(vec2 p) {
	vec3 a=fract(p.xyx*vec3(.1031,.11369,.13787));
	a+=dot(a,a.yzx+19.91);
	return fract((a.x+a.y)*a.z);
}
float grain_cloud(vec2 p) {
	vec2 cell=floor(p);
	vec2 u=fract(p);
	u=u*u*(3.0-2.0*u);
	return mix(mix(grain_hash(cell),grain_hash(cell+vec2(1,0)),u.x),
		mix(grain_hash(cell+vec2(0,1)),grain_hash(cell+vec2(1,1)),u.x),u.y);
}

void fragment() {
	// Two meter-scale directions share the same lengthwise rosewood grain.
	float side=smoothstep(.22,.83,abs(normalize(original_normal).x));
	vec2 uv=vec2(part_local.z,mix(part_local.x,part_local.y,side));
	float fold = (grain_cloud(uv*vec2(5.50,33.0))-.5)*2.63
		+ sin(uv.x*16.1)*(.21+.29*grain_cloud(uv*vec2(18.0,32.0)));
	float band = uv.y*58.0 + fold + .43*grain_cloud(uv*vec2(12.3,82.0));
	float blur = clamp(length(fwidth(vec2(band,uv.x*3.2))),.023,.28);
	float river = abs(fract(band)-.49);
	float blackwood = (1.0-smoothstep(.120-blur,.218+blur,river)) *
		(.34+.66*smoothstep(.25,.65,grain_cloud(uv*vec2(7.77,34.10))));
	float cocoa = grain_cloud(uv*vec2(13.1,62.5));
	vec3 chocolate=vec3(.182,.073,.061);
	vec3 plum=vec3(.053,.022,.041);
	vec3 warm=vec3(.301,.117,.083);
	vec3 grain=mix(chocolate,warm,cocoa*.68);
	grain=mix(grain,plum,blackwood*.81);
	float micro=grain_cloud(uv*vec2(89.,1223.));
	float detail=1.0-smoothstep(.002,.012,length(fwidth(uv)));
	float sheen=pow(1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.,1.),2.3);
	ALBEDO=grain*finish_value*(.95+.12*micro*detail) + vec3(.032,.014,.012)*sheen;
	ROUGHNESS=.37+.09*blackwood+.055*(micro-.5)*detail-.052*sheen;
	METALLIC=0.0;
	SPECULAR=.57;
}
