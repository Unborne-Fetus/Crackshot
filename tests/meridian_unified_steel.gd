extends SceneTree
const Arena := preload("res://scripts/arena.gd")
const Base := preload("res://scripts/meridian_base.gd")
const Book := preload("res://scripts/surface_catalog.gd")
const Look := preload("res://scripts/meridian_look.gd")
const OUT := "res://build/meridian-unified-steel/"
var misses := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, msg: String) -> void:
	if not ok:
		misses += 1
		printerr("CRACKSHOT MERIDIAN UNIFIED STEEL FAIL: ",msg)

func _bounds(n: MeshInstance3D) -> AABB:
	return n.mesh.get_aabb()

func _frame() -> Image:
	for i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _run() -> void:
	var render := DisplayServer.get_name()!="headless"
	if render:
		root.size = Vector2i(960,540)
		_expect(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))==OK,"capture directory")
	var arena := Arena.new()
	arena.sky_cycle_enabled = true
	root.add_child(arena)
	arena.build()
	arena.set_process(false)
	arena.set_physics_process(false)
	arena.set_outdoor_view(false,true)
	var base: Node3D = arena.open_world.base
	base.set_physics_process(false)
	var shared := Book.id(&"meridian_steel")
	var finishes := {}
	for key: StringName in [&"deck",&"tread",&"cladding",&"dark",&"wall_steel",&"trim"]:
		var mat: ShaderMaterial = base._materials[key]
		var band: Vector3 = mat.get_shader_parameter(&"station_steel_finish")
		finishes[band.x] = true
		_expect(mat.get_shader_parameter(&"station_shared_steel_id")==shared
			and mat.get_shader_parameter(&"station_meridian_origin").is_equal_approx(base.global_position)
			and mat.get_shader_parameter(&"station_all_steel")==true,"actual group uses alloy: "+String(key))
	_expect(finishes.size()>=4,"same steel has four or more roughness finishes")
	_expect(Look.kit("deck").get_shader_parameter(&"station_all_steel")!=true
		and base._materials[&"ramp"].get_shader_parameter(&"station_all_steel")!=true
		and base._materials[&"glass"].transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,"wings, ramp and glass do not inherit polished steel")
	var frame: MeshInstance3D = base.get_node("NavigationCanopyFrame")
	var lens: MeshInstance3D = base.get_node("NavigationCanopyDiffuser")
	var lens_y := _bounds(lens).position.y
	var lip_y := _bounds(frame).position.y
	_expect(lens_y-lip_y>.070 and lens_y-lip_y<.100,"canopy has a genuine 8 cm cut above steel lips")
	await physics_frame
	await physics_frame
	var camera := Camera3D.new()
	camera.fov = 62
	camera.far = 2400.0
	root.add_child(camera)
	camera.position = base.to_global(Vector3(4.1,12.1,-10.5))
	camera.look_at(base.to_global(Vector3(0,13.4,8.9)))
	camera.make_current()
	var day: Color = lens.material_override.emission
	var day_image: Image
	if render:
		day_image = await _frame()
	arena._basin_clock = (1.0-Arena.BASIN_INITIAL_PHASE)*Arena.BASIN_DAY_SECONDS
	arena._sync_basin_sky()
	var warm: Color = lens.material_override.emission
	_expect(day.b>day.r and warm.r>warm.g and warm.g>warm.b
		and base._materials[&"atrium_signal"].emission.is_equal_approx(Color("#ffad62"))
		and is_equal_approx(base._materials[&"atrium_signal"].emission_energy_multiplier,.34),
		"recessed canopy and blue day guides both warm with the sky clock")
	for mat: ShaderMaterial in base._atrium_steel_materials:
		_expect(is_equal_approx(mat.get_shader_parameter(&"station_steel_night"),1.0),"reflected fixture cues are synchronized")
	if render:
		var night_image := await _frame()
		_expect(day_image!=null and night_image!=null and day_image.get_size()==Vector2i(960,540)
			and night_image.get_size()==Vector2i(960,540),"actual same camera game captures")
		if day_image!=null and night_image!=null:
			var brightness_day := 0.0
			var brightness_night := 0.0
			for y in range(12,490,3):
				for xx in range(12,948,3):
					brightness_day += day_image.get_pixel(xx,y).get_luminance()
					brightness_night += night_image.get_pixel(xx,y).get_luminance()
			_expect(brightness_day>brightness_night*1.18 and brightness_night>brightness_day*.28,"night is visibly darker without going black")
			_expect(day_image.save_png(OUT+"01-day.png")==OK and night_image.save_png(OUT+"02-amber-night.png")==OK,"saved engine captures")
		camera.position = base.to_global(Vector3(3.1,13.0,-6.1))
		camera.look_at(base.to_global(Vector3(1,16.05,-9.1)))
		var close := await _frame()
		_expect(close!=null and close.save_png(OUT+"03-recessed-canopy.png")==OK,"saved visible cut and housing camera")
	arena.free()
	camera.free()
	if misses==0:
		print("CRACKSHOT MERIDIAN UNIFIED STEEL PASS ("+("Compatibility" if render else "headless")+")")
	quit(int(misses>0))
