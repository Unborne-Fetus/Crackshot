shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Cards contain projections of the real near trees, not substitute geometry.
// Face the observer in tree-local space, so the baked yaw and width/height
// remain exact when an authored instance is handed to the fine terrain.
uniform sampler2D authored_views : source_color, filter_linear_mipmap, repeat_disable;
uniform float species_row = 0.0;
uniform vec4 view_crop = vec4(0.5,0.5,79.5,79.5);
uniform vec4 alpha_cuts = vec4(0.31,0.38,0.40,0.39);

varying flat vec2 atlas_cell;
varying flat vec4 tree_tint;
varying vec2 view_uv;

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	vec3 axis_x = MODEL_MATRIX[0].xyz;
	vec3 axis_y = MODEL_MATRIX[1].xyz;
	vec3 axis_z = MODEL_MATRIX[2].xyz;
	vec3 direction = normalize(vec3(dot(eye,axis_x)/dot(axis_x,axis_x),
		dot(eye,axis_y)/dot(axis_y,axis_y),dot(eye,axis_z)/dot(axis_z,axis_z)));
	float azimuth = atan(direction.x, direction.z);
	float ring = mod(floor(azimuth * (12.0 / TAU) + 0.5),12.0);
	float pitch = asin(clamp(direction.y,-1.0,1.0));
	float row = clamp(floor(pitch / radians(25.0) + 1.5),0.0,2.0);
	atlas_cell = vec2(ring,species_row+row);
	vec3 right = vec3(cos(azimuth),0.0,-sin(azimuth));
	vec3 up = cross(direction,right);
	view_uv = mix(view_crop.xy,view_crop.zw,UV)/80.0;
	VERTEX = right * mix(-0.86,0.86,view_uv.x) + up * mix(1.35,-0.5,view_uv.y);
	// Stay responsive to the world light and fog instead of glowing at
	// night. Bias the representational normal upwards for canopy lighting.
	NORMAL = normalize(direction * 0.54 + vec3(0.0,0.84,0.0));
	tree_tint = COLOR;
}

void fragment() {
	vec2 uv = (atlas_cell + view_uv)/vec2(12.0,18.0);
	// Cap the coarsest mip so sampling never touches a neighboring view.
	vec2 derivative_x = dFdx(uv) * vec2(960.0,1440.0);
	vec2 derivative_y = dFdy(uv) * vec2(960.0,1440.0);
	float mip = clamp(0.5*log2(max(1.0,max(dot(derivative_x,derivative_x),dot(derivative_y,derivative_y)))),0.0,3.0);
	vec4 sample_color = textureLod(authored_views,uv,mip);
	ALBEDO = sample_color.rgb * tree_tint.rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.12;
	ALPHA = sample_color.a * tree_tint.a;
	// Compensate for alpha averaging as the same authored tree recedes.
	// No extra atlas read, geometry, transparency blend, or view switch.
	ALPHA_SCISSOR_THRESHOLD = alpha_cuts.x
		+ dot(alpha_cuts.yzw - alpha_cuts.xyz, clamp(vec3(mip) - vec3(0.0,1.0,2.0),0.0,1.0));
}
