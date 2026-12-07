extends SceneTree

const Polisher := preload("res://scripts/hub_polisher.gd")
const Cloth := preload("res://scripts/cleaning_cloth.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var tool := Polisher.new()
	root.add_child(tool)
	var carrier := tool.get_node("RotatingBrush") as Node3D
	var bristles := carrier.get_node("IndividualNylonBristles") as MeshInstance3D
	var material := bristles.mesh.surface_get_material(0) as ShaderMaterial
	var arrays := bristles.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var roots:=0
	var tips:=0
	for entry in uv:
		if is_zero_approx(entry.y):
			roots+=1
		elif is_equal_approx(entry.y,1.0):
			tips+=1
	var expected: int = 0
	for count: int in Polisher.FIBER_RINGS:
		expected += count
	assert(expected>=400 and uv.size()==expected*54 and roots==expected*9 and tips==expected*9)
	assert(bristles.mesh.get_surface_count()==1 and tool.find_children("*","MeshInstance3D",true,false).size()==3)
	assert(material.get_shader_parameter(&"contact")==0.0 and is_zero_approx(carrier.rotation.y))
	tool.animate(.07)
	assert(material.get_shader_parameter(&"contact")==1.0)
	assert(is_equal_approx(float(material.get_shader_parameter(&"polish_seconds")),.07))
	assert(is_equal_approx(carrier.rotation.y,1.12))
	var first:=tool.transform
	tool.animate(.14)
	assert(not first.is_equal_approx(tool.transform))
	assert(is_equal_approx(carrier.rotation.y,2.24))
	assert(is_equal_approx(float(material.get_shader_parameter(&"polish_seconds")),.14))
	var towel := Cloth.new()
	towel.live_contact=true
	root.add_child(towel)
	var paint := towel.material_override as ShaderMaterial
	assert(is_equal_approx(towel.mesh.get_aabb().size.x,Cloth.WIDTH) and is_equal_approx(towel.mesh.get_aabb().size.z,Cloth.DEPTH))
	assert(towel.mesh.surface_get_array_index_len(0)==Cloth.COLS*Cloth.ROWS*6)
	for frame in 20:
		towel.set_contact(float(frame)/60.,1./60.,Vector2(.18,0),1.0)
	var dragged: Vector2 = paint.get_shader_parameter(&"shear")
	assert(dragged.x<-.004 and dragged.length()<=.0151)
	for frame in 50:
		towel.set_contact(float(frame+20)/60.,1./60.,Vector2.ZERO,0.0)
	var relaxed: Vector2 = paint.get_shader_parameter(&"shear")
	assert(relaxed.length()<dragged.length()*.1)
	var sag: Vector3 = paint.get_shader_parameter(&"gravity_sag")
	assert(sag.y<-.14 and absf(sag.x)<.001,"loose edges sag substantially in local gravity")
	assert(paint.get_shader_parameter(&"grip_uv")==Vector2(.5,.55) and is_equal_approx(paint.get_shader_parameter(&"contact_radius"),.15),"loose cloth retains one supported hand footprint")
	for frame in 60:
		towel.set_contact(float(frame+70)/60.,1./60.,Vector2.ZERO,1.0,Vector3.DOWN)
	sag=paint.get_shader_parameter(&"gravity_sag")
	assert(absf(sag.y)<.001 and is_equal_approx(paint.get_shader_parameter(&"contact_radius"),.29),"contact prevents normal sag and broadens the supported footprint")
	for frame in 60:
		towel.set_contact(float(frame+130)/60.,1./60.,Vector2.ZERO,1.0,Vector3.BACK)
	sag=paint.get_shader_parameter(&"gravity_sag")
	assert(sag.z>.14 and absf(sag.y)<.001,"vertical wall permits substantial tangential drape")
	assert((paint.get_shader_parameter(&"gravity_direction") as Vector3).dot(Vector3.BACK)>.99,"gathered hanging axis follows the vertical surface gravity")
	assert(paint.get_shader_parameter(&"cloth_span")==Vector2(Cloth.WIDTH,Cloth.DEPTH))
	assert(Cloth.COLS>=36 and Cloth.ROWS>=28 and towel.custom_aabb.size.z>Cloth.DEPTH,"fold tessellation and expanded culling bounds accommodate the skirt")
	for frame in 60:
		towel.set_contact(float(frame+190)/60.,1./60.,Vector2.ZERO,1.0,Vector3.DOWN)
	assert((paint.get_shader_parameter(&"gravity_direction") as Vector3).dot(Vector3.DOWN)>.99,"horizontal contact returns to flat wiping orientation")
	towel.free()
	assert(paint.shader.code.contains("exp(-cap_axis*cap_axis)") and paint.shader.code.contains("fwidth(weave.x)") and paint.shader.code.contains("waffle = .53565"),"cloth folds use defined signed math and subpixel weave preserves pigment")
	print("CRACKSHOT HUB POLISHER VISUAL PASS: physical tuft roots/tips, single brush batch, active contact shader and rotating head")
	quit()
