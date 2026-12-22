extends RefCounted
## Cosmetic meshes only: the firing, pose, and conversion state remain in the existing rig.
# The pistol-only export does not ship this optional model.
static var ART: PackedScene:
	get:
		return load("res://art/gridline/gridline_approved.glb") as PackedScene
const PAINT := preload("res://shaders/gridline_approved.gdshader")
const COLORS := {
	"Sand": Color("#c7a47b"), "Slate": Color("#32343b"), "Steel": Color("#626b74"),
	"Wood": Color("#493021"), "Weave": Color("#141417"), "Crimson": Color("#691d2e"),
	"OpalBase": Color("#8ca2be"), "OpalSuper": Color("#8ca2be"),
}
const FINISHES := { "Wood": 1, "Weave": 2, "OpalBase": 3, "OpalSuper": 4 }
static var _meshes: Dictionary = {}

static func install(rig: Dictionary) -> void:
	if rig.has("concept_base"):
		return
	_warm()
	var chassis: Node3D = rig.chassis
	for part: Node in chassis.find_children("*","GeometryInstance3D",true,false):
		part.layers=0
	rig["gridline_liquids"]=[]
	for idx in 2:
		var piece:=MeshInstance3D.new()
		piece.name="GridlineConceptSuper" if idx else "GridlineConceptBase"
		piece.mesh=_meshes[&"GridlineSuper" if idx else &"GridlineBase"]
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in piece.mesh.get_surface_count():
			var finish: String = piece.mesh.surface_get_material(surface).resource_name
			var skin:=ShaderMaterial.new()
			var tint: Color=COLORS.get(finish,Color("#605041"))
			skin.resource_name=finish
			skin.shader=PAINT
			skin.set_meta(&"workshop_bake_tint",tint)
			skin.set_shader_parameter(&"finish_color",tint)
			skin.set_shader_parameter(&"finish_kind",FINISHES.get(finish,0))
			skin.set_shader_parameter(&"super_shell",idx==1)
			piece.set_surface_override_material(surface,skin)
			if finish.begins_with("Opal"):
				rig.gridline_liquids.append(skin)
				if finish=="OpalSuper":
					rig["gridline_super_liquid"]=skin
		chassis.add_child(piece)
		rig["concept_super" if idx else "concept_base"]=piece
	show_form(rig,0.0,false)

# Each installed shell has per-instance material overrides, so the player
# and Workshop finishes never inherit the North Ramp colorway.
const SENTRY_PAINT := {
	"Sand": Color("#4a5158"), "Slate": Color("#272e33"), "Steel": Color("#626c75"),
	"Wood": Color("#3a444a"), "Weave": Color("#151b20"), "Crimson": Color("#535b61"),
}

static func apply_sentry_gunmetal(rig: Dictionary) -> void:
	for shell: MeshInstance3D in [rig.concept_base,rig.concept_super]:
		for index in shell.mesh.get_surface_count():
			var skin := shell.get_surface_override_material(index) as ShaderMaterial
			if skin==null or not SENTRY_PAINT.has(skin.resource_name):
				continue
			var tint: Color = SENTRY_PAINT[skin.resource_name]
			skin.set_shader_parameter(&"finish_color",tint)
			skin.set_meta(&"workshop_bake_tint",tint)
			if skin.resource_name=="Wood":
				skin.set_shader_parameter(&"finish_kind",0)

static func show_form(rig: Dictionary,form: float,rewarded: bool) -> void:
	if not rig.has("concept_base"):
		return
	var converted:=form>=.64
	rig.concept_base.visible=not converted and not rewarded
	rig.concept_super.visible=converted and not rewarded

static func update_liquid(rig: Dictionary,fill: float,tilt: Vector2) -> void:
	for mat: ShaderMaterial in rig.get("gridline_liquids",[]):
		mat.set_shader_parameter(&"reservoir",clampf(fill,0.0,1.0))
		mat.set_shader_parameter(&"fluid_tilt",tilt)

static func _warm() -> void:
	if not _meshes.is_empty():
		return
	var imported:=ART.instantiate()
	for child: Node in imported.get_children():
		if child is MeshInstance3D:
			_meshes[child.name]=child.mesh
	imported.free()
