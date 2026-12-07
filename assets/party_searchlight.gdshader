shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float beam_length = 580.0;
uniform float beam_view_far = 0.0;
uniform float shared_proxy_extent = 0.0;
uniform vec3 shared_proxy_anchor = vec3(0.0);
uniform float party_gain : hint_range(0.0,1.0) = 1.0;
uniform vec4 beam_tint : source_color = vec4(1.0,0.5,0.3,1.0);
varying float beam_height;
void vertex() {
	beam_height=clamp(VERTEX.y/beam_length+0.5,0.0,1.0);
	// Preserve angular location and apparent size for remote decorative
	// beacons without extending the gameplay camera or streamed terrain.
	vec3 world_vertex=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	vec3 world_center=MODEL_MATRIX[3].xyz;
	float farthest_depth;
	float proxy_scale=1.0;
	float margin=0.98;
	if (shared_proxy_extent>0.0) {
		// Use the same depth transform as the opaque show model.
		// A rear light must not move in front of the motorcycle.
		farthest_depth=-(VIEW_MATRIX*vec4(shared_proxy_anchor,1.0)).z+shared_proxy_extent;
		margin=0.96;
	} else {
		float center_depth=-(VIEW_MATRIX*vec4(world_center,1.0)).z;
		float axis_depth=abs((VIEW_MATRIX*vec4(normalize(MODEL_MATRIX[1].xyz),0.0)).z);
		farthest_depth=center_depth+axis_depth*beam_length*.5+80.0;
	}
	if (beam_view_far>0.0 && farthest_depth>beam_view_far*margin) {
		proxy_scale=min(1.0,beam_view_far*margin/farthest_depth);
	}
	vec3 render_vertex=CAMERA_POSITION_WORLD+(world_vertex-CAMERA_POSITION_WORLD)*proxy_scale;
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(render_vertex,1.0);
}
void fragment() {
	float opacity=party_gain*0.26*(1.0-0.40*beam_height)*(1.0-smoothstep(0.35,1.0,beam_height));
	if (opacity<=0.0) { discard; }
	ALBEDO=beam_tint.rgb;
	ALPHA=opacity;
}
