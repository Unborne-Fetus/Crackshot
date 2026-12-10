extends SceneTree
## Revisit the formation touched in playtest ea5ba015. The collision fixture
## identifies the actual streamed object rather than guessing from the color.
const Arena := preload("res://scripts/arena.gd")
const Nature := preload("res://scripts/basin_natural_formations.gd")
const MARKED_CONTACT := Vector3(-2.99,78.05,-5724.74)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var level := Arena.new()
	level._basin_layout_override = 1
	root.add_child(level)
	level.build()
	level.set_physics_process(false)
	level.set_outdoor_view(true)
	level.set_environment_motion_active(false)
	var world: Node3D = level.open_world
	var key: Vector2i = world._cell(world._map(MARKED_CONTACT))
	world._ensure_chunk(key)
	world._set_flora_collision(key,true)
	var tile: Node3D = world.chunks[key]
	var batch := tile.get_node_or_null("AlienFormation5") as MultiMeshInstance3D
	var material: ShaderMaterial = batch.material_override as ShaderMaterial if batch!=null else null
	var same_slot := false
	for entry: Array in tile.get_meta(&"growth_collision",[]):
		if entry[0]==5 and tile.to_global(entry[1].origin).distance_to(Vector3(-2.579,75.711,-5726.334))<.07:
			same_slot = true
	await physics_frame
	await physics_frame
	var space := root.world_3d.direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(MARKED_CONTACT+Vector3.BACK*.7,MARKED_CONTACT+Vector3.FORWARD*.7,1)
	var hit := space.intersect_ray(ray)
	var collider := tile.get_node_or_null("GrowthCollision") as StaticBody3D
	var contact_ok: bool = collider!=null and hit.get("collider")==collider and (hit.position as Vector3).distance_to(MARKED_CONTACT)<.09
	var bound: bool = material==Nature.world_finish() and batch.multimesh.use_colors
	if not (same_slot and contact_ok and bound):
		printerr("ROADSIDE ROCK FINISH FAIL: original slot=",same_slot," actual contact=",contact_ok," live material=",bound)
		level.free()
		quit(1)
		return
	if DisplayServer.get_name()!="headless":
		root.size = Vector2i(720,480)
		var camera := Camera3D.new()
		camera.fov = 58.0
		level.add_child(camera)
		camera.make_current()
		camera.global_position = MARKED_CONTACT + Vector3(.7,1.3,5.2)
		camera.look_at(MARKED_CONTACT)
		material.set_shader_parameter(&"surface_relief",0.0)
		var baseline := await _frame()
		material.set_shader_parameter(&"surface_relief",1.0)
		var finished := await _frame()
		var size := finished.get_size()
		var pixels := 0
		for y in range(size.y/4,size.y*3/4,3):
			for x in range(size.x/4,size.x*3/4,3):
				var d := baseline.get_pixel(x,y)-finished.get_pixel(x,y)
				pixels += int(absf(d.r)+absf(d.g)+absf(d.b)>.028)
		print("ROADSIDE ROCK FINISH near pixel changes: ",pixels)
		if pixels<50:
			printerr("ROADSIDE ROCK FINISH FAIL: close texture is not visible")
			level.free()
			quit(1)
			return
	level.free()
	print("CRACKSHOT ROADSIDE ROCK FINISH PASS")
	quit()

func _frame() -> Image:
	for i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
