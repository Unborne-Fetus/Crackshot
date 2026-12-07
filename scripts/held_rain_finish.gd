extends RefCounted
## View-only rain response. Opaque built-in materials are cloned per held rig;
## authored shaders keep their own textures, animation and lighting.
const GRIDLINE := preload("res://shaders/gridline_approved.gdshader")
const COLT := preload("res://shaders/colt_navy_finish.gdshader")

var amount := 0.0
var _standard: Dictionary = {}
var _shader_pieces: Array[MeshInstance3D] = []

func install(view: Node3D) -> void:
	for group_name: String in ["PersistentChassis","RewardVisualMount"]:
		for group: Node in view.find_children(group_name,"Node3D",true,false):
			for piece: MeshInstance3D in group.find_children("*","MeshInstance3D",true,false):
				_install_piece(piece)

func _install_piece(piece: MeshInstance3D) -> void:
	if piece.mesh==null or piece.layers==0:
		return
	if piece.material_override!=null:
		var original: Material = piece.material_override
		var local := _local_material(original,piece)
		if local!=original:
			piece.material_override=local
		return
	for surface in piece.mesh.get_surface_count():
		var original := piece.get_active_material(surface)
		var local := _local_material(original,piece)
		if local!=original:
			piece.set_surface_override_material(surface,local)

func _local_material(source: Material,piece: MeshInstance3D) -> Material:
	if source is ShaderMaterial:
		if source.shader in [GRIDLINE,COLT] and not _shader_pieces.has(piece):
			_shader_pieces.append(piece)
		return source
	if not source is StandardMaterial3D:
		return source
	var dry := source as StandardMaterial3D
	if dry.emission_enabled or dry.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or dry.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED:
		return source
	var id := dry.get_instance_id()
	if not _standard.has(id):
		var local := dry.duplicate() as StandardMaterial3D
		# Keep a source reference so IDs cannot be recycled after overrides.
		_standard[id]={"material":local,"source":dry,"roughness":dry.roughness,"specular":dry.metallic_specular}
	return _standard[id].material

func update(delta: float,exposure: float) -> void:
	if not is_finite(delta) or delta<=0.0 or not is_finite(exposure):
		return
	var target := clampf(exposure,0.0,1.0)
	var next := move_toward(amount,target,minf(delta,.25)*(.5 if target>amount else .11))
	if is_equal_approx(next,amount):
		return
	amount=next
	for record: Dictionary in _standard.values():
		var material: StandardMaterial3D = record.material
		var roughness: float = record.roughness
		var specular: float = record.specular
		material.roughness=lerpf(roughness,minf(roughness,.23),amount*.78)
		material.metallic_specular=lerpf(specular,maxf(specular,.66),amount*.75)
	for piece: MeshInstance3D in _shader_pieces:
		if is_instance_valid(piece):
			piece.set_instance_shader_parameter(&"held_rain_amount",amount)
