extends RefCounted
## Sealed imported prop. Presentation only: existing pivots, stats and timers stay independent.
const SOURCE := preload("res://art/shotgun/breakbeam_palette.glb")
const COLLAR_SWATCH := preload("res://art/shotgun/Tex_Weave.tres")
const DISPLAY_TINTS := {
 "Ceramic": Color("#ccc2aa"), "Obsidian": Color("#282d37"),
 "Copper": Color("#bd764d"), "Weave": Color("#363b43"),
}
static var _collar_material: StandardMaterial3D
static var _meshes: Dictionary = {}

static func install(rig: Dictionary) -> void:
	var chassis: Node3D = rig.chassis
	# The original pivots and props still drive handling, inspect and conversion.
	for part: Node3D in chassis.get_children():
		if part == rig.action or part == rig.feed or part == rig.extension or part == rig.inspect_cover:
			for legacy: Node3D in part.get_children():
				legacy.hide()
		else:
			part.hide()
	var body := _mount(chassis, &"ApprovedBreakbeamExterior", &"BreakbeamShell")
	chassis.move_child(body,0)
	var front := _mount(rig.extension, &"ReplaceableExteriorFront", &"BreakbeamForepiece")
	rig.short_grip.show()
	for legacy: Node3D in rig.short_grip.get_children():
		legacy.hide()
	var grip := _mount(rig.short_grip, &"CarbonForegrip", &"BreakbeamGrip")
	# The mesh was authored in chassis space; cancel the inherited rest offset.
	grip.position = -Vector3(rig.action_home)
	rig["approved_front"] = front
	# This is a solid cosmetic cuff, fitted against the existing exterior tip.
	# It has no physical, collision, or mechanical role.
	var cuff := Node3D.new()
	cuff.name = "BreakbeamCarbonCollar"
	chassis.add_child(cuff)
	var cap := MeshInstance3D.new()
	cap.name = &"CarbonFiberEndCap"
	var blank := CylinderMesh.new()
	blank.top_radius = .043
	blank.bottom_radius = .050
	blank.height = .082
	blank.radial_segments = 20
	blank.rings = 1
	cap.mesh = blank
	cap.rotation.x = -PI*.5
	cap.material_override = _carbon_cuff_material()
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cuff.add_child(cap)
	var bounds:=front.mesh.get_aabb()
	var tip:=Vector3(rig.muzzle)
	tip.z = bounds.position.z+.010
	cuff.position=tip
	cuff.hide()
	rig["carbon_collar"]=cuff
	rig["carbon_collar_seat"]=tip

static func _mount(parent: Node3D, label: StringName, source_label: StringName) -> MeshInstance3D:
	if _meshes.is_empty():
		var imported := SOURCE.instantiate()
		for node: Node in imported.get_children():
			if node is not MeshInstance3D:
				continue
			var asset := (node as MeshInstance3D).mesh as ArrayMesh
			for surface in asset.get_surface_count():
				var material := asset.surface_get_material(surface) as StandardMaterial3D
				if material != null and DISPLAY_TINTS.has(material.resource_name):
					asset.surface_set_name(surface, material.resource_name)
					if material.resource_name == "Ceramic":
						material.albedo_color = Color("#d7d0bc")
					material.set_meta(&"workshop_bake_tint", DISPLAY_TINTS[material.resource_name])
			_meshes[StringName(node.name)] = asset
		imported.free()
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = _meshes[source_label]
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

static func _carbon_cuff_material() -> StandardMaterial3D:
	if _collar_material != null:
		return _collar_material
	var mat := StandardMaterial3D.new()
	mat.resource_name = "Weave"
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var image := Image.new()
	if image.load_webp_from_buffer(COLLAR_SWATCH.bytes()) == OK:
		image.generate_mipmaps()
		mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.set_meta(&"workshop_bake_tint", DISPLAY_TINTS.Weave)
	mat.metallic = .19
	mat.roughness = .37
	mat.clearcoat_enabled = true
	mat.clearcoat = .34
	mat.clearcoat_roughness = .32
	mat.uv1_scale = Vector3(2.1, 2.1, 1.0)
	_collar_material = mat
	return _collar_material
