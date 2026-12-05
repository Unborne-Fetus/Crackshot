extends RefCounted
## Approved closed digital prop, grouped into static, articulated and conversion presentation.
const SWATCHES := {
	"Ceramic": preload("res://art/shotgun/Tex_Ceramic.tres"),
	"Copper": preload("res://art/shotgun/Tex_Copper.tres"),
	"Obsidian": preload("res://art/shotgun/Tex_Obsidian.tres"),
	"Weave": preload("res://art/shotgun/Tex_Weave.tres"),
}
const BODY := {
	"Ceramic": preload("res://art/shotgun/Body_Ceramic.tres"),
	"Copper": preload("res://art/shotgun/Body_Copper.tres"),
	"Obsidian": preload("res://art/shotgun/Body_Obsidian.tres"),
	"Weave": preload("res://art/shotgun/Body_Weave.tres"),
}
const FOREPIECE := {
	"Ceramic": preload("res://art/shotgun/Forepiece_Ceramic.tres"),
	"Copper": preload("res://art/shotgun/Forepiece_Copper.tres"),
	"Shadow": preload("res://art/shotgun/Forepiece_Shadow.tres"),
}
const PUMP := {"Weave": preload("res://art/shotgun/Pump_Weave.tres")}

static var _materials: Dictionary = {}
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
	var body := _mount(chassis, &"ApprovedBreakbeamExterior", BODY)
	chassis.move_child(body,0)
	var front := _mount(rig.extension, &"ReplaceableExteriorFront", FOREPIECE)
	rig.short_grip.show()
	for legacy: Node3D in rig.short_grip.get_children():
		legacy.hide()
	var pump := _mount(rig.short_grip, &"CarbonForegrip", PUMP)
	pump.position = -Vector3(rig.action_home)+Vector3(0,0,.125)
	var trim: Node3D = rig.inspect_cover
	if trim.get_child_count() > 0:
		var cover := trim.get_child(0) as MeshInstance3D
		if cover != null:
			cover.material_override = _finish("Obsidian")
			cover.show()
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
	cap.material_override = _finish("Weave")
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cuff.add_child(cap)
	var bounds:=front.mesh.get_aabb()
	var tip:=Vector3(rig.muzzle)
	tip.z = bounds.position.z+.010
	cuff.position=tip
	cuff.hide()
	rig["carbon_collar"]=cuff
	rig["carbon_collar_seat"]=tip

static func _mount(parent: Node3D, label: StringName, sources: Dictionary) -> MeshInstance3D:
	if not _meshes.has(label):
		var mesh := ArrayMesh.new()
		for role: String in sources:
			var surface := mesh.get_surface_count()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_unpack(sources[role]))
			mesh.surface_set_material(surface,_finish(role))
			mesh.surface_set_name(surface,role)
		_meshes[label] = mesh
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = _meshes[label]
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

static func _finish(role: String) -> StandardMaterial3D:
	if _materials.has(role):
		return _materials[role]
	var mat := StandardMaterial3D.new()
	mat.resource_name = role
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if SWATCHES.has(role):
		var image := Image.new()
		if image.load_webp_from_buffer(SWATCHES[role].bytes()) == OK:
			if role=="Obsidian":
				# Keep stone banding, but lift the almost-black base under world lighting.
				image.convert(Image.FORMAT_RGBA8)
				var lift := Image.create_empty(image.get_width(),image.get_height(),false,Image.FORMAT_RGBA8)
				lift.fill(Color(.325,.376,.455,.27))
				image.blend_rect(lift,Rect2i(Vector2i.ZERO,lift.get_size()),Vector2i.ZERO)
			image.generate_mipmaps()
			mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.set_meta(&"workshop_bake_tint",Color({"Ceramic":"#dddbd0","Obsidian":"#3b424d","Copper":"#b77550","Weave":"#34393f"}.get(role,"#25292e")))
	match role:
		"Ceramic", "Obsidian":
			mat.metallic = .02
			mat.roughness = .42 if role=="Ceramic" else .22
			mat.clearcoat_enabled = true
			mat.clearcoat = .33 if role=="Ceramic" else .70
			mat.clearcoat_roughness = .19
			mat.uv1_scale = Vector3(.188,.39,1)
			mat.uv1_offset = Vector3(.50,.22,0)
		"Copper":
			mat.albedo_color = Color("#e6a06f")
			mat.metallic = .80
			mat.roughness = .193
			mat.clearcoat_enabled = true
			mat.clearcoat = .44
			mat.clearcoat_roughness = .19
		"Weave":
			mat.metallic = .19
			mat.roughness = .37
			mat.clearcoat_enabled = true
			mat.clearcoat = .34
			mat.clearcoat_roughness = .32
			mat.uv1_scale = Vector3(2.1,2.1,1)
		_:
			mat.albedo_color = Color("#080a0b")
			mat.roughness = .64
	_materials[role] = mat
	return mat

static func _unpack(asset: Resource) -> Array:
	var n: int = asset.vertex_count
	var count: int = asset.index_count
	var raw: PackedByteArray = asset.bytes().decompress(n*13+count*2,FileAccess.COMPRESSION_GZIP)
	assert(raw.size()==n*13+count*2)
	var pos := PackedVector3Array()
	var norm := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	pos.resize(n)
	norm.resize(n)
	uv.resize(n)
	indices.resize(count)
	for i in n:
		pos[i] = Vector3(raw.decode_s16(i*2),raw.decode_s16(n*2+i*2),raw.decode_s16(n*4+i*2))/16384.0
		norm[i] = Vector3(raw.decode_s8(n*6+i),raw.decode_s8(n*7+i),raw.decode_s8(n*8+i)).normalized()
		uv[i] = Vector2(raw.decode_s16(n*9+i*2),raw.decode_s16(n*11+i*2))/8192.0
	var index := 0
	for i in range(0,count,3):
		# The source's winding convention is opposite to the game mesh convention.
		index = (index+raw.decode_u16(n*13+i*2))&65535
		indices[i] = index
		index = (index+raw.decode_u16(n*13+(i+1)*2))&65535
		indices[i+2] = index
		index = (index+raw.decode_u16(n*13+(i+2)*2))&65535
		indices[i+1] = index
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = norm
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays
