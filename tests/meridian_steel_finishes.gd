extends SceneTree
const Arena := preload("res://scripts/arena.gd")
const Book := preload("res://scripts/surface_catalog.gd")
const OUT := "res://build/meridian-steel-finishes/"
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
	if render and fails==0:
		var camera := Camera3D.new()
		camera.fov = 59.0
		camera.far = 2450.0
		root.add_child(camera)
		camera.make_current()
		for shot: Array in [
			["01-machined-deck",Vector3(8.8,10.4,-8.9),Vector3(1.7,9.1,5.9)],
			["02-brushed-wall-and-rails",Vector3(8.5,13.2,-13.8),Vector3(13.4,13.45,-19.6)],
			["03-honed-canopy",Vector3(3.2,13.6,-8.5),Vector3(4.8,18.5,-12.6)]]:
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
			_check(altered>100 and stable>500,String(shot[0])+" visible changes and local control: "+str(altered)+", "+str(stable))
			_check(before.save_png(OUT+shot[0]+"-before.png")==OK and after.save_png(OUT+shot[0]+"-after.png")==OK,"save real before and after pair")
		camera.free()
	arena.free()
	if fails==0:
		print("CRACKSHOT MERIDIAN FINISH VARIATIONS PASS ("+("Compatibility" if render else "headless")+")")
	quit(int(fails>0))
