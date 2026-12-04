shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Folded tuff and thin silica veins on the natural window arches.
// Object space is geological (even on rotated rocks), not the camera
// direction. Every layer remains fixed as the player circles the arch.
uniform sampler2D mineral_scan : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 stone;
varying vec3 local_normal;
varying vec3 exposed_normal;

uniform int surface_material_id = -1;
uniform float surface_material_mix : hint_range(0.0, 1.0) = .69;
uniform float surface_material_scale : hint_range(.015, 16.0) = .43;

#include "res://shaders/world_surface_wear.gdshaderinc"
#include "res://shaders/surface_library.gdshaderinc"

float hash_rock(vec2 node) {
	node = fract(node * vec2(0.1033, 0.1137));
	node += dot(node, node.yx + 19.19);
	return fract(node.x * node.y);
}

float feldspar(vec2 at) {
	vec2 node = floor(at);
	vec2 f = fract(at);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_rock(node), hash_rock(node + vec2(1.0, 0.0)), f.x),
		mix(hash_rock(node + vec2(0.0, 1.0)), hash_rock(node + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	stone = VERTEX;
	local_normal = NORMAL;
	exposed_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 facing = normalize(exposed_normal);
	// Bend the sediment lines gently around horizontal faults. Color
	// scales remain irregular so the layers do not look machined.
	vec2 u = vec2(stone.x + stone.z * 0.39, stone.y + stone.z * 0.19);
	float heave = feldspar(u * vec2(0.059, 0.113) + vec2(11.4, 8.5));
	float breccia = feldspar(u * vec2(0.247, 0.181) + vec2(12.5, 36.3));
	float layer = (u.y + u.x * 0.105 + heave * 4.75 + breccia * 1.30) * 0.41;
	float band = fract(layer);
	float pixel = clamp(length(fwidth(layer)) * 0.75, 0.001, 0.18);
	float filter = 1.0 - smoothstep(0.048, 0.16, pixel);
	float floor_grit = smoothstep(0.11, 0.73, breccia * 0.66 + heave * 0.34);
	float rind = (smoothstep(0.13, 0.23 + pixel, band) *
		(1.0 - smoothstep(0.35, 0.46 + pixel, band))) * filter;
	float seam = smoothstep(0.73, 0.805, band) *
		(1.0 - smoothstep(0.82, 0.88 + pixel, band)) * filter;
	float exposed = 0.45 + 0.37 * (1.0 - abs(facing.y));
	float seep = smoothstep(0.54, 0.91, heave * .46 + breccia * .54);
	float ore = feldspar(u * vec2(.153, .39) + vec2(7.2, 81.4));
	float chalk = smoothstep(.26, .88, ore * 0.63 + seep * .37);

	// A little blue-green copper oxidization interrupts the rust and
	// cream. It is sparse, earthy and unlit, not a crystal decal.
	float patina = smoothstep(.58,.88,ore* .68 + (1.0-breccia)* .32)
		* smoothstep(.64,.92,heave) * (0.25 + rind * .37);
	vec3 neutral = vec3(dot(COLOR.rgb,vec3(.262,.621,.117)));
	vec3 base = mix(COLOR.rgb,neutral,.21);
	vec3 ochre = vec3(1.02, 1.01, .94);
	vec3 hematite = vec3(.85, .77, .78);
	vec3 silica = vec3(1.13, 1.11, 1.06);
	float revealed = smoothstep(.31,.68,heave*.55+ore*.45);
	vec3 finish = base * mix(ochre,hematite,rind * exposed * (0.19 + floor_grit*.34) * revealed);
	finish = mix(finish,base * silica,seam * (.27 + chalk*.52) * exposed * revealed);
	vec3 copper = finish * vec3(.64,1.12,1.17);
	finish = mix(finish,copper,patina*.76);

	// Screen-limited micro-pore contrast feeds the same light response.
	// A derivative height perturbation gives rills a slope without moving
	// or tessellating the physical surface beneath the player.
	float close_up = 1.0 - smoothstep(22.0, 126.0, length(VERTEX));
	vec3 local_axis = abs(normalize(local_normal));
	vec3 weights = local_axis * local_axis;
	weights /= max(dot(weights,vec3(1.0)),.001);
	vec3 three = vec3(
		texture(mineral_scan,stone.zy*.119+vec2(.41,.33)).g,
		texture(mineral_scan,stone.xz*.119+vec2(.84,.51)).g,
		texture(mineral_scan,stone.xy*.119+vec2(.26,.81)).g);
	float grains = dot(three,weights);
	float value = .963 + heave*.070 + breccia*.089 + (grains-.5)*close_up*.22;
	float height = .039 * (rind*.37 + seam*.22)*revealed + close_up * grains * .061;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 n = normalize(NORMAL);
	vec3 r1 = cross(dpdy,n);
	vec3 r2 = cross(n,dpdx);
	float det = dot(dpdx,r1);
	float strength = 1.0 - smoothstep(.05,.70,length(dpdx)+length(dpdy));
	vec3 rill = (dFdx(height)*r1 + dFdy(height)*r2) / max(abs(det),.00002);
	NORMAL = normalize(n - rill * strength * .84);
	float settling = surface_wear(clamp(.55*heave+.45*breccia,0.0,1.0), .66);
	ALBEDO = max(finish * value,vec3(0.0)) * mix(vec3(1.0),vec3(1.09,1.04,.93),settling);
	ROUGHNESS = clamp(.89 + (breccia-.5)*.14 - chalk*seam*.16,0.0,1.0);
	SPECULAR = .27 + .10*chalk*seam;
	bool surface_top = local_axis.y > max(local_axis.x,local_axis.z);
	bool surface_side = !surface_top && local_axis.x > local_axis.z;
	vec2 vein_plane = surface_top ? stone.xz : (surface_side ? stone.zy : stone.xy);
	vec2 veins_uv = vein_plane * surface_material_scale;
	vec2 veins_dx = dFdx(veins_uv);
	vec2 veins_dy = dFdy(veins_uv);
	float veins_visibility = (surface_book_planar(local_axis) * close_up) * surface_material_mix;
	SurfaceFinish veins = surface_book_sample(veins_visibility > .001 ? surface_material_id : -1,
		veins_uv,veins_dx,veins_dy);
	float cover = veins.coverage * veins_visibility;
	if (cover > .001) {
		ALBEDO = surface_book_tint(ALBEDO,veins.tint,cover);
		ROUGHNESS = mix(ROUGHNESS,min(1.0,veins.orm.g+settling*.12),cover*.55);
		AO = mix(1.0,veins.orm.r,cover*.55);
		vec3 u_dir = surface_side ? vec3(0.0,0.0,1.0) : vec3(1.0,0.0,0.0);
		vec3 v_dir = surface_top ? vec3(0.0,0.0,1.0) : vec3(0.0,1.0,0.0);
		vec3 tangent = (VIEW_MATRIX*MODEL_MATRIX*vec4(u_dir,0.0)).xyz;
		vec3 bitangent = (VIEW_MATRIX*MODEL_MATRIX*vec4(v_dir,0.0)).xyz;
		NORMAL = surface_book_normal(NORMAL,tangent,bitangent,veins.normal_xy,cover*.33);
	}
}
