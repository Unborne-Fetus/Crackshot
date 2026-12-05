extends SceneTree
## Same-camera captures of the production northern Basin lake shore.
## Swapping individual atlas inputs independently establishes that the
## pictures differ because real dry and tidal atlas texels are drawn.
const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const OUTPUT := "res://build/sand-render/"
const DRY := &"surface_dry_sand_id"
const WET := &"surface_wet_sand_id"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT SAND RENDER FAIL: ",description)

func _frame() -> Image:
	for _i in range(5):
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image!=null and not image.is_empty())
	return image

func _save(image: Image, title: String) -> void:
	_check(image.save_png(OUTPUT+title+".png")==OK,"save "+title)

func _delta(a: Color,b: Color) -> float:
	return absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("CRACKSHOT SAND RENDER FAIL: this needs a supported Compatibility display")
		quit(1)
		return
	_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))==OK,"create output")
	root.size=Vector2i(900,608)
	Catalog.apply_render_atlases()
	var level := Arena.new()
	root.add_child(level)
	level.build()
	level.set_physics_process(false)
	# A texture A/B must isolate the material ID, not moving vegetation,
	# rotating sky light or other elapsed-time changes between captures.
	level.set_environment_motion_active(false)
	RenderingServer.global_shader_parameter_set(&"crackshot_basin_motion_seconds",0.0)
	level.set_outdoor_view(true)
	var world: Node3D=level.open_world
	var camera := Camera3D.new()
	camera.fov=60.0
	camera.far=2800.0
	root.add_child(camera)
	camera.make_current()
	# North is brighter/granular exposed bank, south the cool shallow bed.
	var center: Vector3=world._world(Vector2(1180,364),World.WATER_LEVEL)
	camera.global_position=center+Vector3(0.0,19.0,7.0)
	camera.look_at(center)
	for _i in range(14):
		world.update_view(camera.global_position,false)
	var material: ShaderMaterial=world._terrain_mat
	var dry: int=Catalog.id(&"rippled_sand")
	var wet: int=Catalog.id(&"wet_tidal_sand")
	var witness: int=Catalog.id(&"rubber")
	_check(dry>=0 and wet>=0 and dry!=wet and witness>=0,"recognized exact original catalog slots")
	_check(int(material.get_shader_parameter(DRY))==dry and int(material.get_shader_parameter(WET))==wet,
		"ordinary streamed Terrain is bound to both exact catalog finishes")
	world._water_mat.set_shader_parameter(&"water_time",.7)
	material.set_shader_parameter(&"wet_optics_time",.7)
	var shipped := await _frame()
	material.set_shader_parameter(&"surface_variation",0.0)
	var tiled := await _frame()
	_save(tiled,"03-lake-with-repeating-pattern")
	_save(shipped,"04-lake-with-varied-pattern")
	var varied_count := 0
	for y in range(90,shipped.get_height()-90,5):
		for x in range(90,shipped.get_width()-90,5):
			varied_count+=int(_delta(shipped.get_pixel(x,y),tiled.get_pixel(x,y))>.053)
	_check(varied_count>190,"phase warp visibly breaks up the repeating pattern: %d" % varied_count)
	material.set_shader_parameter(&"surface_variation",1.0)
	material.set_shader_parameter(DRY,-1)
	material.set_shader_parameter(WET,-1)
	var before := await _frame()
	material.set_shader_parameter(DRY,witness)
	material.set_shader_parameter(WET,wet)
	var dry_swap := await _frame()
	material.set_shader_parameter(DRY,dry)
	material.set_shader_parameter(WET,witness)
	var wet_swap := await _frame()
	material.set_shader_parameter(WET,wet)
	_save(before,"01-lake-without-sand")
	_save(shipped,"02-lake-with-library-sand")
	var dry_active := 0
	var wet_active := 0
	var bank_changed := 0

	# Exclude viewport edges and compare lots of actual drawn pixels, not
	# handpicked highlight pixels. Region must have changed broadly, while
	# the dry and wet slot swaps leave all other bank math untouched.
	for y in range(roundi(shipped.get_height()*.14),roundi(shipped.get_height()*.86),4):
		for x in range(roundi(shipped.get_width()*.15),roundi(shipped.get_width()*.85),4):
			var color := shipped.get_pixel(x,y)
			var d := _delta(color,dry_swap.get_pixel(x,y))
			var w := _delta(color,wet_swap.get_pixel(x,y))
			var change := _delta(color,before.get_pixel(x,y))
			dry_active += int(d>.047 and d>w*1.45)
			wet_active += int(w>.047 and w>d*1.45)
			bank_changed += int(change>.047)
	_check(dry_active>65,"actual rippled dry atlas contribution: %d resolved pixels" % dry_active)
	_check(wet_active>65,"actual tidal wet atlas contribution: %d resolved pixels" % wet_active)
	_check(bank_changed>160,"broad visible shore change: %d resolved pixels" % bank_changed)
	# Positive render is deliberately centered on sand. Independently
	# place a camera over actual dry stone/clay to verify no global recolor.
	var rock: Vector2=World.HUB_MAP+Vector2(-251.0,233.0)
	var foot: Vector3=world._world(rock,world._rendered_height(rock))
	camera.global_position=foot+Vector3.UP*6.0+Vector3(0,0,1.5)
	camera.look_at(foot)
	for _i in 14:
		world.update_view(camera.global_position,false)
	var regional := await _frame()
	material.set_shader_parameter(DRY,-1)
	material.set_shader_parameter(WET,-1)
	var regional_without := await _frame()
	var unchanged := 0
	var total := 0
	for y in range(80,regional.get_height()-80,5):
		for x in range(80,regional.get_width()-80,5):
			unchanged+=int(_delta(regional.get_pixel(x,y),regional_without.get_pixel(x,y))<.010)
			total+=1
	_check(unchanged>total*.95,"actual dry inland color remains unchanged: %d/%d" % [unchanged,total])
	if failures==0:
		print("CRACKSHOT SAND RENDER PASS: ",dry_active," dry; ",wet_active,
			" wet; ",bank_changed," visible shore; ",unchanged," unchanged samples")
	level.free()
	camera.free()
	quit(0 if failures==0 else 1)
