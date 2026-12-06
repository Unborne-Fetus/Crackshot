shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float party_gain : hint_range(0.0,1.0) = 1.0;
uniform vec4 beam_tint : source_color = vec4(1.0,0.5,0.3,1.0);
varying float beam_height;
void vertex() {
	beam_height=clamp(VERTEX.y/580.0+0.5,0.0,1.0);
}
void fragment() {
	ALBEDO=beam_tint.rgb;
	ALPHA=party_gain*0.13*(1.0-0.40*beam_height)*(1.0-smoothstep(0.35,1.0,beam_height));
}
