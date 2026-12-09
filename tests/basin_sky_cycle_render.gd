extends SceneTree
## Real Compatibility readbacks. Run without --headless (for CI: xvfb-run).
const Arena := preload("res://scripts/arena.gd")
const OCHRE_BEARING := Vector3(-.89,.39,-.27)
const FORMER_MOON_BEARING := Vector3(-.63,.41,-.70)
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
	_expect(is_equal_approx(float(_sky_material.get_shader_parameter(&"planetary_motion")),1.0),"production clock enables planetary travel")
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
	var coarse_atlas: Texture2D = _sky_material.get_shader_parameter(&"cloud_projection")
	var fine_atlas: Texture2D = _sky_material.get_shader_parameter(&"cloud_detail_projection")
	_expect(coarse_atlas!=null and fine_atlas!=null and fine_atlas.get_size()==coarse_atlas.get_size()*2.0,
		"fine optical atlas has twice the spatial resolution on both axes")
	if fine_atlas!=null:
		var packet := fine_atlas.get_image()
		_expect(packet!=null and packet.has_mipmaps(),"fine cloud detail is mipmapped")
		print("BASIN CLOUD ATLAS: ",fine_atlas.get_size()," / base ",coarse_atlas.get_size())
	# Same real sky, phase and camera. Isolate the nested cloud texture
	# without changing weather, celestial positions or the horizon.
	camera.fov=28.0
	camera.look_at(Vector3(.28,.44,-1.0))
	_sky_material.set_shader_parameter(&"cloud_detail_strength",0.0)
	var coarse_cloud := await _capture("02e-cloud-detail-off",.52,.22)
	_sky_material.set_shader_parameter(&"cloud_detail_strength",1.0)
	var fine_cloud := await _capture("02f-cloud-detail-on",.52,.22)
	_expect(coarse_cloud!=null and fine_cloud!=null and not coarse_cloud.is_empty() and not fine_cloud.is_empty(),"actual cloud detail captures")
	if coarse_cloud!=null and fine_cloud!=null and not coarse_cloud.is_empty() and not fine_cloud.is_empty():
		var cloud_difference := _delta(coarse_cloud,fine_cloud,.10,.90)
		print("BASIN CLOUD DETAIL witness: ",cloud_difference)
		_expect(cloud_difference>.00015,"visible nested cloud relief changes the rendered cloud field")
	camera.fov=83.0
	camera.look_at(Vector3(0.0,.34,-1.0))
	_arena.set_rain_overcast(1.0)
	_arena._sync_basin_sky()
	var overcast := await _capture("02b-midday-rain",0.52,0.22)
	_arena.set_rain_overcast(0.0)
	_arena._sync_basin_sky()
	var clear_again := await _capture("",0.52,0.22)
	_expect(overcast!=null and not overcast.is_empty() and clear_again!=null and not clear_again.is_empty(),"rain and clearing captures available")
	if overcast!=null and not overcast.is_empty() and clear_again!=null and not clear_again.is_empty() and noon!=null and not noon.is_empty():
		_expect(_delta(noon,overcast,.10,.62)>.025 and _luma(overcast)<_luma(noon),"rain substantially darkens the actual sky")
		_expect(_delta(noon,clear_again,.10,.62)<.002,"clearing restores the dry sky")
	# Look toward the actual storm silhouette, keeping the cloud phase
	# identical for the storm-on/off comparison.
	camera.look_at(Vector3(.13,.30,1.0))
	_arena.set_rain_overcast(1.0)
	_arena.set_radio_environment(false,false,0.0)
	_arena._sync_basin_sky()
	var storm_control:=await _capture("02c-storm-control",.52,.2238)
	_arena.set_radio_environment(false,true,0.0)
	_arena._sync_basin_sky()
	var storm_light:=await _capture("02d-thunderstruck",.52,.2238)
	var storm_peak:=0.0
	var storm_pixels:=0
	if storm_light!=null and storm_control!=null and not storm_light.is_empty() and not storm_control.is_empty():
		for y in range(0,storm_light.get_height(),2):
			for x in range(0,storm_light.get_width(),2):
				var difference:=storm_light.get_pixel(x,y).get_luminance()-storm_control.get_pixel(x,y).get_luminance()
				storm_peak=maxf(storm_peak,difference)
				storm_pixels+=int(difference>.025)
	print("BASIN STORM witness: peak ",storm_peak,"; lit pixels ",storm_pixels)
	_expect(storm_peak>.04 and storm_pixels>6,"song storm draws actual distant lightning over the rain deck")
	_arena.set_radio_environment(false,false,0.0)
	_arena._sync_basin_sky()
	var storm_off:=await _capture("",.52,.2238)
	_expect(storm_off!=null and not storm_off.is_empty() and _delta(storm_control,storm_off,.05,.95)<.002,"ordinary rain restores the same sky without the song lightning")
	_arena.set_rain_overcast(0.0)
	_arena._sync_basin_sky()
	camera.look_at(Vector3(0.0,0.34,-1.0))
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

	# Isolate each apparent path at a fixed time and cloud phase. Leave the
	# real production motion enabled for the earlier clock/seam captures.
	for entry: Array in [
		["ringed",Vector3(.40,.37,-.82),.265,42.0],
		["ochre",OCHRE_BEARING,.52,32.0],
		["verdant",Vector3(.24,.42,.87),.52,42.0]]:
		camera.look_at(entry[1])
		camera.fov=float(entry[3])
		_sky_material.set_shader_parameter(&"planetary_motion",0.0)
		var fixed := await _capture("",float(entry[2]),.07)
		_sky_material.set_shader_parameter(&"planetary_motion",1.0)
		var orbiting := await _capture("10-orbit-"+String(entry[0]),float(entry[2]),.07)
		var held := await _capture("",float(entry[2]),.07)
		var change := _delta(fixed,orbiting,.12,.88)
		print("BASIN PLANET MOTION ",entry[0],": ",change)
		_expect(change>.001,"apparent planet position changes: "+String(entry[0]))
		_expect(_delta(orbiting,held,.12,.88)<.002,"held clock preserves planet position: "+String(entry[0]))
	# Fixed-reference optics fixtures deliberately isolate the original
	# surface-detail effect at the archived camera bearings.
	_sky_material.set_shader_parameter(&"planetary_motion",0.0)
	# Compare the new planet against the same sky sector without changing
	# the original sky/cycle or the other companion render tests.
	camera.look_at(Vector3(.24,.42,.87))
	camera.fov=32.0
	var verdant := await _capture("",0.52,0.07)
	_sky_material.set_shader_parameter(&"verdant_planet_visibility",0.0)
	var empty_sector := await _capture("",0.52,0.07)
	_sky_material.set_shader_parameter(&"verdant_planet_visibility",1.0)
	_expect(_delta(verdant,empty_sector,.25,.75)>.005,"green planet adds a distinct disk in its fixed sky sector")

	# The former local moon and the new ochre planet are separate sky sectors.
	camera.fov = 18.0
	camera.look_at(FORMER_MOON_BEARING)
	var former_moon := await _capture("06-former-moon-sector",0.0,0.07)
	var old_center := former_moon.get_size()/2
	var old_offset := roundi(former_moon.get_height()*.15)
	var old_center_color := former_moon.get_pixelv(old_center)
	var old_edge_color := former_moon.get_pixelv(old_center+Vector2i(old_offset,0))
	_expect(absf(old_center_color.r-old_edge_color.r)<.08,
		"former local moon position remains open sky without an opaque disk")
	camera.look_at(OCHRE_BEARING)
	var ochre := await _capture("06-ochre-companion",0.0,0.07)
	_sky_material.set_shader_parameter(&"ochre_planet_visibility",0.0)
	var without_ochre := await _capture("",0.0,0.07)
	_sky_material.set_shader_parameter(&"ochre_planet_visibility",1.0)
	var ochre_contrast := _delta(ochre,without_ochre,.25,.75)
	_expect(ochre_contrast>.005,"ochre title companion adds a distinct disk on its own bearing")
	_sky_material.set_shader_parameter(&"rain_overcast",1.0)
	var clouded_ochre := await _capture("",0.0,0.07)
	_sky_material.set_shader_parameter(&"ochre_planet_visibility",0.0)
	var clouded_empty := await _capture("",0.0,0.07)
	_sky_material.set_shader_parameter(&"ochre_planet_visibility",1.0)
	_sky_material.set_shader_parameter(&"rain_overcast",0.0)
	_expect(_delta(clouded_ochre,clouded_empty,.25,.75)<ochre_contrast*.15,
		"the new companion stays behind the existing overcast deck")
	var center := ochre.get_size()/2
	var offset := roundi(ochre.get_height()*.10)
	var left := ochre.get_pixel(center.x-offset,center.y)
	var right := ochre.get_pixel(center.x+offset,center.y)
	var off_body := without_ochre.get_pixelv(center)
	print("BASIN SKY SPHERE: dark/lit difference %.4f, warm-body/sky %.4f" % [
		absf(left.get_luminance()-right.get_luminance()),maxf(left.r,right.r)-off_body.r])
	_expect(absf(left.get_luminance()-right.get_luminance())>.055 and maxf(left.r,right.r)-off_body.r>.18,
		"ochre planet needs side-to-side volume and an opaque silhouette")
	var detail_atlas: Texture2D = _sky_material.get_shader_parameter(&"planet_detail")
	_expect(detail_atlas!=null and detail_atlas.get_size()==Vector2(1024,512) and detail_atlas.get_image().has_mipmaps(),
		"both packed planetary optical fields require a single mipmapped texture")
	# The report was produced on the ground at this pose with binoculars;
	# only yaw/pitch/FOV affect the sky, whose body is infinitely distant.
	camera.global_position = Vector3(-26.65,89.53,-5357.39)
	camera.look_at(camera.global_position+OCHRE_BEARING)
	camera.fov = 8.5
	var ochre_edit := await _compare_body("07-ochre-planet",0.0,.07)
	camera.look_at(camera.global_position+Vector3(0.40,0.37,-0.82))
	camera.fov = 32.0
	var giant_edit := await _compare_body("08-ringed-giant",0.52,.07)
	camera.look_at(camera.global_position+Vector3(.24,.42,.87))
	camera.fov=32.0
	var green_edit := await _compare_body("09-verdant-world",.52,.07)
	_expect(green_edit.x>.009,"optics resolve distinct green-world surface and weather detail")
	_expect(green_edit.y<.0035,"green-world detail stays inside its sky sector")
	_expect(ochre_edit.x>.009 and giant_edit.x>.009,"optics must resolve authored surface detail on both planets")
	_expect(ochre_edit.y<.0025 and giant_edit.y<.0025,"planet textures must not change unrelated sky/clouds")
	_sky_material.set_shader_parameter(&"planetary_motion",1.0)
	if _failures == 0:
		print("CRACKSHOT BASIN SKY CYCLE PASS")
	quit(0 if _failures == 0 else 1)

func _compare_body(label: String,hour: float,cloud: float) -> Vector2:
	_sky_material.set_shader_parameter(&"planet_detail_strength",0.0)
	var before := await _capture(label+"-before",hour,cloud)
	_sky_material.set_shader_parameter(&"planet_detail_strength",1.0)
	var after := await _capture(label+"-after",hour,cloud)
	if before==null or after==null or before.is_empty() or after.is_empty():
		return Vector2.ZERO
	var changed := 0.0
	var samples := 0
	var margin := 0.0
	var outside := 0
	var size := before.get_size()
	var half := Vector2(size)*.5
	for y in range(5,size.y-5,3):
		for x in range(5,size.x-5,3):
			var uv := (Vector2(x,y)-half)/maxf(1.,half.y)
			var a := before.get_pixel(x,y)
			var b := after.get_pixel(x,y)
			var difference := (absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b))/3.
			if uv.length()<.43:
				changed += difference
				samples += 1
			elif absf(uv.x)>maxf(1.1,float(size.x)*.79/size.y):
				margin += difference
				outside += 1
	var score := Vector2(changed/maxi(1,samples), margin/maxi(1,outside))
	print("BASIN PLANET DETAIL ",label,": body ",score.x,", sky margins ",score.y)
	return score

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
