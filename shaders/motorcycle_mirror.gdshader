shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D rear_view : filter_linear, repeat_disable;
uniform sampler2D previous_view : filter_linear, repeat_disable;
uniform mat3 previous_basis = mat3(1.0);
uniform vec3 previous_origin = vec3(0.0);
uniform float previous_weight = 0.0;
uniform bool feed_enabled = false;
uniform float exhibit_reflection_mix : hint_range(0.0,1.0) = 1.0;
uniform bool filter_rear_edges = false;
uniform float side_offset = 0.0;
uniform mat3 ray_to_capture = mat3(1.0);
uniform vec3 origin_to_capture = vec3(0.0);
uniform vec3 world_up_ray = vec3(0.0,1.0,0.0);

// Width-oriented pinholes: preserve the previous 106° composition inside
// a hidden 116° overscan border.
const vec2 VIEW_TAN = vec2(1.327045,0.449483);
const vec2 CAPTURE_TAN = vec2(1.600335,0.542049);

vec2 project_ray(vec3 ray) {
	return vec2(.5)+ray.xy*vec2(.5,-.5)/(CAPTURE_TAN*max(.25,-ray.z));
}

vec2 tracked_uv(vec3 aim, vec2 baseline, mat3 pose, vec3 offset, float depression, float road) {
	vec3 rotated = pose*aim;
	vec2 rotated_uv = project_ray(rotated);
	vec2 ground_uv = project_ray(rotated+offset*max(0.0,depression)/1.52);
	vec2 parallax = clamp(ground_uv-rotated_uv,vec2(-.078),vec2(.078))*road;
	// Near an extreme turn, roll into the overscan edge without exposing
	// black/repeated pixels. Preserve true reprojection at small motion.
	vec2 total = rotated_uv-baseline+parallax;
	vec2 lim = max(min(baseline-vec2(.014),vec2(.986)-baseline),vec2(.014));
	vec2 excess = max(abs(total)-lim*.50,vec2(0.0));
	vec2 movement = sign(total)*(min(abs(total),lim*.50)+excess/(1.0+excess/(lim*.50)));
	return baseline+movement;
}

vec3 resolved_view(sampler2D feed, vec2 uv) {
	vec3 center = texture(feed,uv).rgb;
	if (!filter_rear_edges) {
		return center;
	}
	// Integrate the reflected pixel's footprint. The angled, tiny glass
	// can shrink more than one source texel into an individual display
	// pixel. Two symmetric samples soften stair-steps without another
	// scene pass or also blurring the mask/bezel.
	vec2 texel = 1.0/vec2(textureSize(feed,0));
	vec2 footprint = clamp(fwidth(uv),texel,texel*3.0)*.54;
	vec2 dx = vec2(footprint.x,0.0);
	vec2 dy = vec2(0.0,footprint.y);
	return center*.40 + (texture(feed,uv-dx).rgb+texture(feed,uv+dx).rgb+
		texture(feed,uv-dy).rgb+texture(feed,uv+dy).rgb)*.15;
}

void fragment() {
	vec2 from_center = UV - 0.5;
	vec3 view = mix(vec3(.095,.14,.165),vec3(.24,.30,.33),UV.y);
	if (feed_enabled && exhibit_reflection_mix > .001) {
		// Flip inside each physical-side crop, not between the two sides.
		vec2 lens = vec2(side_offset-from_center.x*.47,-from_center.y*.92);
		vec3 aim = vec3(lens*vec2(2.0,-2.0)*VIEW_TAN,-1.0);
		vec2 baseline = project_ray(aim);
		// Approximate the road plane only below the horizon.
		float depression = -dot(world_up_ray,aim);
		float road = smoothstep(.08,.35,depression);
		vec2 uv = tracked_uv(aim,baseline,ray_to_capture,origin_to_capture,depression,road);
		vec3 reflected = resolved_view(rear_view,uv);
		if (previous_weight > 0.0) {
			vec2 previous_uv = tracked_uv(aim,baseline,previous_basis,previous_origin,depression,road);
			reflected = mix(reflected,resolved_view(previous_view,previous_uv),
				smoothstep(0.0,1.0,previous_weight));
		}
		view = mix(view,reflected,exhibit_reflection_mix);
	}
	float edge=smoothstep(.74,1.0,length(from_center*vec2(1.83,1.90)));
	ALBEDO=mix(view*vec3(.96,.98,.985),vec3(.065,.08,.085),edge*.22);
}
