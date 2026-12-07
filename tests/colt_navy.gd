extends SceneTree
const Models := preload("res://scripts/arsenal_models.gd")
const Navy := preload("res://scripts/colt_navy.gd")
const Finish := preload("res://shaders/colt_navy_finish.gdshader")
const Gallery := preload("res://scripts/workshop_model_gallery.gd")
const Room := preload("res://scripts/workshop_model_room.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT COLT NAVY FAIL: ",label)

func _run() -> void:
	var artist := Models.new()
	for compact: bool in [false,true]:
		var rig := artist.build(2,"Colt Navy",Color.SKY_BLUE,true,compact)
		root.add_child(rig.model)
		var exterior: Node3D = rig.chassis.get_node("ColtNavyExterior")
		var barrel := exterior.find_child("OctagonalBarrel",true,false) as MeshInstance3D
		check(barrel!=null and exterior.find_child("WalnutLeft",true,false)!=null
			and exterior.find_child("WalnutRight",true,false)!=null,"uploaded barrel and both grip panels are fitted")
		check(exterior.find_child("SilverSnakeLeft",true,false)!=null
			and exterior.find_child("SilverSnakeRight",true,false)!=null,"silver snake inlay is present on both sides")
		check(not rig.chassis.has_node("PivotSuppressor") and rig.chassis.find_children("*","CollisionShape3D",true,false).is_empty(),
			"replacement keeps the supplied silhouette and has no gameplay collision")
		var seen := {}
		for group: Node3D in [exterior,rig.feed,rig.action]:
			for piece: MeshInstance3D in group.find_children("*","MeshInstance3D",true,false):
				for surface in piece.mesh.get_surface_count():
					var material := piece.get_active_material(surface)
					if material is ShaderMaterial:
						check(material.shader==Finish,"model uses the intended surface shader")
						seen[material.resource_name] = true
		check(seen.size()==5,"blued steel, case colors, walnut, brass and silver are all assigned")
		var barrel_in_rig: Transform3D = rig.chassis.global_transform.affine_inverse()*barrel.global_transform
		var bore_bounds: AABB = barrel_in_rig*barrel.mesh.get_aabb()
		check(absf(bore_bounds.position.z-Vector3(rig.muzzle).z)<.002,"visual muzzle matches the end of the actual uploaded barrel")
		var fixed := exterior.transform
		for t: float in [.0,.20,.31,.37,.40,.56,.675,.81,.99,1.0]:
			artist.apply_pose(rig,t,true,0.0)
			check(exterior.transform.is_equal_approx(fixed),"reload never detaches the barrel or grip")
			check(rig.action.position.is_equal_approx(Vector3(rig.action_home)),"hammer remains pinned during reload")
			var anchor: Vector3 = rig.feed.transform*Navy.VISUAL_ANCHOR
			check(anchor.is_equal_approx(Vector3(rig.feed_home)+Navy.VISUAL_ANCHOR*float(rig.get("sidearm_scale",1.0))),
				"cylinder keeps the same contact point throughout the reload")
			if is_equal_approx(t,.37) or is_equal_approx(t,.675):
				check(rig.seated_visual.visible and rig.seated_visual.get_child_count()==6 and not rig.refill_visual.visible,
					"six face accents show before the drop and after the refill")
			if is_equal_approx(t,.40) or is_equal_approx(t,.56):
				check(not rig.seated_visual.visible,"the displayed cylinder is empty between the two beats")
			if is_equal_approx(t,.675):
				var palm: Node3D = rig.offhand.get_node("PaddedGlove")
				var mark := palm.to_global(Vector3(.007,.012,-.030))
				var seat: Vector3 = rig.feed.to_global(Vector3(-.012,-.019,.042))
				check(mark.distance_to(seat)<.002,"palm contacts the animated cylinder, not an offset float")
			if is_equal_approx(t,.37):
				check(rig.feed.visible and rig.feed.rotation.length()>.50
					and rig.action.rotation.x<-.65,"open frame shows the cylinder pivot and clearly pronounced hammer motion")
			if is_equal_approx(t,.56):
				check(rig.offhand.visible and rig.refill_visual.visible,
					"the support hand brings in the visible refill cluster")
		for i in 6:
			var moving: Node3D = rig.refill_visual.get_child(i)
			var rest: Node3D = rig.seated_visual.get_child(i)
			check(moving.has_node("Volume") and moving.has_node("ContrastTip")
				and not rest.has_node("Volume") and rest.has_node("Inset"),
				"incoming props are sculpted and distinct from sealed face highlights")
			if moving.has_node("Volume") and moving.has_node("ContrastTip"):
				var bulk := moving.get_node("Volume") as MeshInstance3D
				var tip := moving.get_node("ContrastTip") as MeshInstance3D
				check(bulk.mesh.get_aabb().size.y>.019 and tip.position.y>bulk.position.y
					and tip.mesh.surface_get_material(0)!=bulk.mesh.surface_get_material(0),
					"the refill profile has matching depth and a contrasting tip")
		artist.apply_pose(rig,.0,false,.0)
		check(rig.feed.visible and rig.feed.position.is_equal_approx(Vector3(rig.feed_home))
			and rig.feed.rotation.is_zero_approx() and rig.action.rotation.is_zero_approx(),"interruption restores the complete seated revolver")
		artist.apply_form(rig,1.0,0.0)
		check(rig.secondary.visible and rig.secondary.has_node("ColtNavyExterior"),"dual wield uses the same replacement")
		artist.apply_pose(rig,0.0,false,1.0)
		artist.apply_form(rig,1.0,1.0,1)
		check(rig.action.rotation.is_zero_approx() and rig.feed.rotation.is_zero_approx()
			and rig.second_slide.rotation.x<-.5 and rig.second_cylinder.rotation.z<-.9,"left shot articulates only the left hammer and cylinder")
		rig.model.free()
	var factory := Gallery.new()
	factory._build_catalog()
	var preview_parent := Node3D.new()
	root.add_child(preview_parent)
	for source: StringName in [&"weapon",&"super"]:
		var row := {"id":"arsenal_2" if source==&"weapon" else "super_2","source":source,"variant":2}
		check(Room._is_painted_weapon_display(row),"distant handgun requests the current art")
		var proxy := Room.PreviewBake.build(factory,preview_parent,row)
		check(proxy!=null and proxy.surface_get_array_index_len(0)>0 and proxy.surface_get_array_index_len(0)<=1500,
			"current Colt Navy keeps the distant exhibit triangle budget")
	factory.free()
	preview_parent.free()
	if DisplayServer.get_name()!="headless":
		await _render(artist)
	if failures==0:
		print("CRACKSHOT COLT NAVY PASS: supplied art, five finishes, bilateral inlay, fitted bore, reload and dual mechanisms")
	if failures==0 and DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--preview"):
		return
	quit(int(failures>0))

