extends SceneTree
## Walk-up camera on a streamed tree, not a material sample or test mesh.
const Arena := preload("res://scripts/arena.gd")
const Flora := preload("res://scripts/basin_flora.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const HubLook := preload("res://scripts/meridian_look.gd")
const District := preload("res://scripts/fortress_district.gd")
const OUTPUT := "res://build/bark-render/"

func _initialize() -> void:
	call_deferred("_run")

func _capture() -> Image:
	for _i in 5:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _stream_tree(world: Node3D) -> Array:
	var closest: Array = []
	var best := INF
	for spot: Vector2 in [Vector2(-2650,1430),Vector2(-3350,300),Vector2(3020,2930)]:
		var near: Vector3 = world._world(spot,world._rendered_height(spot))
		for _i in 12:
			world.update_view(near,false)
		for tile: Node3D in world.chunks.values():
			if tile.is_queued_for_deletion():
				continue
			# Same poses as MultiMesh, retained for collision. Godot's
			# dummy renderer does not give back MultiMesh transforms.
			for data: Array in tile.get_meta(&"growth_collision",[]):
				var kind: int = data[0]
				if kind<6:
					continue
				var name: String = Flora.LARGE_NAMES[kind-6]
				var batch := tile.get_node_or_null(name.replace(" ","")) as MultiMeshInstance3D
				if batch==null or not batch.is_visible_in_tree():
					continue
				var local: Transform3D = data[1]
				var scale_by: Vector3 = data[2]
				var pose := tile.global_transform*Transform3D(local.basis.scaled_local(scale_by),local.origin)
				var p := pose.origin
				var distance := Vector2(p.x-near.x,p.z-near.z).length()
				var flat: Vector2 = world._map(p)
				var ground: float = world._rendered_height(flat)
				if distance<best and absf(p.y-ground)<1.8 and ground>5.7:
					best=distance
					closest=[batch,pose]
		if not closest.is_empty():
			return closest
	return closest

func _run() -> void:
	Catalog.apply_render_atlases()
	var level := Arena.new()
	root.add_child(level)
	level.build()
	level.set_physics_process(false)
	level.set_outdoor_view(true)
	var world: Node3D = level.open_world
	var covered := {}
	for slot: String in HubLook.KIT_SURFACES:
		var id: int = HubLook.kit(slot).get_shader_parameter(&"surface_material_id")
		if id!=Catalog.id(HubLook.KIT_SURFACES[slot]):
			printerr("CRACKSHOT TEXTURE COVERAGE FAIL: hub ",slot)
			quit(1)
			return
		covered[id]=true
	var terrain: ShaderMaterial = world._terrain_mat
	var region_ids: PackedInt32Array = terrain.get_shader_parameter(&"region_surface_ids")
	if region_ids.size()!=12 or not terrain.get_shader_parameter(&"use_region_surfaces"):
		printerr("CRACKSHOT TEXTURE COVERAGE FAIL: missing regional terrain")
		quit(1)
		return
	for id: int in region_ids:
		covered[id]=true
	for key: StringName in District.MATERIAL_KEYS.values():
		covered[Catalog.id(key)]=true
	for i in range(6,12):
		var mesh: Mesh = world._growth_mesh[i]
		var material: ShaderMaterial = mesh.surface_get_material(0)
		covered[int(material.get_shader_parameter(&"bark_material_id"))]=true
		var uv: PackedVector2Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var grains := 0
		for p in uv:
			grains+=int(p.x>=0.0)
		if grains<30 or grains>=uv.size():
			printerr("CRACKSHOT TEXTURE COVERAGE FAIL: canopy UV separation")
			quit(1)
			return
	for key: StringName in [&"rippled_sand",&"wet_tidal_sand",&"meridian_steel",&"meridian_oxide",&"glass_clean",&"chipped_enamel",&"fractured_rock",&"streaked_slabs",&"shale_gravel"]:
		covered[Catalog.id(key)]=true
	if covered.has(-1) or covered.size()<36:
		printerr("CRACKSHOT TEXTURE COVERAGE FAIL: ",covered.keys())
		quit(1)
		return
	var witness := _stream_tree(world)
	if witness.is_empty():
		printerr("CRACKSHOT TEXTURE COVERAGE FAIL: no streamed tree")
		quit(1)
		return
	print("CRACKSHOT TEXTURE COVERAGE PASS: ",covered.size()," distinct catalog assignments; tree ",witness[0].name)
	if DisplayServer.get_name()=="headless":
		level.free()
		quit(0)
		return
	root.size=Vector2i(900,608)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var camera := Camera3D.new()
	camera.fov=55.0
	camera.far=2400.0
	root.add_child(camera)
	camera.make_current()
	var batch: MultiMeshInstance3D=witness[0]
	var pose: Transform3D=witness[1]
	var target := pose*Vector3(0,.245,0)
	var material: ShaderMaterial = batch.multimesh.mesh.surface_get_material(0)
	var normal := Vector3.FORWARD
	var at := target+normal*maxf(2.8,pose.basis.y.length()*.39)+Vector3.UP*.25
	var at_map: Vector2=world._map(at)
	at.y=maxf(world._rendered_height(at_map)+.86,at.y)
	camera.global_position=at
	camera.look_at(target)
	var before := await _capture()
	const SHIPPED_MIX := .84
	material.set_shader_parameter(&"bark_mix",0.0)
	var without := await _capture()
	material.set_shader_parameter(&"bark_mix",SHIPPED_MIX)
	var after := await _capture()
	var changed := 0
	var stable := 0
	for y in range(25,after.get_height()-25,3):
		for x in range(25,after.get_width()-25,3):
			var a:=after.get_pixel(x,y)
			var b:=without.get_pixel(x,y)
			var c:=before.get_pixel(x,y)
			var diff:=absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
			var drift:=absf(a.r-c.r)+absf(a.g-c.g)+absf(a.b-c.b)
			changed+=int(diff>.028 and diff>drift*2.1)
			stable+=int(diff<.006)
	var writes := without.save_png(OUTPUT+"01-trunk-before.png")==OK and after.save_png(OUTPUT+"02-trunk-library-wood.png")==OK
	# Side-on view of the real hub's tread, terrazzo, rail and cladding.
	var base: Node3D = world.base
	level.set_outdoor_view(false,true)
	camera.global_position=base.to_global(Vector3(-17.0,11.0,14.6))
	camera.look_at(base.to_global(Vector3(2.7,10.2,-5.3)))
	var hub := await _capture()
	writes = hub.save_png(OUTPUT+"03-meridian-finishes.png")==OK and writes
	if changed<110 or stable<110 or not writes:
		printerr("CRACKSHOT BARK RENDER FAIL: ",changed," changed; ",stable," stable; screenshots ",writes)
		quit(1)
	else:
		print("CRACKSHOT BARK RENDER PASS: ",changed," changed; ",stable," stable")
		quit(0)
	level.free()
	camera.free()
