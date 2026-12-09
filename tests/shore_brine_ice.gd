extends SceneTree
## Geometry, unchanged collision, and optional real Compatibility A/B.
const Arena := preload("res://scripts/arena.gd")
const Ice := preload("res://scripts/shore_brine_ice.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const OUTPUT := "res://build/shore-brine-ice/"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(yes: bool, message: String) -> void:
	if not yes:
		failures += 1
		printerr("CRACKSHOT BRINE ICE FAIL: ",message)

func _frame() -> Image:
	for i in range(5):
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _run() -> void:
	root.size=Vector2i(960,640)
	Catalog.apply_render_atlases()
	var arena := Arena.new()
	root.add_child(arena)
	arena.build()
	arena.set_physics_process(false)
	arena.set_outdoor_view(true)
	# Advance neither ripples nor sky/foliage between the before and after frames.
	# The only change in the capture must be visibility of the same ice mesh.
	arena.set_environment_motion_active(false)
	var world: Node3D=arena.open_world
	var center: Vector3=world._world(Ice.ANCHOR,world.height_at(Ice.ANCHOR))
	for i in range(24):
		world.update_view(center,false)
	await physics_frame
	await physics_frame
	var tile: Node3D=world.chunks.get(world._cell(Ice.ANCHOR))
	_check(is_instance_valid(tile),"shore tile streamed")
	var ice := tile.get_node_or_null("IntegratedBrineIce") as MeshInstance3D if is_instance_valid(tile) else null
	if not is_instance_valid(ice):
		_check(false,"actual shore tile contains the integrated ice mesh")
		quit(1)
		return
	var ice_material := ice.material_override as ShaderMaterial
	if ice_material==null:
		ice_material=ice.mesh.surface_get_material(0) as ShaderMaterial
	_check(ice_material!=null,"integrated ice uses its refraction material")
	if ice_material!=null:
		var ice_code: String=ice_material.shader.code
		_check(ice_code.contains("fwidth(phase_a)") and ice_code.contains("fwidth(phase_b)") and ice_code.contains("sin(phase_a)*sin(phase_b)*wave_a*wave_b"),"subpixel refraction waves average to zero without changing broad refraction")
	var data := ice.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray=data[Mesh.ARRAY_COLOR]
	var buried := 0
	var feathered := 0
	var summit := 0.0
	for i in range(verts.size()):
		var point: Vector3=ice.to_global(verts[i])
		var height: float=point.y-world._rendered_height(world._map(point))
		if colors[i].r<0.001:
			buried+=int(height<-.07)
		elif colors[i].r<.12:
			feathered+=int(height>0.012 and height<.052)
		else:
			summit=maxf(summit,height)
	_check(buried==6*Ice.FACETS*3 and feathered==6*Ice.FACETS*6,"all outer feather vertices use real terrain, above and below without a seam")
	_check(summit>.98 and summit<1.32 and ice.get_child_count()==0,"hero form is raised and decorative, not a new collision body")
	_check(tile.get_node_or_null("WaterSurface")!=null,"adjacent clear water uses same streamed terrain tile")
	var base_y: float=world._rendered_height(Ice.ANCHOR)
	center.y=base_y
	var narrow_ray:=PhysicsRayQueryParameters3D.create(center+Vector3.UP*2.0,center-Vector3.UP*.4,1)
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(narrow_ray)
	_check(not hit.is_empty() and String(hit.collider.name)=="TerrainCollision" and absf(hit.position.y-base_y)<.05,"ray remains exact existing terrain through the visual shard")
	var render := DisplayServer.get_name()!="headless"
	if render:
		_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))==OK,"create screenshot directory")
		var camera := Camera3D.new()
		camera.fov=57.0
		camera.far=3800.0
		root.add_child(camera)
		camera.make_current()
		var pad:=Vector2(1190.5,361.0)
		camera.position=world._world(pad,world._rendered_height(pad)+1.54)
		camera.look_at(center+Vector3(0,.46,0))
		ice.hide()
		var before := await _frame()
		ice.show()
		var after := await _frame()
		ice.hide()
		var control := await _frame()
		ice.show()
		var count := 0
		var drift := 0
		for y in range(after.get_height()):
			for x in range(after.get_width()):
				var a:=before.get_pixel(x,y)
				var b:=after.get_pixel(x,y)
				var c:=control.get_pixel(x,y)
				var background:=absf(a.r-c.r)+absf(a.g-c.g)+absf(a.b-c.b)
				drift+=int(background>.045)
				if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>maxf(.045,2.0*background+.004):
					count+=1
		_check(drift<1500,"unchanged shoreline control outside the ice toggle (%d changed pixels)" % drift)
		_check(count>700 and count<100000,"visible but bounded shoreline dressing (%d changed pixels)" % count)
		_check(before.save_png(OUTPUT+"01-original-shore.png")==OK and after.save_png(OUTPUT+"02-blended-ice.png")==OK,"save same-camera shore comparison")
		# Toggle only the new shading on the exact same production mesh. Use
		# the preceding ice-off frame to mask out unrelated background motion.
		ice_material.set_shader_parameter(&"clouded_strata",0.0)
		var clear_ice := await _frame()
		ice_material.set_shader_parameter(&"clouded_strata",1.0)
		var clouded_ice := await _frame()
		var changed := 0
		var leaked := 0
		var retained := 0
		for y in range(clouded_ice.get_height()):
			for x in range(clouded_ice.get_width()):
				var with_cloud := clouded_ice.get_pixel(x,y)
				var no_cloud := clear_ice.get_pixel(x,y)
				var off := control.get_pixel(x,y)
				var drift_pixel := after.get_pixel(x,y)-with_cloud
				var delta := with_cloud-no_cloud
				var underlying := no_cloud-off
				var material_hit := absf(underlying.r)+absf(underlying.g)+absf(underlying.b)>.038
				var drift_amount := absf(drift_pixel.r)+absf(drift_pixel.g)+absf(drift_pixel.b)
				if absf(delta.r)+absf(delta.g)+absf(delta.b)>maxf(.027,2.0*drift_amount+.005):
					changed+=int(material_hit)
					leaked+=int(not material_hit)
				elif material_hit:
					retained+=1
		_check(changed>150 and retained>changed and leaked<changed,"visible lower frost, while most of the clear ice and nearby terrain stay unchanged")
		_check(clear_ice.save_png(OUTPUT+"03-clear-before.png")==OK and clouded_ice.save_png(OUTPUT+"04-clouded-after.png")==OK,"save ice material A/B")
		print("BRINE ICE STRATA: ",changed," changed ice samples, ",retained," retained clear samples, ",leaked," samples beyond old ice mask")
	if failures==0:
		print("CRACKSHOT BRINE ICE PASS (%s; %d embedded feather verts)" % ["Compatibility pixels" if render else "geometry and collision",buried])
	quit(int(failures!=0))
