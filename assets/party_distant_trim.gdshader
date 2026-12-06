shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_add;
uniform float clip_far = 0.0;
uniform float show_gain = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
varying float distance_gain;
void vertex(){
	vec3 center=(VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz,1.0)).xyz;
	vec4 view=MODELVIEW_MATRIX*vec4(VERTEX,1.0);
	distance_gain=smoothstep(1900.0,3900.0,length(center));
	// Preserve skyline bearing and occlusion without streaming more terrain.
	float farthest=-center.z+120.0;
	if (clip_far>0.0 && farthest>clip_far*.98){
		view.xyz*=clip_far*.98/farthest;
	}
	POSITION=PROJECTION_MATRIX*view;
}
void fragment(){
	ALBEDO=tint.rgb;
	ALPHA=show_gain*distance_gain*.62;
}
