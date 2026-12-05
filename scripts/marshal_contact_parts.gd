extends RefCounted
## Rigid armor segments extracted from the approved Marshal GLB, not a new
## design. Y=0 and Y=1 are the proximal and distal joint contacts. X/Z
## retain the original game-scaled dimensions. Hands retain live grip poses.
const PATH := "res://art/player/bronze_marshal_contacts.glb"
const GRAPHITE := Color("#42483e")
const ALLOY := Color("#818f94")
const BRONZE := Color("#b78550")
const JOINT := Color("#25292c")
static var _parts: Dictionary = {}

static func vertex_paint(mesh: Mesh, surface: int) -> StandardMaterial3D:
	var source := mesh.surface_get_material(surface) as StandardMaterial3D
	var paint := source.duplicate() as StandardMaterial3D if source != null else StandardMaterial3D.new()
	if source != null:
		paint.resource_name = source.resource_name
	var arrays := mesh.surface_get_arrays(surface)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	paint.vertex_color_use_as_albedo = not colors.is_empty()
	# glTF COLOR_0 is linear, including the exported felt/bronze palette.
	paint.vertex_color_is_srgb = false
	paint.albedo_color = Color.WHITE if not colors.is_empty() else GRAPHITE
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	if paint.resource_name.to_lower().contains("status lamps"):
		paint.emission_enabled = true
		paint.emission = Color("#79f396")
		paint.emission_energy_multiplier = .65
	return paint

static func _load_parts() -> void:
	if not _parts.is_empty() or not ResourceLoader.exists(PATH, "PackedScene"):
		return
	var packed := load(PATH) as PackedScene
	if packed == null:
		return
	var model := packed.instantiate()
	for child in model.find_children("*", "MeshInstance3D", true, false):
		var instance := child as MeshInstance3D
		var mesh := instance.mesh as ArrayMesh
		if mesh == null:
			continue
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, vertex_paint(mesh, i))
		_parts[String(instance.name)] = mesh
	model.free()

static func create_part(tag: String, parent: Node3D) -> MeshInstance3D:
	_load_parts()
	if not _parts.has(tag):
		return null
	var part := MeshInstance3D.new()
	part.name = "Marshal" + tag
	part.mesh = _parts[tag]
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	part.hide()
	return part

static func fit_part(part: MeshInstance3D, start: Vector3, end: Vector3, facing: Vector3 = Vector3.FORWARD) -> void:
	if not is_instance_valid(part):
		return
	var span := end-start
	if span.length_squared() < .00001:
		part.hide()
		return
	var y := span.normalized()
	var x := y.cross(facing)
	if x.length_squared() < .0001:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	part.transform = Transform3D(Basis(x, span, z), start)
	part.show()
