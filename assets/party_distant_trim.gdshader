shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_add;
uniform float clip_far = 0.0;
uniform float show_gain = 0.0;
// Source box length runs along strip_axis; scale only its cross-section.
uniform vec3 strip_axis = vec3(1.0,0.0,0.0);
uniform float proxy_width = 12.0;
uniform float physical_width = 12.0;
uniform float glow_opacity = 0.62;
uniform vec4 tint : source_color = vec4(1.0);
varying float distance_gain;
void vertex(){
	vec3 center=(VIEW_MATRIX*vec4(MODEL_MATRIX[3].xyz,1.0)).xyz;
	float range_m=length(center);
	distance_gain=smoothstep(1900.0,3900.0,range_m);
	// Preserve a minimum screen-space thickness for distant emissive trim.
	// A 12 m cross section otherwise becomes subpixel at long range.
	// This changes only the optical proxy, never the physical hull.
	// The minimum thickness is a screen-space readability aid, not a
	// world-space enlargement. Narrow optics already magnify the strip.
	float optics_scale=min(1.0,1.73205/max(abs(PROJECTION_MATRIX[1][1]),0.001));
	float target_width=max(physical_width,range_m*0.004*optics_scale);
	float thickness_gain=mix(1.0,target_width/max(0.001,proxy_width),distance_gain);
	vec3 axis=normalize(strip_axis);
	vec3 along=axis*dot(VERTEX,axis);
	vec3 local=along+(VERTEX-along)*thickness_gain;
	vec4 view=MODELVIEW_MATRIX*vec4(local,1.0);
	// Preserve skyline bearing and occlusion without streaming more terrain.
	float farthest=-center.z+120.0;
	if (clip_far>0.0 && farthest>clip_far*.98){
		view.xyz*=clip_far*.98/farthest;
	}
	POSITION=PROJECTION_MATRIX*view;
}
void fragment(){
	float opacity=show_gain*distance_gain*glow_opacity;
	if (opacity<=0.0) { discard; }
	ALBEDO=tint.rgb;
	ALPHA=opacity;
}
