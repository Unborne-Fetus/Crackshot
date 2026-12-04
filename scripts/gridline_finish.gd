extends RefCounted
const Polish := preload("res://scripts/gridline_polish.gd")
const Finish := preload("res://shaders/gridline_finish.gdshader")
# Gridline-only desert palette. Original colors identify the existing mesh finishes.
const FRAME := {
	"82776a":["#c2a47d",.35,.26,2,.24,true],
	"526066":["#6c4033",.43,.35,0,.33,false],
	"353d35":["#3f3630",.81,.01,3,.07,false],
	"252a2c":["#544332",.38,.52,0,.25,false],
	"b1bab7":["#d9b17d",.37,.55,0,.24,false],
	"111619":["#2b241e",.68,.03,3,.11,false],
}
const SKIP := [&"WardenRotor",&"CoolantDock",&"CoolantModule"]

static func apply(rig: Dictionary) -> Dictionary:
	var changed: Dictionary = {}
	_pass(rig.chassis,changed)
	enable_wood(rig,changed)
	apply_red_sandalwood(changed)
	Polish.apply(rig,changed)
	apply_mahogany_stock(rig,changed)
	var heat_links: Array[Dictionary] = []
	var stock_heat: Array = rig.get("heat_materials",[])
	for piece: MeshInstance3D in changed:
		var original: Material = changed[piece]
		if stock_heat.has(original):
			heat_links.append({"source":original,"skin":piece.material_override})
	rig["gridline_heat_links"] = heat_links
	return changed

static func enable_wood(_rig: Dictionary,changed: Dictionary) -> int:
	var placements := 0
	for piece: MeshInstance3D in changed:
		var stock: StandardMaterial3D = changed[piece]
		var extent := piece.mesh.get_aabb().size
		# The real lower receiver panel is plainly visible (the tiny inlaid
		# shroud region in the earlier mock was occluded by model trim).
		if stock.albedo_color.to_html(false)!="526066" or extent.z<.310 or extent.y>.074:
			continue
		var mat := piece.material_override as ShaderMaterial
		mat.set_shader_parameter(&"pigment",Color("#ac5e48"))
		mat.set_shader_parameter(&"metalness",.04)
		mat.set_shader_parameter(&"finish_kind",1)
		mat.set_shader_parameter(&"minor_wear",.11)
		placements+=1
	return placements

static func apply_red_sandalwood(changed: Dictionary) -> int:
	var count := 0
	for piece: MeshInstance3D in changed:
		var mat := piece.material_override as ShaderMaterial
		if mat!=null and mat.shader==Finish and mat.get_shader_parameter(&"finish_kind")==1:
			mat.set_shader_parameter(&"pigment",Color("#b2372a"))
			mat.set_shader_parameter(&"red_heartwood",2.0)
			count+=1
	return count

static func apply_mahogany_stock(rig: Dictionary,changed: Dictionary) -> int:
	var count := 0
	for piece: MeshInstance3D in changed:
		var original: StandardMaterial3D = changed[piece]
		if piece.get_parent()!=rig.chassis or original.albedo_color.to_html(false)!="353d35":
			continue
		# Stock shell, raised shoulder cap, and principal grip only.
		var skin := piece.material_override as ShaderMaterial
		if skin==null or skin.shader!=Finish:
			continue
		skin.set_shader_parameter(&"pigment",Color("#87482d"))
		skin.set_shader_parameter(&"finish_kind",5)
		skin.set_shader_parameter(&"metalness",.0)
		skin.set_shader_parameter(&"roughness",.39)
		skin.set_shader_parameter(&"minor_wear",.17)
		count+=1
	return count

static func _pass(node:Node,changed:Dictionary) -> void:
	if node.name in SKIP:
		return
	var piece := node as MeshInstance3D
	if piece!=null and piece.mesh!=null:
		var original := piece.material_override as StandardMaterial3D
		if original!=null and not original.emission_enabled:
			var recipe: Array = FRAME.get(original.albedo_color.to_html(false),[])
			if not recipe.is_empty():
				_bind(piece,original,recipe,changed)
	for child: Node in node.get_children():
		_pass(child,changed)

static func _bind(piece: MeshInstance3D,original: Material,recipe: Array,changed: Dictionary) -> void:
	changed[piece] = original
	var material := ShaderMaterial.new()
	material.shader=Finish
	material.set_shader_parameter(&"pigment",Color(recipe[0]))
	material.set_shader_parameter(&"roughness",recipe[1])
	material.set_shader_parameter(&"metalness",recipe[2])
	material.set_shader_parameter(&"finish_kind",recipe[3])
	material.set_shader_parameter(&"minor_wear",recipe[4])
	var dims := piece.mesh.get_aabb()
	material.set_shader_parameter(&"center",dims.get_center())
	material.set_shader_parameter(&"extent",dims.size*.5)
	material.set_shader_parameter(&"decorative_mark",recipe[5] and dims.size.y>=.055 and dims.size.z>=.104)
	piece.material_override = material


# Preserve the existing hot-guard appearance where the new finish covers a
# stock temperature-driven material. All temperature math stays in ArsenalModels.
static func sync_heat(rig:Dictionary) -> void:
	var drawn_value: float = rig.get("drawn_heat",0.0)
	if is_equal_approx(drawn_value,float(rig.get("gridline_drawn_heat",-1.0))):
		return
	rig["gridline_drawn_heat"]=drawn_value
	for link: Dictionary in rig.get("gridline_heat_links",[]):
		var source: StandardMaterial3D = link.source
		var skin: ShaderMaterial = link.skin
		skin.set_shader_parameter(&"heat_mix",smoothstep(.06,1.0,drawn_value))
		skin.set_shader_parameter(&"heat_tint",source.albedo_color)
		skin.set_shader_parameter(&"heat_emission",source.emission_energy_multiplier if source.emission_enabled else 0.0)
