shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Physical UVs: signed metres from the centre and chainage in metres.
// Every open, bore and city road uses this one surface and stripe pattern.
uniform vec4 deck : source_color = vec4(0.205, 0.223, 0.229, 1.0);
uniform vec4 shoulder : source_color = vec4(0.293, 0.279, 0.260, 1.0);
uniform vec4 edge_paint : source_color = vec4(0.76, 0.72, 0.61, 1.0);
uniform vec4 center_paint : source_color = vec4(0.85, 0.65, 0.38, 1.0);
uniform float shoulder_start = 4.32;
uniform float road_half_width = 5.15;
uniform float paint_period = 10.0;
uniform float pavement_character : hint_range(0.0,1.0) = 1.0;
uniform float paint_strength : hint_range(0.0,1.0) = 1.0;
uniform float shoulder_detail : hint_range(0.0,1.0) = .65;
varying vec2 world_xz;

uniform int surface_material_id = -1;
uniform float surface_material_mix : hint_range(0.0, 1.0) = .84;
uniform float surface_material_scale : hint_range(.015, 16.0) = .80;
uniform int surface_shoulder_material_id = -1;

#include "res://shaders/world_surface_wear.gdshaderinc"
#include "res://shaders/surface_library.gdshaderinc"

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float fleck(vec2 p) {
	p = fract(p * vec2(0.1031, 0.11369));
	p += dot(p, p.yx + 19.19);
	return fract(p.x * p.y);
}

float wear(vec2 p) {
	vec2 i = floor(p);
	vec2 u = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(fleck(i),fleck(i+vec2(1.0,0.0)),u.x),
		mix(fleck(i+vec2(0.0,1.0)),fleck(i+vec2(1.0,1.0)),u.x),u.y);
}

// Integrate stripe coverage over the pixel footprint, rather than widening
// the physical stripe as camera distance increases.
float stripe_coverage(float x, float center, float half_width, float pixel) {
	float left = x-pixel*.5;
	float right = x+pixel*.5;
	return clamp((min(right,center+half_width)-max(left,center-half_width))/pixel,0.0,1.0);
}

// Integral of a repeating dash (one interval per period), including negative
// chainage. The difference over a pixel converges to its true duty cycle.
float dash_integral(float station,float period,float dash_length) {
	float x = station+dash_length*.5;
	return floor(x/period)*dash_length+clamp(mod(x,period),0.0,dash_length);
}