func _render(artist: RefCounted) -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#171e28")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#ccd8ec")
	environment.ambient_light_energy = .65
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#6d829a")
	sky_material.sky_horizon_color = Color("#dbe1e7")
	sky_material.ground_horizon_color = Color("#c8c1b2")
	sky_material.ground_bottom_color = Color("#252b38")
	sky.sky_material = sky_material
	environment.sky = sky
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	world.environment = environment
	root.add_child(world)
	for i in 2:
		var light := DirectionalLight3D.new()
		root.add_child(light)
		light.rotation_degrees = Vector3(-42,-28,0) if i==0 else Vector3(26,150,0)
		light.light_energy = 1.8 if i==0 else .65
	var rig: Dictionary = artist.build(2,"Colt Navy",Color.SKY_BLUE)
	root.add_child(rig.model)
	rig.firing.hide()
	rig.offhand.hide()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = .67
	camera.position = Vector3(-1.0,.13,.05)
	camera.look_at(Vector3(0,-.055,-.17))
	camera.make_current()
	for i in 8:
		await RenderingServer.frame_post_draw
	var out := "res://build/model-render/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var image := root.get_texture().get_image()
	check(image!=null and not image.is_empty(),"rendered studio framebuffer exists")
	if image!=null and not image.is_empty():
		check(image.save_png(out+"colt-navy-studio.png")==OK,"saved real Compatibility studio capture")
