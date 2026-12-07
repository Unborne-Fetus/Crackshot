extends SceneTree
const Finish := preload("res://scripts/held_rain_finish.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT HELD RAIN FAIL: ",label)

func _visual(parent: Node3D, material: Material, surface := false) -> MeshInstance3D:
	var shape := BoxMesh.new()
	var piece := MeshInstance3D.new()
	piece.mesh=shape
	if surface:
		shape.material=material
	else:
		piece.material_override=material
	parent.add_child(piece)
	return piece

func _view() -> Node3D:
	var container := Node3D.new()
	var chassis := Node3D.new()
	chassis.name="PersistentChassis"
	container.add_child(chassis)
	root.add_child(container)
	return chassis

func _run() -> void:
	var source := StandardMaterial3D.new()
	source.roughness=.58
	source.metallic_specular=.31
	var image := Image.create(2,2,false,Image.FORMAT_RGBA8)
	image.fill(Color("#86734d"))
	source.albedo_texture=ImageTexture.create_from_image(image)
	var emissive := StandardMaterial3D.new()
	emissive.emission_enabled=true
	var transparent := StandardMaterial3D.new()
	transparent.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	var gridline := ShaderMaterial.new()
	gridline.shader=Finish.GRIDLINE
	gridline.set_shader_parameter(&"reservoir",.2)
	var colt := ShaderMaterial.new()
	colt.shader=Finish.COLT
	var wet := _view()
	var dry := _view()
	var wet_surface := _visual(wet,source,true)
	var dry_surface := _visual(dry,source,true)
	var wet_override := _visual(wet,source)
	var darkpiece := _visual(wet,source)
	darkpiece.layers=0
	var trim := _visual(wet,emissive)
	var glass := _visual(wet,transparent)
	var wet_gridline := _visual(wet,gridline)
	var dry_gridline := _visual(dry,gridline)
	var wet_colt := _visual(wet,colt,true)
	var wet_finish := Finish.new()
	var dry_finish := Finish.new()
	wet_finish.install(wet.get_parent())
	dry_finish.install(dry.get_parent())
	var local: StandardMaterial3D = wet_surface.get_active_material(0)
	var dry_local: StandardMaterial3D = dry_surface.get_active_material(0)
	_check(local!=source and local!=dry_local and dry_local!=source,"active materials are local even when sharing imported mesh finish")
	_check(local==wet_override.material_override and local.albedo_texture==source.albedo_texture,"one override per shared source with the authored texture intact")
	_check(darkpiece.material_override==source and trim.material_override==emissive and glass.material_override==transparent,"hidden legacy, emissive and translucent surfaces are untouched")
	_check(wet_gridline.material_override==gridline and wet_colt.get_active_material(0)==colt,"authored shaders keep their live material bindings")
	_check(wet_finish._shader_pieces.size()==2 and dry_finish._shader_pieces.size()==1,"both authored shader types are weather-enabled")
	wet_finish.update(.25,1.0)
	_check(wet_finish.amount>0 and wet_finish.amount<1,"wetting begins gradually")
	for frame in 7:
		wet_finish.update(.25,1.0)
	_check(is_equal_approx(wet_finish.amount,1.0) and local.roughness<source.roughness
		and local.metallic_specular>source.metallic_specular,"fully exposed surfaces gain sheen")
	_check(is_equal_approx(dry_local.roughness,.58) and is_equal_approx(source.roughness,.58)
		and is_equal_approx(float(gridline.get_shader_parameter(&"reservoir")),.2),"dry control, shared source and coolant parameters are unchanged")
	if DisplayServer.get_name()!="headless":
		await process_frame
		_check(is_equal_approx(float(wet_gridline.get_instance_shader_parameter(&"held_rain_amount")),1.0)
			and is_equal_approx(float(wet_colt.get_instance_shader_parameter(&"held_rain_amount")),1.0)
			and is_zero_approx(float(dry_gridline.get_instance_shader_parameter(&"held_rain_amount"))),"custom finishes receive wetness per visual instance")
	wet_finish.update(.25,0.0)
	_check(wet_finish.amount>.95 and wet_finish.amount<1,"shelter starts gradual drying")
	for frame in 40:
		wet_finish.update(.25,0.0)
	_check(is_zero_approx(wet_finish.amount) and is_equal_approx(local.roughness,.58)
		and is_equal_approx(local.metallic_specular,.31),"fully dry appearance is exactly restored")
	wet.get_parent().free()
	dry.get_parent().free()
	if failures==0:
		print("CRACKSHOT HELD RAIN PASS: shared-source independence, preserved shaders and textures, gradual wetting and drying")
	quit(int(failures>0))
