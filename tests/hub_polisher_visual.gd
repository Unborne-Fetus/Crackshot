extends SceneTree

const Polisher := preload("res://scripts/hub_polisher.gd")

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
	print("CRACKSHOT HUB POLISHER VISUAL PASS: physical tuft roots/tips, single brush batch, active contact shader and rotating head")
	quit()
