extends SceneTree
## Real Compatibility readbacks. Run without --headless (for CI: xvfb-run).
const Arena := preload("res://scripts/arena.gd")
const OUT := "build/basin-sky-cycle"
var _failures := 0
var _arena: Node3D
var _sky_material: ShaderMaterial

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("BASIN SKY FAIL: " + message)

func _run() -> void:
	var clock_only := "--clock-only" in OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" and not clock_only:
		_expect(false,"use a real Compatibility renderer, not the headless dummy")
		quit(1)
		return
	# Exercise the same production Arena setup/clock, without loading terrain
	# or polluting the capture with world meshes, HUD, gameplay, or save data.
	_arena = Arena.new()
	_arena.sky_cycle_enabled = true
	root.add_child(_arena)
	_arena.set_process(false)
	_arena.set_physics_process(false)
	_arena._lighting()
	_arena.set_outdoor_view(true)
	_sky_material = _arena._basin_sky.sky_material
	var starting_cloud_phase := float(_sky_material.get_shader_parameter(&"cloud_phase"))
	var starting_cycle_phase := float(_sky_material.get_shader_parameter(&"cycle_phase"))
	_arena._advance_basin_sky(1.2)
	_expect(float(_sky_material.get_shader_parameter(&"cloud_phase")) > starting_cloud_phase
		and float(_sky_material.get_shader_parameter(&"cycle_phase")) > starting_cycle_phase,
		"enabled Arena clock did not drive the visible production material")
	# Several render ticks accumulate motion before the 4 Hz reflection sample.
	_arena._basin_clock_tick = 0.0
	_arena._sync_basin_sky()
	var coarse_anchor: float = _arena._basin_sky_anchor
	var coarse_phase := float(_sky_material.get_shader_parameter(&"cloud_phase"))
	for i in 5:
		_arena._advance_basin_sky(0.025)
		_expect(is_equal_approx(_arena._basin_sky_anchor,coarse_anchor) and is_equal_approx(float(_sky_material.get_shader_parameter(&"cloud_phase")),coarse_phase),
			"render-frame sky animation unexpectedly changed the IBL material")
	_expect(_arena._basin_clock>coarse_anchor+0.10,"substep render clock stopped advancing")
	_arena._advance_basin_sky(0.15)
	_expect(_arena._basin_sky_anchor>coarse_anchor and float(_sky_material.get_shader_parameter(&"cloud_phase"))>coarse_phase,
		"coarse clock must still resync radiance and lighting")
	var noon_key: float = _arena._key_light.light_energy
	_arena._advance_basin_sky(Arena.BASIN_DAY_SECONDS*0.46)
	_expect(_arena._key_light.light_energy < noon_key*0.45,
		"night changed the sky without lighting the hills accordingly")
	_arena.set_outdoor_view(false)
	var indoor_basis: Basis = _arena._key_light.basis
	var indoor_sky: Sky = _arena._atmosphere.sky
	_arena._advance_basin_sky(Arena.BASIN_DAY_SECONDS*0.5)
	_expect(_arena._atmosphere.sky == indoor_sky and _arena._key_light.basis.is_equal_approx(indoor_basis)
		and is_equal_approx(_arena._key_light.light_energy,0.72), "day cycle altered the indoor rig")
	_arena.set_outdoor_view(true)
	if clock_only:
		if _failures == 0:
			print("CRACKSHOT BASIN SKY CLOCK PASS")
		quit(0 if _failures == 0 else 1)
		return

	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT)) != OK:
		_expect(false,"could not create the render artifact directory")
		quit(1)
		return
	var camera := Camera3D.new()
	camera.fov = 83.0
	camera.cull_mask = 0
	root.add_child(camera)
	camera.look_at(Vector3(0.0,0.34,-1.0))
	camera.make_current()

	var morning := await _capture("01-dawn",0.265,0.22)
	var noon := await _capture("02-midday",0.52,0.22)
	var moved := await _capture("03-midday-wind",0.52,0.25)
	var dusk := await _capture("04-dusk",0.749,0.22)
	var night := await _capture("05-midnight",0.0,0.22)
	var seam_a := await _capture("",0.9999,0.9999)
	var seam_b := await _capture("",0.0001,0.0001)
	for im: Image in [morning,noon,moved,dusk,night,seam_a,seam_b]:
		_expect(im!=null and not im.is_empty(),"empty sky render")
	if _failures == 0:
		var day_luminance := _luma(noon)
		var night_luminance := _luma(night)
		var color_change := _delta(morning,dusk,0.15,0.67)
		var wind_change := _delta(noon,moved,0.10,0.56)
		var horizon_change := _delta(noon,moved,0.81,0.98)
		var midnight_change := _delta(seam_a,seam_b,0.04,0.97)
		print("BASIN SKY: day/night mean luma %.4f/%.4f; dawn/dusk %.4f; cloud drift %.4f, stable landward sky %.4f; midnight boundary %.4f" %
			[day_luminance,night_luminance,color_change,wind_change,horizon_change,midnight_change])
		_expect(day_luminance>night_luminance+0.12,"day and night were not distinct")
		_expect(color_change>0.012,"dawn and dusk did not change gently to distinct palettes")
		_expect(wind_change>0.004 and horizon_change<0.004,"wind did not move clouds independently of the horizon")
		_expect(midnight_change<0.009,"a discontinuity appeared across the midnight wrap")
	# Same-camera visible comparison at sub-IBL intervals. This bypasses
	# capture uniform writes to test the actual production render clock.
	camera.look_at(Vector3(0.28,0.44,-1.0))
	camera.fov = 28.0
	_arena._basin_clock = Arena.BASIN_DAY_SECONDS*0.22
	_arena._basin_clock_tick = 0.0
	_arena._sync_basin_sky()
	var motion_start := await _read_frame()
	_arena._advance_basin_sky(0.06)
	var motion_one := await _read_frame()
	_arena._advance_basin_sky(0.06)
	var motion_two := await _read_frame()
	var advance_one := _delta(motion_start,motion_one,0.1,.87)
	var advance_two := _delta(motion_one,motion_two,0.1,.87)
	var advance_both := _delta(motion_start,motion_two,0.1,.87)
	print("BASIN SKY SUBSTEP: %.6f, %.6f, combined %.6f" % [advance_one,advance_two,advance_both])
	_expect(advance_one>0.00003 and advance_two>0.00003 and advance_both>maxf(advance_one,advance_two),
		"visible cloud motion must advance monotonically before any material/radiance write")
	_arena._sync_basin_sky()

	# The reported clip was zoomed into the orange satellite, not the ringed primary.
	camera.look_at(Vector3(-0.63,0.41,-0.70))
	camera.fov = 18.0
	var satellite := await _capture("06-satellite-zoom",0.0,0.07)
	var center := satellite.get_size()/2
	var offset := roundi(satellite.get_height()*.073)
	var left := satellite.get_pixel(center.x-offset,center.y)
	var right := satellite.get_pixel(center.x+offset,center.y)
	var off_body := satellite.get_pixel(center.x-offset*2,center.y)
	print("BASIN SKY SPHERE: dark/lit difference %.4f, warm-body/sky %.4f" % [
		absf(left.get_luminance()-right.get_luminance()),maxf(left.r,right.r)-off_body.r])
	_expect(absf(left.get_luminance()-right.get_luminance())>.055 and maxf(left.r,right.r)-off_body.r>.18,
		"orange satellite needs clear side-to-side volume, and an opaque silhouette")
	if _failures == 0:
		print("CRACKSHOT BASIN SKY CYCLE PASS")
	quit(0 if _failures == 0 else 1)

func _capture(label: String, hour: float, cloud: float) -> Image:
	_sky_material.set_shader_parameter(&"cycle_phase",hour)
	_sky_material.set_shader_parameter(&"cloud_phase",cloud)
	var result := await _read_frame()
	if result!=null and not result.is_empty() and not label.is_empty():
		_expect(result.save_png(OUT+"/"+label+".png")==OK,"could not save "+label)
	return result

func _read_frame() -> Image:
	for i in range(4):
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _delta(a: Image,b: Image,from_y: float,to_y: float) -> float:
	var total := 0.0
	var count := 0
	for y in range(roundi(a.get_height()*from_y),roundi(a.get_height()*to_y),4):
		for x in range(8,a.get_width()-8,5):
			var p := a.get_pixel(x,y)
			var q := b.get_pixel(x,y)
			total += (absf(p.r-q.r)+absf(p.g-q.g)+absf(p.b-q.b))/3.0
			count += 1
	return total/maxi(1,count)

func _luma(a: Image) -> float:
	var total := 0.0
	var count := 0
	for y in range(8,roundi(a.get_height()*.62),4):
		for x in range(8,a.get_width()-8,5):
			total += a.get_pixel(x,y).get_luminance()
			count += 1
	return total/maxi(1,count)
