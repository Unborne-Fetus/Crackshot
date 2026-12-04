extends RefCounted
## One material kit across all connected Meridian rooms. Safety accents are
## paint/emitter trims, not a different ambient or direct-lighting preset.
const FINISH = preload("res://assets/meridian_finish.gdshader")
const FIXTURE_WHITE := Color("#d6ebef")
const PALETTE := {
	"deck": ["#586a72","slab",.38,.66,.18,.44],
	"tread": ["#46555d","slab",.38,.71,.14,.43],
	"cladding": ["#617079","ceramic",.45,.65,.21,.36],
	"chassis": ["#3e505b","brushed",.66,.58,.31,.34],
	"rail": ["#81969f","brushed",.81,.48,.38,.32],
	"trim": ["#616d71","brushed",.75,.53,.38,.24],
	"ceramic": ["#a2aeb2","ceramic",.60,.63,.15,.39],
	"recess": ["#2d3b44","brushed",.72,.70,.20,.22],
}
static var _kit: Dictionary = {}
static var _atlas: Dictionary = {}
static var _normal: Dictionary = {}

static func kit(slot:String) -> ShaderMaterial:
	if not _kit.has(slot):
		var key: Array = PALETTE[slot]
		_kit[slot] = finish(Color(key[0]),key[1],key[2],key[3],key[4],key[5])
	return _kit[slot]

static func fixture(requested:Color) -> Color:
	return FIXTURE_WHITE.lerp(requested,.16)

static func finish(tint:Color,surface:String,scale:float,rough:float,metal:float,weight:float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FINISH
	mat.set_shader_parameter(&"finish_color",tint)
	mat.set_shader_parameter(&"finish_roughness",rough)
	mat.set_shader_parameter(&"finish_metallic",metal)
	mat.set_shader_parameter(&"deck_tile",surface=="slab")
	mat.set_shader_parameter(&"surf_scale",scale)
	mat.set_shader_parameter(&"surf_weight",weight)
	if not _atlas.has(surface):
		_atlas[surface] = load("res://art/arena_%s.png"%surface)
		_normal[surface] = load("res://art/arena_%s_normal.png"%surface)
	mat.set_shader_parameter(&"surface_atlas",_atlas[surface])
	mat.set_shader_parameter(&"detail_normal",_normal[surface])
	return mat
