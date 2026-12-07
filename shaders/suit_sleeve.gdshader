shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec3 shoulder = vec3(0.0, -0.68, -0.15);
uniform vec3 upper = vec3(0.0, -0.62, -0.27);
uniform vec3 lower = vec3(0.0, -0.51, -0.56);
uniform vec3 wrist = vec3(0.0, -0.30, -0.65);
uniform vec4 cloth_color : source_color = vec4(0.31, 0.34, 0.35, 1.0);
uniform float body_width = 0.074;
uniform sampler2D fabric_pattern : source_color, filter_linear_mipmap_anisotropic;

void vertex() {
	float t = UV.y;
	float s = 1.0 - t;
	vec3 center = s*s*s*shoulder + 3.0*s*s*t*upper + 3.0*s*t*t*lower + t*t*t*wrist;
	vec3 chord = wrist-shoulder;
	vec3 direction = length(chord)>0.00001 ? normalize(chord) : vec3(0.0,0.0,1.0);
	vec3 derivative = s*s*(upper-shoulder) + 2.0*s*t*(lower-upper) + t*t*(wrist-lower);
	vec3 tangent = length(derivative)>0.00001 ? normalize(derivative) : direction;
	vec3 ref = vec3(1.0, 0.0, 0.0);
	if (abs(dot(direction,ref)) > 0.73) {
		ref = vec3(0.0,1.0,0.0);
	}
	vec3 projected = ref - tangent * dot(ref,tangent);
	if (length(projected)<0.001) {
		ref = abs(tangent.x)<0.73 ? vec3(1.0,0.0,0.0) : vec3(0.0,1.0,0.0);
		projected = ref - tangent * dot(ref,tangent);
	}
	vec3 width_axis = normalize(projected);
	vec3 depth_axis = normalize(cross(tangent,width_axis));
	vec2 circle = vec2(cos(UV.x*TAU),sin(UV.x*TAU));
	float width = mix(body_width,0.027,t*t)
		-0.008*sin(t*TAU)*sin(t*3.14159265)
		+0.009*exp(-45.0*(t-0.61)*(t-0.61));
	float depth = width*mix(0.89,0.76,t);
	float fold = 1.0 + sin(t*28.0+circle.x*1.9)*0.037*(1.0-t)
		+ sin(t*52.0+circle.y*1.8)*0.030*exp(-27.0*(t-0.70)*(t-0.70));
	VERTEX = center + fold*(width_axis*(width*circle.x) + depth_axis*(depth*circle.y));
	NORMAL = normalize(width_axis*(circle.x/width) + depth_axis*(circle.y/depth));
}

void fragment() {
	float textile = texture(fabric_pattern,UV).r;
	ALBEDO = cloth_color.rgb*textile;
	ROUGHNESS = 0.91;
	SPECULAR = 0.23;
}
