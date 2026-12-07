shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

uniform sampler2D scene_opaque : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D fractures : filter_linear_mipmap, repeat_enable;
varying float crown;
varying float seam;
varying vec3 local_way;

void vertex() {
	crown = COLOR.r;
	seam = COLOR.g;
	local_way = VERTEX;
}

void fragment() {
	// Fade refraction and tint together as the ice feathers into the ground.
	float skin = smoothstep(0.0, 0.27, crown) * seam;
	float angle = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(1.0 - angle, 2.35);
	// Filter the two signed wave phases before sampling the screen.
	// Unresolved waves average to zero displacement, not a random tint.
	float phase_a = local_way.x*31.0 + local_way.z*20.0;
	float phase_b = local_way.y*34.0;
	float wave_a = 1.0-smoothstep(.55,3.0,fwidth(phase_a));
	float wave_b = 1.0-smoothstep(.55,3.0,fwidth(phase_b));
	float detail = sin(phase_a)*sin(phase_b)*wave_a*wave_b;
	vec2 offset = NORMAL.xy * (0.014 + 0.003 * detail) * skin * (0.55 + 0.45*rim);
	vec3 under = textureLod(scene_opaque, clamp(SCREEN_UV + offset, vec2(0.002), vec2(0.998)), 0.0).rgb;
	float illumination = smoothstep(0.008, 0.30, dot(under, vec3(0.25, 0.60, 0.15)));
	float crack = texture(fractures, UV).r * skin;
	vec3 brine = under * vec3(0.74, 0.96, 1.03);
	brine = mix(brine, vec3(0.45, 0.76, 0.89) * (0.24 + 0.76*illumination), rim * 0.36);
	ALBEDO = brine + vec3(0.34, 0.48, 0.51) * crack * (0.24 + 0.42*illumination);
	ALPHA = skin * mix(0.74, 0.95, rim);
}
