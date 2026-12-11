shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

uniform sampler2D world_depth : hint_depth_texture, filter_nearest, repeat_disable;
// Match the Basin sky and canopy when gameplay pauses world motion.
global uniform float crackshot_basin_motion_seconds;
uniform float cloud_seed = 0.0;
uniform vec4 sunlit : source_color = vec4(0.93,0.91,0.87,1.0);
uniform vec4 shaded : source_color = vec4(0.54,0.59,0.68,1.0);
varying vec3 local_face;
varying vec3 local_eye;
varying float eye_distance;

void vertex() {
	local_face = VERTEX;
	local_eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX[3]).xyz;
	eye_distance = length(MODEL_MATRIX[3].xyz - INV_VIEW_MATRIX[3].xyz);
}

float hash3(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float clouds(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f*f*(3.0-2.0*f);
	float a = mix(hash3(i),hash3(i+vec3(1,0,0)),f.x);
	float b = mix(hash3(i+vec3(0,1,0)),hash3(i+vec3(1,1,0)),f.x);
	float c = mix(hash3(i+vec3(0,0,1)),hash3(i+vec3(1,0,1)),f.x);
	float d = mix(hash3(i+vec3(0,1,1)),hash3(i+vec3(1,1,1)),f.x);
	return mix(mix(a,b,f.y),mix(c,d,f.y),f.z);
}

void fragment() {
	vec3 direction = normalize(local_face - local_eye);
	float b = dot(local_eye,direction);
	float k = dot(local_eye,local_eye) - 1.0;
	float intersection = b*b-k;
	if (intersection <= 0.0) discard;
	float reach = sqrt(intersection);
	float t0 = max(0.0,-b-reach);
	float t1 = -b+reach;

	// Transparent proxy renders its back faces even from inside. Shorten
	// the volume at opaque geometry so clouds wrap ridges without painting
	// over the foreground or erasing the structures in front of them.
	float depth = texture(world_depth,SCREEN_UV).r;
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 clip = vec3(SCREEN_UV,depth)*2.0-1.0;
	#else
		vec3 clip = vec3(SCREEN_UV*2.0-1.0,depth);
	#endif
	vec4 opaque = INV_PROJECTION_MATRIX*vec4(clip,1.0);
	vec3 view_step = (VIEW_MATRIX*MODEL_MATRIX*vec4(direction,0.0)).xyz;
	float terrain_exit = (opaque.z/opaque.w)/min(view_step.z,-0.00001);
	t1 = min(t1,terrain_exit);
	if (t1<=t0) discard;
	float dt = (t1-t0)/6.0;
	float world_dt = dt*length(view_step);
	float transmission = 1.0;
	vec3 scatter = vec3(0.0);
	vec3 wind = crackshot_basin_motion_seconds * vec3(0.035,0.0,0.019) + vec3(cloud_seed);
	for (int i=0;i<6;i++) {
		vec3 p = local_eye+direction*(t0+(float(i)+0.5)*dt);
		vec3 q = p*vec3(3.25,1.7,3.25)+wind;
		float signal = clouds(q)*0.70+clouds(q*2.0+8.2)*0.30;
		float roll = 1.0-length(p)+(signal-0.59)*0.53;
		float density = smoothstep(0.02,0.66,roll);
		float tint = clamp(0.58+p.y*0.35+(signal-0.5)*0.40,0.05,1.0);
		float a = 1.0-exp(-density*world_dt*0.055);
		scatter += mix(shaded.rgb,sunlit.rgb,tint)*(a*transmission);
		transmission *= 1.0-a;
	}
	float alpha = 1.0-transmission;
	ALBEDO = scatter/max(alpha,0.0001);
	// Hide the proxy coverage gracefully before its distance cull.
	ALPHA = alpha*(1.0-smoothstep(1480.0,1930.0,eye_distance))*0.88;
}
