extends SceneTree
## The live shotgun uses the approved finish. Confirm a true material-only
## substitution, untouched tactical props, and identical silhouettes/poses.
const Artist := preload("res://scripts/arsenal_models.gd")
const Arsenal := preload("res://scripts/arsenal.gd")
const Finish := preload("res://scripts/breakbeam_finish.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok:bool,reason:String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT BREAKBEAM FINISH FAIL: ",reason)

func _meshes(node: Node,output: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		output.append(node)
	for child: Node in node.get_children():
		_meshes(child,output)

func _compare(a: Dictionary,b: Dictionary,slot: int) -> void:
	var meshes_a: Array[MeshInstance3D] = []
	var meshes_b: Array[MeshInstance3D] = []
	_meshes(a.model,meshes_a)
	_meshes(b.model,meshes_b)
	_check(meshes_a.size()==meshes_b.size(),"identical number of draw meshes slot "+str(slot))
	var tigerwood := 0
	var alloy := 0
	for i in mini(meshes_a.size(),meshes_b.size()):
		var stock := meshes_a[i]
		var candidate := meshes_b[i]
		var path: NodePath = b.model.get_path_to(candidate)
		_check(candidate!=null and stock.visible==candidate.visible
			and stock.global_transform.is_equal_approx(candidate.global_transform)
			and stock.mesh.get_aabb().is_equal_approx(candidate.mesh.get_aabb()),
			"identical pose and geometry "+String(path))
		if candidate==null:
			continue
		var mat:=candidate.material_override as ShaderMaterial
		if mat!=null and mat.shader==Finish.ShaderSource:
			_check(slot==0 and b.chassis.is_ancestor_of(candidate),"only approved existing shotgun chassis meshes are coated")
			for prop: StringName in Finish.SKIP:
				_check(not String(path).contains(String(prop)),"conversion/reward/inspection props unchanged")
			if int(mat.get_shader_parameter(&"finish_kind"))==1:
				tigerwood+=1
			else:
				alloy+=1
		if slot!=0:
			_check(candidate.material_override.get_class()==stock.material_override.get_class(),"other slots keep material class")
			var old_skin := stock.material_override as StandardMaterial3D
			var current_skin := candidate.material_override as StandardMaterial3D
			if old_skin!=null and current_skin!=null:
				_check(current_skin.albedo_color.is_equal_approx(old_skin.albedo_color) and
					is_equal_approx(current_skin.roughness,old_skin.roughness) and
					is_equal_approx(current_skin.metallic,old_skin.metallic),"other weapons retain original finishes")
	_check((tigerwood>=10 and alloy>=10) if slot==0 else (tigerwood==0 and alloy==0),
		"tigerwood reaches real stock and handguard, gunmetal only its hardware")

func _run() -> void:
	var original := Artist.new()
	var shipping := Artist.new()
	for slot in Arsenal.WEAPONS.size():
		var specification: Dictionary = Arsenal.WEAPONS[slot]
		var a: Dictionary = original.build(slot,specification.name,specification.accent,false)
		var b: Dictionary = shipping.build(slot,specification.name,specification.accent)
		root.add_child(a.model)
		root.add_child(b.model)
		await process_frame
		_compare(a,b,slot)
		var old_muzzle := original.apply_form(a,.63,.29)
		var new_muzzle := shipping.apply_form(b,.63,.29)
		_check(old_muzzle.is_equal_approx(new_muzzle),"same authored muzzle solution through conversion")
		a.model.free()
		b.model.free()
	if failures==0:
		print("CRACKSHOT BREAKBEAM FINISH PASS: shotgun tigerwood only; conversion, meshes, fitted gloves and other guns unchanged")
	quit(int(failures>0))
