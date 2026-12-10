extends SceneTree
const Models := preload("res://scripts/arsenal_models.gd")
const Jasper := preload("res://scripts/sniper_jasper_exterior.gd")
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var models := Models.new()
	var current: Dictionary = models.build(3,"Sniper",Color.WHITE)
	var control: Dictionary = models.build(3,"Sniper",Color.WHITE,false)
	var imported := current.chassis.get_node_or_null("CrimsonJasperExterior") as Node3D
	var mounted := current.feed.get_node_or_null("ForgedCarbonDisplay") as Node3D
	var ok := imported!=null and mounted!=null
	var decor := current.chassis.get_node_or_null("LongbreathDecorativeKeels") as Node3D
	ok = ok and decor!=null and control.chassis.get_node_or_null("LongbreathDecorativeKeels")==null
	if decor!=null:
		ok = ok and decor.get_child_count()==4 and decor.find_children("*","CollisionObject3D",true,false).is_empty()
		for piece: MeshInstance3D in decor.get_children():
			var bounds := piece.get_aabb()
			ok = ok and (bounds.position.x>.013 or bounds.end.x<-.013) and bounds.position.z<-.970 \
				and bounds.end.z>-.970 and piece.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if ok:
		var seen := {}
		for group: Node3D in [imported,mounted]:
			for node: MeshInstance3D in group.find_children("*","MeshInstance3D",true,false):
				var m := node.mesh.surface_get_material(0)
				seen[m.resource_name]=seen.get(m.resource_name,0)+1
		ok = (seen.get("06 Crimson Jasper")==3 and seen.get("Warm figured walnut")==1
			and seen.get("Dark brass-gold")==7 and seen.get("Satin black forged carbon")==12
			and mounted.find_children("*","MeshInstance3D",true,false).size()==2)
		for name: String in ["Object_4","Object_5","Object_7","Object_8","Object_13","Object_14","Object_15","Object_16"]:
			ok = ok and imported.find_child(name,true,false)==null
	var unaltered := Jasper.Art.instantiate() as Node3D
	var original_gold := unaltered.find_child("Object_28",true,false) as MeshInstance3D
	var shown_gold := imported.find_child("Object_28",true,false) as MeshInstance3D
	if shown_gold!=null and original_gold!=null:
		var start := original_gold.transform*original_gold.get_aabb()
		var shown := shown_gold.transform*shown_gold.get_aabb()
		# The visible gold panel extends from its original back edge.
		# Its width, height, paint, and underlying mesh all stay intact.
		ok = ok and absf(start.position.x-shown.position.x)<.001 and shown.end.x>start.end.x+.45 \
			and absf(start.size.y-shown.size.y)<.001 and absf(start.size.z-shown.size.z)<.001 \
			and shown_gold.mesh==original_gold.mesh
	else:
		ok = false
	for original: MeshInstance3D in unaltered.find_children("*","MeshInstance3D",true,false):
		var installed := imported.find_child(str(original.name),true,false) as MeshInstance3D
		if installed!=null and installed!=shown_gold:
			ok = ok and installed.transform.is_equal_approx(original.transform)
	unaltered.free()
	for key: String in ["muzzle","hand_rest","feed_home","action_home","recoil_move","action_travel"]:
		ok = ok and current[key]==control[key]
	models.apply_form(current,1.,0.)
	ok = ok and not current.feed.visible and current.sleek_mag.visible
	models.apply_form(current,0.,0.)
	ok = ok and current.feed.visible and not current.sleek_mag.visible
	current.model.free()
	control.model.free()
	if ok:
		print("CRACKSHOT SNIPER JASPER FINISH PASS")
	else:
		printerr("CRACKSHOT SNIPER JASPER FINISH FAIL")
	quit(int(not ok))
