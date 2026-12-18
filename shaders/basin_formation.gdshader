shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/world_material_cohesion.gdshaderinc"

// Real field specimens share one finish. The authored mesh pigment is
// the base on every rock family; no new material drops or plant textures.
uniform sampler2D fractured_scan : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float surface_relief : hint_range(0.0,1.0) = 1.0;
varying vec3 rock_at;
varying vec3 rock_normal;
varying vec3 weather_world;

void vertex() {
	rock_at = VERTEX;
	rock_normal = NORMAL;
	weather_world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = .87;
	// Fade the finish by world-pixel footprint as well as distance. A
	// resolved grain survives a scope, but the ordinary far view pays
	// for neither a texture fetch nor a tangent frame on a tiny rock.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	float footprint_sq = max(dot(dx,dx),dot(dy,dy));
	float detail = (1.0-smoothstep(.014,.086,footprint_sq))
		* (1.0-smoothstep(27.0,74.0,length(VERTEX))) * surface_relief;
	vec3 p = rock_at*.86;
	vec3 px = dFdx(p);
	vec3 py = dFdy(p);
	float grain = .50;
	if (detail > .001) {
		vec3 axis = abs(normalize(rock_normal));
		vec3 weights = max(axis*axis-vec3(.065),vec3(0.0));
		weights /= max(dot(weights,vec3(1.0)),.001);
		// The existing basalt scan stores gray value and height. Triplanar
		// blending carries it across the same faceted authored normals.
		grain = .0;
		if (weights.x>0.0) {
			grain += textureGrad(fractured_scan,p.zy+vec2(.64,.32),px.zy,py.zy).g*weights.x;
		}
		if (weights.y>0.0) {
			grain += textureGrad(fractured_scan,p.xz+vec2(.04,.39),px.xz,py.xz).g*weights.y;
		}
		if (weights.z>0.0) {
			grain += textureGrad(fractured_scan,p.xy+vec2(.12,.76),px.xy,py.xy).g*weights.z;
		}
	}
	vec2 grain_gradient = vec2(dFdx(grain),dFdy(grain));
	if (detail > .001) {
		// Short weathered flecks break up otherwise broad flat facets.
		// Their tint follows the existing rock pigment, not one universal
		// mineral color. Don't change the vertex color or geometric outline.
		float pores = grain-.50;
		ALBEDO *= 1.0+pores*detail*.43;
		ROUGHNESS = clamp(.87+pores*detail*.16,.76,.96);
		vec3 n = normalize(NORMAL);
		vec3 r1 = cross(dy,n);
		vec3 r2 = cross(n,dx);
		float det = dot(dx,r1);
		vec3 relief = sign(det)*(grain_gradient.x*r1+grain_gradient.y*r2)/max(abs(det),.00002);
		NORMAL = normalize(n-relief*min(.033*detail,.16/max(length(relief),.001)));
	}
	vec2 dust = field_sediment(weather_world.xz);
	float base_contact = 1.0-smoothstep(.32,2.4,abs(rock_at.y));
	float shelf = clamp(.64*base_contact+.36*max(0.,normalize(rock_normal).y),0.,1.);
	float collect = shelf*(.36+.64*smoothstep(.24,.78,dust.y));
	ALBEDO = field_mineral_coat(ALBEDO,dust,collect,.87);
	ROUGHNESS = mix(ROUGHNESS,.968,collect*.54*crackshot_field_cohesion);
	// Mineral bands meet the dusty ground across larger specimens. On a
	// pillar, a diagonal fold flows around the real mesh rather than
	// repeating a brick-like strip on each triangle.
	float folded = rock_at.y*1.26 + rock_at.x*.28 - rock_at.z*.21 + dust.y*.37;
	float band_visibility = (1.0-smoothstep(.13,.45,fwidth(folded))) *
		(1.0-smoothstep(32.,114.,length(VERTEX)));
	float furrow = 1.0-smoothstep(.036,.114,abs(fract(folded)-.52));
	float crown = smoothstep(.47,.73,fract(folded))*band_visibility;
	float crust = smoothstep(.37,.79,dust.x*.46+grain*.54)*collect;
	float tilt = max(0.0,normalize(rock_normal).y);
	vec3 oxide = mix(vec3(.80,.96,1.13),vec3(1.24,.94,.71),dust.x);
	ALBEDO *= mix(vec3(1.0),oxide,(.55*crown+.28*crust)*crackshot_field_cohesion);
	ALBEDO *= 1.0-furrow*band_visibility*(1.0-tilt*.52)*.21*crackshot_field_cohesion;
	AO = 1.0-crust*.23*crackshot_field_cohesion;
}
