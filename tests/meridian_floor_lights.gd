extends SceneTree
const Arena := preload("res://scripts/arena.gd")
const Base := preload("res://scripts/meridian_base.gd")
const Track := preload("res://scripts/meridian_racetrack.gd")
const Book := preload("res://scripts/surface_catalog.gd")
const OUTPUT := "res://build/meridian-floor-lights/"
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _need(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		printerr("CRACKSHOT MERIDIAN FLOOR LIGHTS FAIL: ",label)

func _frame() -> Image:
	for i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _run() -> void:
	var render := DisplayServer.get_name()!="headless"
	if render:
		root.size=Vector2i(960,540)
		_need(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))==OK,"capture directory")
	var arena := Arena.new()
	arena.sky_cycle_enabled = true
	root.add_child(arena)
	arena.build()
	arena.set_process(false)
	arena.set_physics_process(false)
	arena.set_outdoor_view(false,true)
	var base: Node3D=arena.open_world.base
	base.set_physics_process(false)
	for data: Array in [["floor_guide_cyan",6],["floor_guide_amber",2],["floor_guide_lip",16]]:
		var g := base.get_node_or_null("Station_"+String(data[0])) as MultiMeshInstance3D
		var lip: bool = data[0]=="floor_guide_lip"
		var expected_height := Base.FLOOR_GUIDE_LIP_Y if lip else Base.FLOOR_GUIDE_LENS_Y+.005
		_need(g!=null and g.multimesh.instance_count==int(data[1]),"all guide segments are present: "+String(data[0]))
		if g!=null:
			var placements: Array = g.get_meta(&"floor_guide_placements")
			_need(placements.size()==int(data[1]),"authored placements match the instance count")
			for i in placements.size():
				var t: Transform3D = placements[i]
				if render:
					_need(t.is_equal_approx(g.multimesh.get_instance_transform(i)),"render transform matches its authored channel")
				_need(is_equal_approx(t.origin.y+t.basis.y.length()*.5,expected_height),"surface heights keep the lens behind the rim")
	_need(Base.FLOOR_GUIDE_LIP_Y-(Base.FLOOR_GUIDE_LENS_Y+.005)>.015,"actual lens surface sits 2 cm below lips")
	var training_coats := {}
	for slot: String in ["floor","floor_alt","concrete","foundation","rail","slate","shell","dark","training_bismuth","training_copper","training_gold"]:
		var wall: ShaderMaterial=arena.mats[slot]
		_need(wall.get_shader_parameter(&"station_shared_steel_id")==Book.id(&"meridian_steel")
			and wall.get_shader_parameter(&"station_training_steel")==true, "training architecture shares the Atrium steel and finishes")
		training_coats[wall.get_shader_parameter(&"station_steel_coating")]=true
	_need(training_coats.size()==7 and arena.mats["lum"] is StandardMaterial3D,"steel finishes reach training structure but not signage")
	var floor_amber: StandardMaterial3D=base._materials[&"floor_guide_amber"]
	var floor_blue: StandardMaterial3D=base._materials[&"floor_guide_cyan"]
	var warm_room: StandardMaterial3D=arena.mats["lum"]
	var hazard_room: StandardMaterial3D=arena.mats["orange"]
	_need(is_zero_approx(floor_amber.emission_energy_multiplier) and floor_blue.emission_energy_multiplier>.6
		and is_zero_approx(hazard_room.emission_energy_multiplier),
		"amber channels are off during the day; orange hazards still carry paint")
	var drawn_treatments := {}
	for group: Node in base.get_children():
		var mat: Material
		if group is MultiMeshInstance3D and group.multimesh!=null:
			mat=group.multimesh.mesh.surface_get_material(0)
		elif group is MeshInstance3D and group.mesh!=null:
			mat=group.material_override if group.material_override!=null else group.mesh.surface_get_material(0)
		if mat is ShaderMaterial and mat.get_shader_parameter(&"station_steel_coating")!=null:
			drawn_treatments[mat.get_shader_parameter(&"station_steel_coating")]=true
	# The replacement quarters draw their finishes as material surfaces
	# of a nested batch rather than as standing bench groups.
	var furniture := base.get_node("MeridianQuarters/FurnishingGeometry") as MeshInstance3D
	for surface in furniture.mesh.get_surface_count():
		var coat: Material = furniture.mesh.surface_get_material(surface)
		if coat is ShaderMaterial and coat.get_shader_parameter(&"station_steel_coating")!=null:
			drawn_treatments[coat.get_shader_parameter(&"station_steel_coating")]=true
	for idx in 6:
		var key: StringName=[&"atrium_adamantine",&"atrium_brass",&"atrium_cobalt",&"atrium_palladium",&"atrium_bismuth",&"atrium_carbon"][idx]
		var treatment: ShaderMaterial=base._materials[key]
		_need(treatment.get_shader_parameter(&"station_steel_coating")==idx+1
			and treatment.get_shader_parameter(&"station_shared_steel_id")==Book.id(&"meridian_steel")
			and drawn_treatments.has(idx+1), "actual hub renders every distinct coating on the shared steel")
	arena.set_outdoor_view(false,false)
	arena._basin_clock=(1.0-Arena.BASIN_INITIAL_PHASE)*Arena.BASIN_DAY_SECONDS
	arena._sync_basin_sky()
	_need(floor_amber.emission_energy_multiplier>.7 and floor_blue.emission.is_equal_approx(Color("#ffad62"))
		and is_equal_approx(floor_blue.emission_energy_multiplier,.34)
		and warm_room.emission.r>warm_room.emission.b and hazard_room.emission_energy_multiplier>.30,
		"training fixtures and both floor guide channels warm at midnight")
	for room: Node3D in [arena.hall_room,arena.foundry_room,arena.tutorial_room,arena.stealth_room]:
		var count:=0
		for lamp: Node in room.get_children():
			if lamp is OmniLight3D and lamp.light_color.r>lamp.light_color.b:
				count+=1
		_need(count>0,"actual training lamps warm in "+String(room.name))
	arena.set_outdoor_view(false,true)
	arena._basin_clock=fposmod(.5-Arena.BASIN_INITIAL_PHASE,1.0)*Arena.BASIN_DAY_SECONDS
	arena._sync_basin_sky()
	await physics_frame
	await physics_frame
	var space := base.get_world_3d().direct_space_state
	# Pass each strip and their crossings without a new obstacle or dent.
	for pt: Vector2 in [Vector2(4.44,-4.60),Vector2(4.44,0),Vector2(-4.44,12),Vector2(12,4.60),Vector2(0,0)]:
		var center: Vector3=base.to_global(Vector3(pt.x,9.0,pt.y))
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(center+Vector3.UP,center-Vector3.UP,1))
		_need(not hit.is_empty() and hit.collider.name=="HoverStationCollision"
			and absf(hit.position.y-center.y)<.006,"deck collision unchanged across channels")
	for slot: StringName in [&"oxide",&"atrium_gold_trim",&"cladding"]:
		var mat: ShaderMaterial=base._materials[slot]
		var tint: Color=mat.get_shader_parameter(&"station_treatment_tint")
		_need(tint.a>.60 and mat.get_shader_parameter(&"station_shared_steel_id")==Book.id(&"meridian_steel"),"colored treatment uses the single shared alloy")
	var skyway: Node3D = base.get_node("MeridianSkyway")
	var mat := skyway._lift.get_node("CarriageMat") as MeshInstance3D
	var plate := mat.material_override as ShaderMaterial
	var strip := skyway._cabin_floor_strip as ShaderMaterial
	for phase: float in [0.0,.25,.5,.75,1.0,0.0]:
		skyway.set_cabin_night(phase)
		_need(is_zero_approx(float(plate.get_shader_parameter(&"powered_strip"))),"whole elevator floor stays non-powered at every phase")
		_need(is_equal_approx(float(strip.get_shader_parameter(&"strip_gain")),lerpf(Track.FLOOR_STRIP_DAY_GAIN,Track.FLOOR_STRIP_NIGHT_GAIN,smoothstep(0.0,1.0,phase))),"both floor guide lenses stay attenuated")
		_need(is_equal_approx(float(skyway._cabin_side_finish.get_shader_parameter(&"strip_gain")),1.0),"side lights stay independent of dimmed floor")
	for suffix: String in ["Left","Right"]:
		var guide := skyway._lift.get_node("FloorGlow"+suffix) as MeshInstance3D
		_need(guide.material_override==strip and (guide.mesh as BoxMesh).size.x<=.131,"only the two narrow floor strips receive powered shading")
	for finish: ShaderMaterial in base._atrium_steel_materials:
		_need(is_equal_approx(float(finish.get_shader_parameter(&"station_boundary_blend")),.30),"atrium finishes share the same narrow spatial blend")
		_need(finish.shader.code.contains("station_weight*(reflected") and finish.shader.code.contains("mix(underlying_albedo,ALBEDO,station_weight)"),"material and reflection both fade across the room boundary")
	if render and failed==0:
		var camera:=Camera3D.new()
		camera.fov=60
		camera.far=2400
		root.add_child(camera)
		camera.make_current()
		camera.position=base.to_global(Vector3(4.15,9.29,-4.16))
		camera.look_at(base.to_global(Vector3(4.47,9.013,-5.18)))
		var day := await _frame()
		arena._basin_clock=(1.0-Arena.BASIN_INITIAL_PHASE)*Arena.BASIN_DAY_SECONDS
		arena._sync_basin_sky()
		var night := await _frame()
		_need(day!=null and night!=null and day.get_size()==Vector2i(960,540) and night.get_size()==Vector2i(960,540),"actual day and night floor frames")
		_need(day.save_png(OUTPUT+"01-day-floor.png")==OK and night.save_png(OUTPUT+"02-night-floor.png")==OK,"save floor photos")
		arena._basin_clock=fposmod(.5-Arena.BASIN_INITIAL_PHASE,1.0)*Arena.BASIN_DAY_SECONDS
		arena._sync_basin_sky()
		camera.position=base.to_global(Vector3(10.0,11.7,-8.5))
		camera.look_at(base.to_global(Vector3(8.4,12.3,16.0)))
		var colors := await _frame()
		_need(colors!=null and colors.save_png(OUTPUT+"03-colored-steel.png")==OK,"save actual colored metal frame")
		arena.set_outdoor_view(false,false)
		var pressure: Node3D = arena.hall_room
		camera.position=pressure.to_global(Vector3(0,2.3,11.5))
		camera.look_at(pressure.to_global(Vector3(0,3.6,-24.0)))
		var hall_day := await _frame()
		arena._basin_clock=(1.0-Arena.BASIN_INITIAL_PHASE)*Arena.BASIN_DAY_SECONDS
		arena._sync_basin_sky()
		var hall_night := await _frame()
		_need(hall_day!=null and hall_night!=null and hall_day.save_png(OUTPUT+"04-steel-training-day.png")==OK
			and hall_night.save_png(OUTPUT+"05-steel-training-night.png")==OK,"visible steel teaching room in both actual modes")
		# Capture the actual dimmed cabin floor in both phases, with no weapon
		# or HUD in the frame and the existing floor dimensions unchanged.
		camera.position=skyway._lift.to_global(Vector3(0,1.60,.65))
		camera.look_at(skyway._lift.to_global(Vector3(0,.025,-.65)))
		skyway.set_cabin_night(0.0)
		var cabin_day := await _frame()
		skyway.set_cabin_night(1.0)
		var cabin_night := await _frame()
		_need(cabin_day!=null and cabin_night!=null and cabin_day.save_png(OUTPUT+"06-cabin-floor-day.png")==OK and cabin_night.save_png(OUTPUT+"07-cabin-floor-night.png")==OK,"actual cabin floor captures use both lighting phases")
		camera.free()
	arena.free()
	if failed==0:
		print("CRACKSHOT MERIDIAN FLOOR LIGHTS PASS ("+("Compatibility" if render else "headless")+")")
	quit(int(failed>0))
