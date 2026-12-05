shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float rain_phase = 0.0;
uniform float rain_intensity : hint_range(0.0,1.0) = 0.0;
uniform vec3 rain_origin = vec3(0.0);
varying float streak_fade;
void vertex() {
	// Wrap the streak center, not its individual corners, in world-aligned
	// cells. Recentring the volume moves only the distant wrapped boundary.
	vec2 at = mod(UV-rain_origin.xz+vec2(24.0),48.0)-vec2(24.0);
	VERTEX.xz += at-UV;
	float height = mod(UV2.x-rain_phase*UV2.y-rain_origin.y,18.0);
	VERTEX.y += height;
	streak_fade=(1.0-smoothstep(17.0,23.7,max(abs(at.x),abs(at.y))))*smoothstep(0.0,0.8,height)*(1.0-smoothstep(17.1,18.0,height));
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * rain_intensity * streak_fade;
}
