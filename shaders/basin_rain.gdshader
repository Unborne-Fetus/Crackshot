shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float rain_phase = 0.0;
uniform float rain_intensity : hint_range(0.0,1.0) = 0.0;
void vertex() {
	VERTEX.y += mod(UV2.x-rain_phase*UV2.y,18.0);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * rain_intensity;
}
