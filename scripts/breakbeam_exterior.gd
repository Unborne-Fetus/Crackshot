extends RefCounted
## Sealed imported prop. Presentation only: existing pivots, stats and timers stay independent.
# The pistol-only export does not ship this optional model.
static var SOURCE: PackedScene:
	get:
		return load("res://art/shotgun/breakbeam_palette.glb") as PackedScene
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
	# A solid arcade ornament replaces the old finish. The original
	# presentation mount still controls visibility; no gameplay changes.
	var cuff := Node3D.new()
	cuff.name = "BreakbeamCeramicCrown"
	chassis.add_child(cuff)
	_build_ceramic_crown(cuff)
	var bounds:=front.mesh.get_aabb()
	var tip:=Vector3(rig.muzzle)
	tip.z = bounds.position.z+.010
	cuff.position=tip
	cuff.hide()
	rig["carbon_collar"]=cuff
	rig["carbon_collar_seat"]=tip

static func _build_ceramic_crown(parent: Node3D) -> void:
	var porcelain:=StandardMaterial3D.new()
	porcelain.resource_name="BoneCeramic"
	porcelain.albedo_color=Color("#d4c2a1")
	porcelain.roughness=.37
	porcelain.metallic=.04
	porcelain.set_meta(&"workshop_bake_tint",porcelain.albedo_color)
	var ink:=StandardMaterial3D.new()
	ink.resource_name="OxbloodEnamel"
	ink.albedo_color=Color("#2e2022")
	ink.roughness=.46
	ink.set_meta(&"workshop_bake_tint",ink.albedo_color)
	var shell:=CylinderMesh.new()
	shell.top_radius=.047
	shell.bottom_radius=.046
	shell.height=.105
	shell.radial_segments=30
	_crown_part(parent,&"BoneCeramicSolidCore",shell,porcelain,Vector3(0,0,-.028),Vector3(PI*.5,0,0))
	var base:=CylinderMesh.new()
	base.top_radius=.051
	base.bottom_radius=.051
	base.height=.027
	base.radial_segments=36
	_crown_part(parent,&"CarbonBand",base,_carbon_cuff_material(),Vector3(0,0,.021),Vector3(PI*.5,0,0))
	var badge:=CylinderMesh.new()
	badge.top_radius=.032
	badge.bottom_radius=.030
	badge.height=.006
	badge.radial_segments=18
	_crown_part(parent,&"SealedOxbloodBadge",badge,ink,Vector3(0,0,-.083),Vector3(PI*.5,0,0))
	var tooth:=PrismMesh.new()
	tooth.size=Vector3(.020,.019,.012)
	_ring_details(parent,&"GlazedCrest",tooth,porcelain,8,1,.043,-.076,0.,PI*.5)
	var rib:=BoxMesh.new()
	rib.size=Vector3(.004,.005,.024)
	_ring_details(parent,&"GlazedRibs",rib,porcelain,22,1,.051,.021,0.,0.)
	# These round face details are raised pigment only, not openings.
	var dot:=CylinderMesh.new()
	dot.top_radius=.010
	dot.bottom_radius=.010
	dot.height=.002
	dot.radial_segments=16
	_ring_details(parent,&"EnamelRoundels",dot,ink,5,3,.046,-.010,-.025,0.)

static func _ring_details(parent:Node3D,label:StringName,mesh:Mesh,mat:Material,columns:int,rows:int,radius:float,at:float,spacing:float,tilt:float) -> void:
	# Same-material ornaments share one surface each.
	var batch:=SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rows:
		for column in columns:
			var ring:=TAU*(float(column)+.5*float(row%2))/float(columns)
			var pose:=Transform3D(Basis.from_euler(Vector3(tilt,0,-ring)),Vector3(sin(ring)*radius,cos(ring)*radius,at+float(row)*spacing))
			batch.append_from(mesh,0,pose)
	_crown_part(parent,label,batch.commit(),mat,Vector3.ZERO,Vector3.ZERO)

static func _crown_part(parent:Node3D,label:StringName,mesh:Mesh,material:Material,offset:Vector3,angles:Vector3) -> MeshInstance3D:
	var piece:=MeshInstance3D.new()
	piece.name=label
	piece.mesh=mesh
	piece.material_override=material
	piece.position=offset
	piece.rotation=angles
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece,true)
	return piece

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
