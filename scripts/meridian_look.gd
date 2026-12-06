extends RefCounted
## One material kit across all connected Meridian rooms. Safety accents are
## paint/emitter trims, not a different ambient or direct-lighting preset.
const FINISH = preload("res://assets/meridian_finish.gdshader")
const SURFACES := preload("res://scripts/surface_catalog.gd")
const FIXTURE_WHITE := Color("#e2eaeb")
const PALETTE := {
	"deck": ["#59666c","slab",.37,.73,.12,.37],
	"tread": ["#454f54","slab",.37,.82,.08,.31],
	"ramp": ["#1c1e20","slab",.29,.84,.07,.31],
	"cladding": ["#68747a","ceramic",.36,.73,.15,.38],
	"chassis": ["#48545d","brushed",.54,.66,.25,.29],
	"rail": ["#879499","brushed",.68,.52,.35,.28],
	"trim": ["#717876","brushed",.58,.61,.29,.25],
	"ceramic": ["#a2adad","ceramic",.53,.68,.10,.32],
	"recess": ["#343d45","brushed",.61,.77,.17,.23],
}
const KIT_SURFACES := {
	"deck": &"terrazzo", "tread": &"ribbed_rubber", "ramp": &"ribbed_rubber", "cladding": &"ceramic_tile",
	"chassis": &"meridian_enamel", "rail": &"milled_steel", "trim": &"aluminum",
	"ceramic": &"porcelain_tile", "recess": &"carbon_laminate"
}
static var _kit: Dictionary = {}
static var _atlas: Dictionary = {}
static var _normal: Dictionary = {}

static func kit(slot:String) -> ShaderMaterial:
	if not _kit.has(slot):
		var key: Array = PALETTE[slot]
		var mat := finish(Color(key[0]),key[1],key[2],key[3],key[4],key[5])
		if slot=="ramp":
			mat.set_shader_parameter(&"ramp_plating",true)
			SURFACES.finish(mat,KIT_SURFACES[slot],.26,.37)
		else:
			SURFACES.finish(mat,KIT_SURFACES[slot],.55,.50)
		_kit[slot] = mat
	return _kit[slot]

static func fixture(requested:Color) -> Color:
	return FIXTURE_WHITE.lerp(requested,.16)

static func finish(tint:Color,surface:String,scale:float,rough:float,metal:float,weight:float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FINISH
	var key: StringName = &"meridian_steel" if surface=="brushed" else (&"porcelain_tile" if surface=="ceramic" else &"rubber")
	SURFACES.finish(mat,key,.39, .30 if surface=="ceramic" else .49)
	mat.set_shader_parameter(&"finish_color",tint)
	mat.set_shader_parameter(&"finish_roughness",rough)
	mat.set_shader_parameter(&"finish_metallic",metal)
	mat.set_shader_parameter(&"deck_tile",surface=="slab")
	mat.set_shader_parameter(&"surface_family",2 if surface=="slab" else (1 if surface=="ceramic" else 0))
	mat.set_shader_parameter(&"surf_scale",scale)
	mat.set_shader_parameter(&"surf_weight",weight)
	if not _atlas.has(surface):
		_atlas[surface] = load("res://art/arena_%s.png"%surface)
		_normal[surface] = load("res://art/arena_%s_normal.png"%surface)
	mat.set_shader_parameter(&"surface_atlas",_atlas[surface])
	mat.set_shader_parameter(&"detail_normal",_normal[surface])
	return mat
