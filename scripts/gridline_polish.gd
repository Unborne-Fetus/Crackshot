extends RefCounted
## Only existing readably exposed hardware. No paints, wood, liquid, hands
## or points on the emitter routes are in the candidate set.
const Finish := preload("res://shaders/gridline_finish.gdshader")

static func apply(rig: Dictionary, original: Dictionary) -> Dictionary:
	var updated:Dictionary={}
	for piece: MeshInstance3D in original:
		var stock: StandardMaterial3D=original[piece]
		var key:=stock.albedo_color.to_html(false)
		var dims:=piece.mesh.get_aabb().size
		var is_rail: bool = (key=="252a2c" and piece.get_parent()==rig.chassis and
			dims.z>.45 and dims.y<.043 and piece.position.y>.077)
		if is_rail:
			# Actual exposed top rail, not barrel or black magazine.
			_finish(piece,Color("#c2c5c5"),.188,.73)
			updated[piece]=1
		elif key=="b1bab7":
			# Factory nickel bolts and the silver base of the moving latch.
			_finish(piece,Color("#d2ba88"),.214,.61)
			updated[piece]=2
	var bridge:Node=rig.chassis.get_node("RepeaterBridge")
	for child: Node in bridge.get_children():
		var piece:=child as MeshInstance3D
		if piece==null:
			continue
		var prior:=piece.material_override as StandardMaterial3D
		if prior==null or prior.emission_enabled or prior.albedo_color.to_html(false)!="858e8a":
			continue
		# Original sight bridge trims, alternating champagne vs nickel.
		var side:=absf(piece.position.x)>.05
		_finish(piece,Color("#c5ab7b") if side else Color("#9fa8aa"),.216 if side else .238,.64)
		updated[piece]=3
	return updated

static func _finish(piece: MeshInstance3D, tint: Color, rough: float, metal:float) -> void:
	var material:=ShaderMaterial.new()
	material.shader=Finish
	material.set_shader_parameter(&"pigment",tint)
	material.set_shader_parameter(&"roughness",rough)
	material.set_shader_parameter(&"metalness",metal)
	material.set_shader_parameter(&"finish_kind",0)
	material.set_shader_parameter(&"minor_wear",.28)
	var local:=piece.mesh.get_aabb()
	material.set_shader_parameter(&"center",local.get_center())
	material.set_shader_parameter(&"extent",local.size*.5)
	piece.material_override=material
