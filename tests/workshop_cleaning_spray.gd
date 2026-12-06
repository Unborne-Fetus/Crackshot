extends SceneTree
const Gallery := preload("res://scripts/workshop_model_gallery.gd")
const Game := preload("res://main.tscn")
const Spray := preload("res://scripts/hub_cleaning_spray.gd")
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var gallery := Gallery.new()
	gallery._build_catalog()
	var entries := gallery.catalog.filter(func(row: Dictionary) -> bool: return row.id=="hub_polisher")
	var ok := entries.size()==1
	if ok:
		ok = entries[0].title=="Hub cleaning spray"
		var exhibit := Node3D.new()
		root.add_child(exhibit)
		gallery._build_asset(exhibit,entries[0].source,entries[0].variant)
		var bottle := exhibit.get_child(0)
		ok = ok and bottle.has_node("CleaningSprayBottle") and bottle.has_node("SprayTrigger")
		exhibit.queue_free()
	gallery.free()
	var spray := Spray.new()
	root.add_child(spray)
	var mist: MultiMesh = spray._mist.multimesh
	var mat := mist.mesh.material as StandardMaterial3D
	ok = ok and mist.instance_count==Spray.DROPLETS and mat.albedo_texture==Spray.mist_texture()
	ok = ok and mat.albedo_texture.get_image().has_mipmaps() and mat.texture_filter==BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ok = ok and spray._mist.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var has_render_readback:=DisplayServer.get_name()!="headless"
	for strength: float in [0.0,.25,.5,1.0,0.0]:
		spray._update_mist(.19,strength,.18)
		ok = ok and mist.visible_instance_count==roundi(Spray.DROPLETS*strength)
		for i in mist.visible_instance_count:
			# Dummy renderer returns identity transforms/white for instance readback.
			# Always test actual sample bounds, and assert GPU upload where available.
			var t:=fposmod(.19*2.6+float(i)*.61803399,1.0)
			var radial:=fposmod(float(i)*.754877666+.11,1.0)
			var sample:=Spray.mist_sample(t,radial,float(i)*2.399963,strength,.18)
			var at:=Vector3(sample.x,sample.y,sample.z)
			ok = ok and at.is_finite() and at.y<=.0001 and at.y>=-.1801
			ok = ok and Vector2(at.x,at.z).length()<=.0551 and sample.w>=0.0 and sample.w<=.51
			if has_render_readback:
				ok = ok and mist.get_instance_transform(i).origin.is_equal_approx(Spray.NOZZLE+at)
				ok = ok and absf(mist.get_instance_color(i).a-sample.w)<.006
	var frozen := mist.get_instance_transform(0)
	spray._update_mist(.71,0.0,.18)
	ok = ok and mist.get_instance_transform(0).is_equal_approx(frozen)
	spray.free()
	var game := Game.instantiate()
	ok = ok and game._gear_name(&"")=="Hub Cleaning Spray"
	game.free()
	await process_frame
	if ok:
		print("CRACKSHOT WORKSHOP CLEANING SPRAY PASS")
	else:
		printerr("CRACKSHOT WORKSHOP CLEANING SPRAY FAIL")
	quit(int(not ok))
