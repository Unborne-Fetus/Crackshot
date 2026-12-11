extends Node3D
## Local, collision-free mist at accessible summit altitude, separate from
## the sky. A bounded single-proxy volume per bank, on GL Compatibility too.

const VOLUME := preload("res://shaders/ridge_cloud.gdshader")
const MIN_RIDGE_ELEVATION := 235.0
const MIN_FORT_ELEVATION := 140.0
const BANK_RANGE := 1940.0

var banks: Array[MeshInstance3D] = []
var _box: BoxMesh

func build(world: Node3D, fortress: Node3D) -> void:
	_box = BoxMesh.new()
	_box.size = Vector3.ONE*2.0
	var peaks: Array = world.PEAKS.duplicate()
	if world.windows_expansion_enabled():
		peaks.append_array(world.FRONTIER_PEAKS)
	for i in peaks.size():
		var peak: Vector4 = peaks[i]
		var summit := Vector2(peak.x,peak.y)
		if peak==world.MERIDIAN_SURVEY_PEAK:
			summit = world.MERIDIAN_VISIBLE_PEAK
		if not world.map_bounds().grow(-240.0).has_point(summit):
			continue
		var top: float = world._rendered_height(summit)
		if top<MIN_RIDGE_ELEVATION:
			continue
		var wing := Vector2.RIGHT.rotated(float(i)*2.39996)*minf(68.0,peak.z*.08)
		var center: Vector3 = world._world(summit+wing,top+3.0)
		var radii := Vector3(clampf(peak.z*.29,120.0,260.0),19.0+float(i%4)*3.0,clampf(peak.z*.21,105.0,195.0))
		_emit(center,radii,float(i)+.37,&"mountain",world._world(summit,top))
	if not is_instance_valid(fortress):
		return
	# Vapor clips the exposed outer walks without washing out the whole
	# interior. Their altitude is drawn from the real decks, not a sky layer.
	for i in [4,6]:
		var deck: Vector3 = fortress.rooms[i]
		if deck.y<MIN_FORT_ELEVATION:
			continue
		var center := deck+Vector3(60.0 if i==4 else -68.0,7.0,-38.0)
		_emit(center,Vector3(147.0,20.0,112.0),27.4+float(i),&"fortress",deck)

func _emit(center: Vector3,radii: Vector3,seed: float,kind: StringName,anchor: Vector3) -> void:
	var bank := MeshInstance3D.new()
	bank.name = "CloudBank%d" % (banks.size()+1)
	bank.mesh = _box
	var material := ShaderMaterial.new()
	material.shader = VOLUME
	material.set_shader_parameter(&"cloud_seed",seed)
	bank.material_override = material
	bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bank.visibility_range_end = BANK_RANGE
	bank.set_meta(&"cloud_kind",kind)
	bank.set_meta(&"ridge_anchor",anchor)
	bank.position = to_local(center)
	bank.scale = radii
	add_child(bank)
	banks.append(bank)
