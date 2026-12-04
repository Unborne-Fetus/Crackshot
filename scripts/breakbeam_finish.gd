extends RefCounted
## Scoped cosmetic treatment. Slot zero's wooden stock and exposed alloy are
## originals. The other rigs, offhand gloves, utility/reward props and effects
## keep their original material objects and account for their own animations.
const ShaderSource := preload("res://assets/breakbeam_finish.gdshader")
const RECIPES := {
	"865638":["#a26740",.49,.02,1,.12,false], # tigerwood heartwood
	"a57452":["#b17b52",.54,.02,1,.10,false], # tigerwood edges
	"414e54":["#525966",.34,.57,0,.28,true], # gunmetal satin coating
	"9d794b":["#bb9162",.35,.64,0,.28,false], # small brass fittings
	"252a2c":["#30343c",.36,.61,0,.29,false], # dark alloy
	"858e8a":["#9faca9",.35,.57,0,.24,false], # bright fastener edges
}
# Active conversion or reward hardware still use the original factory art.
const SKIP := [&"ArcCutTool",&"ArcSparks",&"ShortBore",&"SiegeBore",&"VisibleShell"]

static func bind(chassis: Node3D) -> void:
	_finish(chassis)

static func _finish(node: Node) -> void:
	if node.name in SKIP:
		return
	var piece := node as MeshInstance3D
	if piece!=null and piece.mesh!=null:
		var stock := piece.material_override as StandardMaterial3D
		if stock!=null and not stock.emission_enabled:
			var key := stock.albedo_color.to_html(false)
			var recipe: Array = RECIPES.get(key,[])
			if not recipe.is_empty():
				var material := ShaderMaterial.new()
				material.shader=ShaderSource
				material.set_shader_parameter(&"pigment",Color(recipe[0]))
				material.set_shader_parameter(&"roughness",recipe[1])
				material.set_shader_parameter(&"metalness",recipe[2])
				material.set_shader_parameter(&"finish_kind",recipe[3])
				material.set_shader_parameter(&"minor_wear",recipe[4])
				var bounds := piece.mesh.get_aabb()
				material.set_shader_parameter(&"center",bounds.get_center())
				material.set_shader_parameter(&"extent",bounds.size*.5)
				material.set_shader_parameter(&"decorative_mark",recipe[5] and bounds.size.y>=.055 and bounds.size.z>=.104)
				piece.material_override=material
	for child: Node in node.get_children():
		_finish(child)
