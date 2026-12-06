extends SceneTree
const Arena := preload("res://scripts/arena.gd")
const Book := preload("res://scripts/surface_catalog.gd")
const OUT := "res://build/meridian-steel-finishes/"
# Witness the real rear wall beside the south passage. The old view aimed
# into the Skyway lift shaft; its sign, glass, and cabin are not the steel
# panels this test claims to inspect.
const BRUSHED_EYE := Vector3(-5.1,14.2,-12.0)
const BRUSHED_WALL := Vector3(-8.46,15.95,-19.60)
var fails := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("CRACKSHOT MERIDIAN FINISH VARIATIONS FAIL: ",what)

func _frame() -> Image:
	for i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _run() -> void:
	var render := DisplayServer.get_name()!="headless"
	if render:
		root.size = Vector2i(960,540)
		_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))==OK,"capture directory")
	var arena := Arena.new()
	arena.sky_cycle_enabled = true
	root.add_child(arena)
	arena.build()
	arena.set_process(false)
	arena.set_physics_process(false)
	arena.set_outdoor_view(false,true)
	arena._basin_clock=fposmod(.50-Arena.BASIN_INITIAL_PHASE,1.0)*Arena.BASIN_DAY_SECONDS
	arena._sync_basin_sky()
	var base: Node3D = arena.open_world.base
	base.set_physics_process(false)
	var mesh_groups := [&"wall_steel",&"trim",&"deck",&"dark",&"cladding"]
	for i in mesh_groups.size():
		var mat: ShaderMaterial = base._materials[mesh_groups[i]]
		var finish: Vector3 = mat.get_shader_parameter(&"station_steel_finish")
		_check(mat.get_shader_parameter(&"station_shared_steel_id")==Book.id(&"meridian_steel")
			and mat.get_shader_parameter(&"station_finish_detail")==true
			and int(finish.z)==i+1,"each actual group receives its own treatment on one alloy")
	_check(base._materials[&"ramp"].get_shader_parameter(&"station_finish_detail")!=true,"outdoor ramp finish unchanged")
	# Test that the intended focus really is an unobstructed structural wall,
	# not an untreated window, void, or elevator fixture.
	await physics_frame
	var brush_ray := PhysicsRayQueryParameters3D.create(base.to_global(BRUSHED_EYE),
		base.to_global(BRUSHED_WALL)+base.global_basis*Vector3(0.0,0.0,-.8),1)
	var brush_hit := base.get_world_3d().direct_space_state.intersect_ray(brush_ray)
	var brush_collider := brush_hit.get("collider") as CollisionObject3D
	var brush_shape: Node = null
	if brush_collider!=null:
		brush_shape = brush_collider.shape_owner_get_owner(brush_collider.shape_find_owner(int(brush_hit.shape))) as Node
	_check(brush_shape!=null and brush_shape.get_meta(&"hub_polish_kind",&"") == &"wall",
		"brushed witness focuses a real uninterrupted steel wall")
	if render and fails==0:
		var camera := Camera3D.new()
		camera.fov = 59.0
		camera.far = 2450.0
		root.add_child(camera)
		camera.make_current()
		for shot: Array in [
			["01-machined-deck",Vector3(8.8,10.4,-8.9),Vector3(1.7,9.1,5.9)],
			["02-brushed-wall-and-rails",BRUSHED_EYE,BRUSHED_WALL],
			["03-honed-canopy",Vector3(10.8,14.6,-6.6),Vector3(16.2,18.86,-7.6)]]:
			camera.position = base.to_global(shot[1])
			camera.look_at(base.to_global(shot[2]))
			for mat: ShaderMaterial in base._atrium_steel_materials:
				mat.set_shader_parameter(&"station_finish_detail",false)
			var before := await _frame()
			for mat: ShaderMaterial in base._atrium_steel_materials:
				mat.set_shader_parameter(&"station_finish_detail",true)
			var after := await _frame()
			var altered := 0
			var stable := 0
			for y in range(14,526,3):
				for x in range(16,944,3):
					var a := after.get_pixel(x,y)
					var b := before.get_pixel(x,y)
					var d := absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
					altered += int(d>.027)
					stable += int(d<.005)
			var coverage := "%s visible changes and local control: %d, %d" % [shot[0],altered,stable]
			print("MERIDIAN FINISH WITNESS: ",coverage)
			_check(altered>100 and stable>500,coverage)
			_check(before.save_png(OUT+shot[0]+"-before.png")==OK and after.save_png(OUT+shot[0]+"-after.png")==OK,"save real before and after pair")
		camera.free()
	arena.free()
	if fails==0:
		print("CRACKSHOT MERIDIAN FINISH VARIATIONS PASS ("+("Compatibility" if render else "headless")+")")
	quit(int(fails>0))
