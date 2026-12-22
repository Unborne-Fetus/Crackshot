// Cotangent frame for projected maps on meshes without a UV tangent basis.
// Pass view-space fragment positions and the projected, tiled coordinates.
vec3 surface_normal(vec3 n, vec3 point, vec2 uv, vec2 slopes, float strength) {
	vec3 a = cross(dFdy(point), n);
	vec3 b = cross(n, dFdx(point));
	vec2 s = dFdx(uv), t = dFdy(uv);
	vec3 tangent = a*s.x+b*t.x;
	vec3 bitangent = a*s.y+b*t.y;
	float scale = inversesqrt(max(1e-14,max(dot(tangent,tangent),dot(bitangent,bitangent))));
	return normalize(n+(tangent*slopes.x-bitangent*slopes.y)*scale*strength);
}
