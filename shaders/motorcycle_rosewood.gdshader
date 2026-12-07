shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float finish_value : hint_range(.0,1.4) = 1.0;
uniform bool turned_stock = false;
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
	if (turned_stock) {
		uv=vec2(part_local.y,part_local.x+part_local.z*.63);
	}
	// Much narrower, almost straight fibers than the discarded reskin.
	// Dark burgundy pores sit inside russet heartwood, not orange varnish.
	float mottle = grain_cloud(uv*vec2(5.8,22.0));
	float drift = (grain_cloud(uv*vec2(3.1,24.0))-.5)*.68;
	float line = uv.y*142.0+drift+(grain_cloud(uv*vec2(12.0,94.0))-.5)*.51;
	// Noise can cancel the linear grain derivative at isolated pixels.
	// The underlying fiber spacing remains the minimum footprint.
	float aa = max(.009,max(fwidth(line),fwidth(uv.y)*142.0));
	float mottle_detail=1.0-smoothstep(.22,.95,length(fwidth(uv*vec2(5.8,22.0))));
	float width = mix(.065,.217,mottle);
	float fiber_detail = 1.0-smoothstep(.21,1.0,aa);
	// Integrate the resolved groove profile over one complete period.
	// At subpixel distances it remains a dark pigment contribution,
	// rather than disappearing and brightening the entire finish.
	float average_width = mix(.141,width,mottle_detail);
	float vein_mean = 2.0*average_width+.0626;
	float resolved_vein = 1.0-smoothstep(width,width+.059+aa*.4,abs(fract(line)-.5));
	float vein = mix(vein_mean,resolved_vein,fiber_detail);
	float quiet = mix(.50,smoothstep(.14,.86,mottle),mottle_detail);
	vec3 plum = vec3(.040,.009,.018);
	vec3 burgundy = vec3(.097,.023,.027);
	vec3 russet = vec3(.212,.065,.052);
	vec3 heart = mix(burgundy,russet,quiet*.83);
	heart = mix(heart,plum,vein*.72);
	float detail = 1.0-smoothstep(.18,.80,length(fwidth(uv*vec2(54.0,650.0))));
	float pore = detail>.001 ? grain_cloud(uv*vec2(54.0,650.0)) : .5;
	float sheen = pow(1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0),2.6);
	ALBEDO=heart*finish_value*(1.005+.13*(pore-.5)*detail)+vec3(.021,.006,.008)*sheen;
	ROUGHNESS=.48+.09*vein+.035*(pore-.5)*detail-.039*sheen;
	METALLIC=0.0;
	SPECULAR=.36;
}
