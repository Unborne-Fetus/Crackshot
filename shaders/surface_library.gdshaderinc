// World finishes share one bounded asset, not 69 resident texture sets.
// 8 columns × 10 rows; 128 texels per slot, 112 texels of repeated content.
global uniform sampler2D crackshot_surface_albedo : source_color, filter_linear_mipmap, repeat_disable;
global uniform sampler2D crackshot_surface_orm : filter_linear_mipmap, repeat_disable;
global uniform sampler2D crackshot_surface_normal : hint_normal, filter_linear_mipmap, repeat_disable;
global uniform sampler2D crackshot_surface_emission : source_color, filter_linear_mipmap, repeat_disable;

const vec2 SURFACE_BOOK_PIXELS = vec2(1024.0, 1280.0);
const float SURFACE_BOOK_CELL = 128.0;
const float SURFACE_BOOK_INTERIOR = 112.0;
const float SURFACE_BOOK_GUTTER = 8.0;
const int SURFACE_BOOK_COUNT = 69;

struct SurfaceFinish {
	vec3 tint;
	vec3 orm;
	vec2 normal_xy;
	float coverage;
};

vec2 surface_book_address(int id, vec2 uv) {
	vec2 cell = vec2(float(id % 8), floor(float(id) / 8.0));
	return (cell * SURFACE_BOOK_CELL + SURFACE_BOOK_GUTTER + fract(uv) * SURFACE_BOOK_INTERIOR) / SURFACE_BOOK_PIXELS;
}

vec2 surface_book_gradient(vec2 grad) {
	// Limit the largest footprint to one guarded slot. Fade tile detail
	// before this bound so no forced near detail can shimmer at range.
	float cap = min(1.0, 0.058 / max(length(grad), 0.000001));
	return grad * cap * SURFACE_BOOK_INTERIOR / SURFACE_BOOK_PIXELS;
}

float surface_book_visible(vec2 dx, vec2 dy) {
	return 1.0 - smoothstep(0.052, 0.142, max(length(dx), length(dy)));
}

SurfaceFinish surface_book_sample(int id, vec2 uv, vec2 dx, vec2 dy) {
	SurfaceFinish swatch;
	swatch.tint = vec3(0.5);
	swatch.orm = vec3(1.0, 0.65, 0.0);
	swatch.normal_xy = vec2(0.0);
	swatch.coverage = surface_book_visible(dx, dy);
	if (id >= 0 && id < SURFACE_BOOK_COUNT && swatch.coverage > 0.001) {
		vec2 pixel = surface_book_address(id,uv);
		vec2 da = surface_book_gradient(dx);
		vec2 db = surface_book_gradient(dy);
		swatch.tint = textureGrad(crackshot_surface_albedo,pixel,da,db).rgb;
		swatch.orm = textureGrad(crackshot_surface_orm,pixel,da,db).rgb;
		swatch.normal_xy = textureGrad(crackshot_surface_normal,pixel,da,db).xy * 2.0 - 1.0;
	} else {
		swatch.coverage = 0.0;
	}
	return swatch;
}

vec3 surface_book_emission(int id, vec2 uv, vec2 dx, vec2 dy) {
	if (id < 0 || id >= SURFACE_BOOK_COUNT) {
		return vec3(0.0);
	}
	return textureGrad(crackshot_surface_emission, surface_book_address(id, uv),
		surface_book_gradient(dx), surface_book_gradient(dy)).rgb;
}

vec3 surface_book_tint(vec3 base, vec3 grain, float strength) {
	// Preserve authored region and safety-paint hues while allowing
	// the new grain and its broad chromatic variations to read.
	float lum = dot(grain, vec3(.262,.621,.117));
	vec3 grain_color = grain / max(lum,.055);
	vec3 pigment = base * mix(vec3(.68),vec3(1.30),clamp(lum*1.7,0.0,1.0));
	pigment *= clamp(mix(vec3(1.0),grain_color,.45),vec3(.63),vec3(1.38));
	return mix(base,pigment,strength);
}

vec3 surface_book_normal(vec3 normal, vec3 tangent, vec3 bitangent, vec2 perturb, float strength) {
	vec3 nn = normalize(normal);
	vec3 u = tangent - nn * dot(tangent,nn);
	vec3 v = bitangent - nn * dot(bitangent,nn);
	u *= inversesqrt(max(dot(u,u),0.01));
	v *= inversesqrt(max(dot(v,v),0.01));
	return normalize(nn + (u*perturb.x-v*perturb.y)*strength);
}

vec3 surface_book_projected_normal(vec3 normal, mat4 view, bool floor_face, bool side_face, vec2 detail, float strength) {
	vec3 u = side_face ? vec3(0.0,0.0,1.0) : vec3(1.0,0.0,0.0);
	vec3 v = floor_face ? vec3(0.0,0.0,1.0) : vec3(0.0,1.0,0.0);
	return surface_book_normal(normal,(view*vec4(u,0.0)).xyz,(view*vec4(v,0.0)).xyz,detail,strength);
}

float surface_book_planar(vec3 axis) {
	// Cross-axis transitions on round/chamfered faces retain the original
	// finish rather than exposing a hard seam where the projection pivots.
	return smoothstep(.65,.92,max(axis.x,max(axis.y,axis.z)));
}
