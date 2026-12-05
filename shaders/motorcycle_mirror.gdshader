shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D rear_view : filter_linear, repeat_disable;
uniform bool feed_enabled = false;
uniform float side_offset = 0.0;
uniform mat3 ray_to_capture = mat3(1.0);
uniform vec3 origin_to_capture = vec3(0.0);
uniform vec3 world_up_ray = vec3(0.0,1.0,0.0);

// Width-oriented pinholes: preserve the previous 106° composition inside
// a hidden 116° overscan border, and still sample only once per pixel.
const vec2 VIEW_TAN = vec2(1.327045,0.449483);
const vec2 CAPTURE_TAN = vec2(1.600335,0.542049);

vec2 project_ray(vec3 ray) {
	return vec2(.5)+ray.xy*vec2(.5,-.5)/(CAPTURE_TAN*max(.25,-ray.z));
}

void fragment() {
	vec2 from_center = UV - 0.5;
	vec3 view = mix(vec3(.095,.14,.165),vec3(.24,.30,.33),UV.y);
	if (feed_enabled) {
		// Flip inside each physical-side crop, not between the two sides.
		vec2 lens = vec2(side_offset-from_center.x*.47,-from_center.y*.92);
		vec3 aim = vec3(lens*vec2(2.0,-2.0)*VIEW_TAN,-1.0);
		vec3 rotated = ray_to_capture*aim;
		vec2 baseline = project_ray(aim);
		vec2 rotated_uv = project_ray(rotated);
		// Approximate the road plane only below the horizon. Limit the
		// uncertainty where passing props or uneven terrain appear in glass.
		float depression = -dot(world_up_ray,aim);
		float road = smoothstep(.08,.35,depression);
		vec2 ground_uv = project_ray(rotated+origin_to_capture*max(0.0,depression)/1.52);
		vec2 parallax = clamp(ground_uv-rotated_uv,vec2(-.078),vec2(.078))*road;
		// Keep extreme turns inside captured texels. Progress is continuous
		// even near the boundary and never reads or repeats an exposed edge.
		vec2 total = rotated_uv-baseline+parallax;
		vec2 limit_px = min(baseline-vec2(.014),vec2(.986)-baseline);
		vec2 movement = total/(1.0+abs(total)/max(limit_px,vec2(.014)));
		view = texture(rear_view,baseline+movement).rgb;
	}
	float edge=smoothstep(.74,1.0,length(from_center*vec2(1.83,1.90)));
	ALBEDO=mix(view*vec3(.96,.98,.985),vec3(.065,.08,.085),edge*.22);
}
