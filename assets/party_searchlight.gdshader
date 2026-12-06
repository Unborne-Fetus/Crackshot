shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float beam_length = 580.0;
uniform float beam_view_far = 0.0;
uniform float party_gain : hint_range(0.0,1.0) = 1.0;
uniform vec4 beam_tint : source_color = vec4(1.0,0.5,0.3,1.0);
varying float beam_height;
void vertex() {
	beam_height=clamp(VERTEX.y/beam_length+0.5,0.0,1.0);
	// Preserve angular location and apparent size for remote decorative
	// beacons without extending the gameplay camera or streamed terrain.
	vec3 world_vertex=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	vec3 world_center=MODEL_MATRIX[3].xyz;
	float distance_to_center=length(world_center-CAMERA_POSITION_WORLD);
	float proxy_scale=1.0;
	if (beam_view_far>0.0 && distance_to_center+beam_length*0.6>beam_view_far*0.88) {
		proxy_scale=min(1.0,beam_view_far*0.88/(distance_to_center+beam_length*0.6));
	}
	vec3 render_vertex=CAMERA_POSITION_WORLD+(world_vertex-CAMERA_POSITION_WORLD)*proxy_scale;
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(render_vertex,1.0);
}
void fragment() {
	ALBEDO=beam_tint.rgb;
	ALPHA=party_gain*0.26*(1.0-0.40*beam_height)*(1.0-smoothstep(0.35,1.0,beam_height));
}