void fragment() {
	float section = abs(UV.x);
	float feather = max(fwidth(UV.x), 0.003);
	float downroad = max(fwidth(UV.y), 0.005);
	float divided = 1.0 - clamp(COLOR.g, 0.0, 1.0);
	// Rolled basalt gives way to compressed ash. Keep the tone shift wide
	// enough to read like material, rather than a second painted border.
	// Local aggregate spill makes the shoulder transition less ruler-straight.
	// Keep it within the existing shoulder and preserve junction suppression.
	float shoulder_lod = 1.0-smoothstep(.13,.65,length(fwidth(world_xz*.58)));
	float shoulder_noise = (wear(world_xz*.58+vec2(7.1,19.0))-.5)*.24*shoulder_detail*shoulder_lod;
	float verge = divided * smoothstep(shoulder_start - 0.55 + shoulder_noise, road_half_width - 0.07, section);
	float wash = wear(world_xz * .080 + vec2(18.7,22.1)) - 0.5;
	float bedding = wear(world_xz * .32 + vec2(8.3,-6.7)) - 0.5;
	vec2 pebble_grid = world_xz * 22.0;
	float grain_cover = 1.0 - smoothstep(0.14,0.74,length(fwidth(pebble_grid)));
	float grains = (fleck(floor(pebble_grid)) - 0.5) * grain_cover;
	// A continuous, filtered aggregate bed and irregular patches of
	// weathered binder break up the broad flat color without changing UVs.
	float surface_depth = 1.0-smoothstep(35.0,100.0,length(VERTEX));
	float character = pavement_character * surface_depth;
	float patch = smoothstep(-.12,.20,wash);
	float ravel = smoothstep(.02,.35,bedding);
	float exposed = character * (patch*.12 + ravel*.085);
	float grain_detail = grains * character * .15;
	float track_near = (section - 1.55) * 1.43;
	float track_far = (section - 3.03) * 1.43;
	float track = divided * (exp(-track_near * track_near) + exp(-track_far * track_far));
	float tone = 0.997 + wash * .057 + bedding * .021 + grains * .060 - track * .022;
	tone += character*(wash*.10+bedding*.07-track*.023)+grain_detail;
	float age = surface_wear(clamp(.5 + wash*.50 + bedding*.50,0.0,1.0), .91);
	vec3 base = mix(deck.rgb, shoulder.rgb, verge) * tone;
	base = mix(base, base * vec3(1.24,1.20,1.12), age * (.64 + verge*.24));

	vec2 asphalt_uv = world_xz * surface_material_scale;
	vec2 asphalt_dx = dFdx(asphalt_uv);
	vec2 asphalt_dy = dFdy(asphalt_uv);
	float asphalt_visibility = ((1.0-smoothstep(52.0,140.0,length(VERTEX)))) * surface_material_mix;
	int road_id = (surface_shoulder_material_id >= 0 && verge >= .92) ? surface_shoulder_material_id : surface_material_id;
	SurfaceFinish asphalt = surface_book_sample(asphalt_visibility > .001 ? road_id : -1,
		asphalt_uv,asphalt_dx,asphalt_dy);
	float cover = asphalt.coverage*asphalt_visibility;
	if (surface_shoulder_material_id >= 0 && asphalt_visibility > .001 && verge > .30 && verge < .92) {
		SurfaceFinish grit = surface_book_sample(surface_shoulder_material_id,asphalt_uv,asphalt_dx,asphalt_dy);
		float shoulder_weight = smoothstep(.30,.92,verge);
		asphalt.tint = mix(asphalt.tint,grit.tint,shoulder_weight);
		asphalt.orm = mix(asphalt.orm,grit.orm,shoulder_weight);
		asphalt.normal_xy = mix(asphalt.normal_xy,grit.normal_xy,shoulder_weight);
		cover = mix(cover,grit.coverage*asphalt_visibility,shoulder_weight);
	}
	base = surface_book_tint(base,asphalt.tint,cover);
	base = mix(base,base*vec3(1.17,1.13,1.08),exposed*(.65+verge*.35));

	// Shared pavement may retain the owning lane's center dashes, but no
	// shoulder stripe can cross another branch of the intersection.
	float edge = divided * clamp(stripe_coverage(UV.x,4.21,.055,feather)
		+stripe_coverage(UV.x,-4.21,.055,feather),0.0,1.0);
	float axispaint = stripe_coverage(UV.x,0.0,.082,feather);
	float period = max(paint_period,3.32);
	float dash = clamp((dash_integral(UV.y+downroad*.5,period,3.32)
		-dash_integral(UV.y-downroad*.5,period,3.32))/downroad,0.0,1.0);
	float street = clamp(COLOR.r, 0.0, 1.0);
	float paint_wear = (0.86+wash*.038)*(1.0-age*.25);
	float paint_coverage = paint_wear*street*paint_strength;
	float center = axispaint*dash;
	float marking = clamp(edge+center,0.0,1.0)*paint_wear*paint_strength;
	// Preserve each ink's own color even when both are subpixel.
	ALBEDO = mix(base,center_paint.rgb,center*paint_coverage);
	ALBEDO = mix(ALBEDO,edge_paint.rgb,edge*paint_coverage);
	// Blue vertex channel is used only by compact city crossing decals;
	// the usual road surface and shoulders remain identical.
	ALBEDO = mix(ALBEDO, edge_paint.rgb, clamp(COLOR.b, 0.0, 1.0) * 0.73);
	float underpaint = clamp(1.0-max(marking*street,clamp(COLOR.b,0.0,1.0)),0.0,1.0);
	ROUGHNESS = clamp(mix(mix(.92,.97,verge),min(1.0,asphalt.orm.g + age*.06),cover*underpaint*.67)
		+ (exposed*.10-character*track*.025)*underpaint,.55,1.0);
	if (cover > .001) {
		AO = mix(1.0,asphalt.orm.r,cover*.35);
		NORMAL = surface_book_projected_normal(NORMAL,VIEW_MATRIX,true,false,asphalt.normal_xy,cover*underpaint*.22);
	}
	METALLIC = 0.015;
	SPECULAR = 0.17;
	EMISSION = ALBEDO * (0.024 + 0.033 * marking * street);
}
