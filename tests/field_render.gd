extends SceneTree
## Non-headless Compatibility renderer check. These are actual in-engine frames,
## not golden images; CI checks that the scene draws and uploads them for review.
const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const Bore := preload("res://scripts/frontier_tunnels.gd")
const Fauna := preload("res://scripts/basin_fauna_actor.gd")
const Guard := preload("res://scripts/enemy.gd")
const PlayerRig := preload("res://scripts/player.gd")
const Moves := preload("res://scripts/finishers.gd")
const Arsenal := preload("res://scripts/arsenal.gd")
const BIKE := preload("res://scripts/motorcycle_presentation.gd")
const PlaytestStream := preload("res://scripts/playtest_stream.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _capture(camera: Camera3D, at: Vector3, target: Vector3, fixture: String) -> void:
	print("FIELD RENDER capture starting: ",fixture)
	camera.global_position = at
	camera.look_at(target)
	for i in 5:
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame == null or frame.is_empty():
		failures += 1
		printerr("FIELD RENDER FAIL: missing ",fixture," frame")
		return
	var shades := {}
	for y in range(8,frame.get_height()-8,9):
		for x in range(8,frame.get_width()-8,11):
			var c := frame.get_pixel(x,y)
			shades[Vector3i(int(c.r*32.0),int(c.g*32.0),int(c.b*32.0))] = true
	if shades.size() < 35:
		failures += 1
		printerr("FIELD RENDER FAIL: flat or missing surfaces in ",fixture," (",shades.size(),")")
	if frame.save_png("build/field-render/"+fixture+".png") != OK:
		failures += 1
		printerr("FIELD RENDER FAIL: could not save ",fixture)
	else:
		print("FIELD RENDER capture saved: ",fixture)

func _check_rendered_bookmark(player: CharacterBody3D) -> void:
	# Unlike the full game, this isolated render fixture has no input setup.
	for action: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var stream := PlaytestStream.new()
	stream.spool_directory = "user://field-render-bookmark-"+str(OS.get_process_id())
	root.add_child(stream)
	stream.set_process(false)
	# Local only. Exercise the actual viewport readback without ever
	# transmitting a frame or touching an existing playtest queue.
	stream.configure(true,"","")
	var accepted := stream.mark_important(player,"render fixture",13000,60,root)
	var exact: bool = stream._frames.size()==1 and stream._frames[0].ms==13000 and stream._frames[0].marked
	if not accepted or not exact:
		failures+=1
		printerr("FIELD RENDER FAIL: bookmark did not save the rendered game view")
	stream._report.set_enabled(false)
	stream.free()


func _capture_north_apron(camera: Camera3D,world: Node3D) -> void:
	var at := Vector3(758.29,17.27,-192.04)
	var yaw := deg_to_rad(105.6)
	var target := at+Vector3(-sin(yaw),-.055,-cos(yaw))*240.0
	camera.fov = 66.0
	for _i in 10:
		world.update_view(at,false)
	var aprons: Array[MeshInstance3D] = []
	for tile: Node3D in world.chunks.values():
		var apron := tile.get_node_or_null("NorthCliffApron") as MeshInstance3D
		if is_instance_valid(apron) and not apron.is_queued_for_deletion():
			aprons.append(apron)
			apron.hide()
	if aprons.is_empty():
		failures+=1
		printerr("FIELD RENDER FAIL: no north aprons at the comparison camera")
		return
	await _capture(camera,at,target,"15-north-boundary-before")
	var before := root.get_texture().get_image()
	for apron: MeshInstance3D in aprons:
		if not is_instance_valid(apron) or apron.is_queued_for_deletion():
			failures+=1
			printerr("FIELD RENDER FAIL: north geometry was unloaded mid-comparison")
			return
		apron.show()
	await _capture(camera,at,target,"16-north-boundary-after")
	var after := root.get_texture().get_image()
	var fills := 0
	if before!=null and after!=null and before.get_size()==after.get_size():
		for y in range(roundi(after.get_height()*.49),after.get_height()-6,5):
			for x in range(8,after.get_width()-8,5):
				var a := before.get_pixel(x,y)
				var b := after.get_pixel(x,y)
				fills+=int(absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>.09)
	if fills<20:
		failures+=1
		printerr("FIELD RENDER FAIL: north apron is not visible from the marked yaw")
	else:
		print("NORTH APRON changed samples ",fills)


func _capture_ring_shadow() -> void:
	# Use the production shader and texture in an isolated sky camera so
	# terrain streaming, actor movement and reflections cannot skew the A/B.
	# A/B only the atmospheric ring shadow, using the same phase,
	# cloud deck and production shader on both sides of the comparison.
	const BasinSky := preload("res://shaders/basin_sky.gdshader")
	const Clouds := preload("res://art/basin_cloud_projection.png")
	var material := ShaderMaterial.new()
	material.shader = BasinSky
	# Isolate the shadow at the original authored reference bearing.
	# The dedicated sky-cycle suite independently checks moving planets.
	material.set_shader_parameter(&"planetary_motion",0.0)
	material.set_shader_parameter(&"ring_body_shadow",0.0)
	material.set_shader_parameter(&"cloud_projection",Clouds)
	var sky := Sky.new()
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.sky_material = material
	var atmosphere := Environment.new()
	atmosphere.background_mode = Environment.BG_SKY
	atmosphere.sky = sky
	var camera := Camera3D.new()
	camera.environment = atmosphere
	camera.cull_mask = 0
	camera.fov = 49.0
	root.add_child(camera)
	camera.make_current()
	var center := Vector3(.40,.37,-.82).normalized()
	await _capture(camera,Vector3.ZERO,center,"17-ringed-sky-before")
	var before := root.get_texture().get_image()
	material.set_shader_parameter(&"ring_body_shadow",1.0)
	await _capture(camera,Vector3.ZERO,center,"18-ringed-sky-after")
	var after := root.get_texture().get_image()
	if before==null or after==null or before.get_size()!=after.get_size():
		failures+=1
		printerr("FIELD RENDER FAIL: missing ring shadow image pair")
		camera.queue_free()
		return
	var shadow_pixels := 0
	var outliers := 0
	var view_rect := camera.get_viewport().get_visible_rect()
	var pixel_to_view := view_rect.size/Vector2(after.get_size())
	for y in range(2,after.get_height()-2,5):
		for x in range(2,after.get_width()-2,5):
			var a := before.get_pixel(x,y)
			var b := after.get_pixel(x,y)
			var delta := absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)
			if delta<=.030:
				continue
			var sample := view_rect.position+Vector2(x+.5,y+.5)*pixel_to_view
			var in_disc := camera.project_ray_normal(sample).dot(center)>sqrt(1.0-.148*.148)
			if in_disc and b.get_luminance()<a.get_luminance():
				shadow_pixels+=1
			else:
				outliers+=1
	if shadow_pixels<20 or outliers>3:
		failures+=1
		printerr("FIELD RENDER FAIL: ring shadow missing or affects unrelated pixels: ",shadow_pixels," / ",outliers)
	else:
		print("RING SHADOW changed planet samples ",shadow_pixels,"; outliers ",outliers)
	camera.queue_free()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/field-render"))
	var level := Arena.new()
	root.add_child(level)
	level.build()
	level.set_outdoor_view(true)
	var world: Node3D = level.open_world
	var camera := Camera3D.new()
	camera.fov = 66.0
	camera.far = 3800.0
	root.add_child(camera)
	camera.make_current()
	var arch: Vector2 = World.HUB_MAP+World.EROSION_LANDMARKS[0][0]
	var lookout: Vector2 = arch-Vector2(139,209)
	var ridge := 0.0
	for i in 12:
		ridge=maxf(ridge,world.height_at(lookout.lerp(arch,float(i)/12.0)))
	var survey: Vector3 = world._world(lookout,ridge+65.0)
	for i in 15:
		world.update_view(survey,false)
	await _capture(camera,survey,world._world(arch,world.height_at(arch)+65.0),"01-basin-lookout")
	# Same actual lithic bank at high magnification, without a new terrain
	# mesh, texture allocation, or camera-dependent gameplay coupling.
	camera.fov = 6.5
	await _capture(camera,survey,world._world(arch+Vector2(34.0,12.0),world.height_at(arch+Vector2(34.0,12.0))+6.0),
		"14-magnified-stone")
	camera.fov = 66.0
	var site: Vector2 = World.POIS[0][1]
	var city_view: Vector3 = world._world(site+Vector2(91.0,-238.0),world.height_at(site)+141.0)
	for i in 9:
		world.update_view(city_view,false)
	await _capture(camera,city_view,world._world(site,world.height_at(site)+31.0),"02-outpost")
	var run: Dictionary = world._tunnels[0]
	var lo: float = run.roof_first
	var distance := lerpf(lo,float(run.roof_last),.24)
	var entry: Vector2 = run.a+run.dir*distance
	var underground: Vector3 = world._world(entry,Bore.deck(run,distance)+1.6)
	for i in 10:
		world.update_view(underground,false)
	await _capture(camera,underground,world._world(entry+run.dir*40.0,Bore.deck(run,distance+40.0)+2.8),"03-transit-bore")
	# Keep the seam inside the close foreground, looking across the exact
	# natural-to-structure splice and through the actual cut toward the bore.
	var seam := -Bore.DECK_EXTENSION
	var approach := seam-7.0
	var shoulder: Vector2 = run.a+run.dir*approach+run.cross*2.55
	var traffic_view: Vector3 = world._world(shoulder,world._rendered_height(shoulder)+2.65)
	for i in 8:
		world.update_view(traffic_view,false)
	var aim_d := maxf(18.0,run.roof_first+5.0)
	var aiming_at: Vector2 = run.a+run.dir*aim_d
	await _capture(camera,traffic_view,world._world(aiming_at,Bore.deck(run,aim_d)+1.35),"07-bore-road-weld")
	# Isolate actors on existing terrain so the capture shows the real game meshes and shaders.
	var point: Vector2 = World.HUB_MAP + Vector2(82.0,247.0)
	var platform_y: float = world.height_at(point)
	for ix in [-16.0,0.0,16.0]:
		for iy in [-16.0,0.0,16.0]:
			platform_y = maxf(platform_y,world.height_at(point+Vector2(ix,iy)))
	var tape: Vector3 = world._world(point,platform_y+12.0)
	for i in 10:
		world.update_view(tape,false)
	var platform := MeshInstance3D.new()
	var deck := BoxMesh.new()
	deck.size = Vector3(11.5,.4,7.2)
	var matte := StandardMaterial3D.new()
	matte.albedo_color = Color("#564f44")
	deck.material = matte
	platform.mesh = deck
	platform.position = tape+Vector3(0,-.20,1.55)
	world.add_child(platform)
	var facing := Vector3(0,0,-1)
	for kind in 3:
		var actor := Fauna.new()
		actor.position = tape + Vector3(-3.4+kind*3.2,0.08,0)
		actor.configure(kind,actor.position,null)
		world.add_child(actor)
		actor.rotation.y = .46
		actor.set_physics_process(false)
		var guard := Guard.new()
		guard.exterior_creature = true
		guard.remnant_archetype = kind
		guard.set_meta(&"encounter_id","17001:%d"%kind)
		guard.position = tape + Vector3(-3.4+kind*3.2,0.08,2.85)
		world.add_child(guard)
		guard.rotation.y = .28
		guard.set_physics_process(false)
	await _capture(camera,tape+facing*12.2+Vector3.UP*3.2,tape+Vector3.UP*1.53,"04-fauna-and-remnants")
	var patch := World.HUB_MAP+Vector2(-251.0,233.0)
	var foot: Vector3 = world._world(patch,world.height_at(patch))
	for i in 12:
		world.update_view(foot,false)
	var next := patch + Vector2(-3.0,6.5)
	var low_view: Vector3 = foot+Vector3.UP*2.45
	var nearby: Vector3 = world._world(next,world._rendered_height(next)+.07)
	await _capture(camera,low_view,nearby,"05-basalt-and-grit")
	var clear_view := survey+Vector3.UP*276.0
	camera.fov = 49.0
	await _capture(camera,clear_view,clear_view+Vector3(0.40,0.37,-0.82)*500.0,"06-ringed-sky")
	var gate: Vector2 = site+Vector2(World.FORT_HALF,0)
	var gate_view: Vector3 = world._world(gate+Vector2(28.0,17.0),world.height_at(gate)+6.0)
	camera.fov=66.0
	for i in 12:
		world.update_view(gate_view,false)
	await _capture(camera,gate_view,world._world(gate,world.height_at(gate)+7.0),"08-gate-and-bastion")

	var lake: Vector2 = Vector2(World.BASINS[0].x,World.BASINS[0].y)
	var shore := lake+Vector2(-218.0,26.0)
	var shore_view: Vector3 = world._world(shore,maxf(world.height_at(shore)+9.0,10.0))
	for i in 10:
		world.update_view(shore_view,false)
	await _capture(camera,shore_view,world._world(lake+Vector2(-65.0,10.0),-.9),"11-mineral-lake")

	level.set_outdoor_view(false)
	var shooter := PlayerRig.new()
	root.add_child(shooter)
	shooter.set_process(false)
	shooter.set_physics_process(false)
	var eye: Vector3 = level.hall_room.to_global(Vector3(0,1.66,11.0))
	shooter.global_position=eye-Vector3.UP*1.66
	shooter.camera.make_current()
	var equipment := Arsenal.new()
	root.add_child(equipment)
	equipment.setup(shooter,shooter.camera)
	equipment.set_process(false)
	equipment.set_physics_process(false)
	equipment.select_weapon(0)
	equipment.tick_timers(.20)
	equipment._process(.19)
	var target_at: Vector3 = level.hall_room.to_global(Vector3(0,1.66,-23.0))
	await _capture(shooter.camera,eye,target_at,"09-shotgun-hold")
	equipment.inspect_weapon()
	equipment._process(.52)
	await _capture(shooter.camera,eye,target_at,"10-shotgun-inspect")
	equipment._cancel_inspect()
	shooter.global_basis = Basis.looking_at(target_at-eye)
	shooter._reset_view_samples()
	var dummy := Guard.new()
	dummy.position = shooter.global_position + Vector3.UP*.05 - shooter.global_basis.z*1.48
	dummy.active = false
	root.add_child(dummy)
	await physics_frame
	await physics_frame
	equipment._next_finisher=Moves.SIDEARM_STYLES.find(21)
	if equipment.melee_attack():
		equipment._melee_elapsed=Arsenal.MELEE_IMPACT-.01
		equipment.tick_timers(.02)
		equipment._process(.015)
		if dummy.enabled or equipment._effects.is_empty():
			failures+=1
			printerr("FIELD RENDER FAIL: finisher did not resolve contact")
		var frame_eye := shooter.camera.global_position
		await _capture(shooter.camera,frame_eye,frame_eye-shooter.camera.global_basis.z*10.0,"12-finisher-contact")
		_check_rendered_bookmark(shooter)
	else:
		failures+=1
		printerr("FIELD RENDER FAIL: did not stage the live finisher")
	level.set_outdoor_view(true)
	camera.make_current()
	var skyway: Node3D = world.base._racetrack
	skyway.ensure_targets()
	# Sample the actual new ring's inside lane, not the retired Skyway spline.
	var r:float=skyway.ROAD_INNER+3.5
	var angle:=TAU*4.0/128.0
	var look:=TAU*12.0/128.0
	var course_point:Vector3=skyway.to_global(Vector3(cos(angle)*r,skyway.TRACK_Y,sin(angle)*r))
	var course_ahead:Vector3=skyway.to_global(Vector3(cos(look)*r,skyway.TRACK_Y,sin(look)*r))
	var motorcycle := BIKE.new()
	root.add_child(motorcycle)
	motorcycle.global_position=course_point
	motorcycle.global_basis=Basis.looking_at((course_ahead-course_point)*Vector3(1,0,1))
	motorcycle.set_mounted(true,false)
	await _capture(camera,course_point+Vector3.UP*1.67,course_ahead+Vector3.UP*1.55,"13-skyway-motorcycle")
	# Arena streaming normally follows the player, not the fixture camera.
	# Freeze it for this A/B so both images use the same manually loaded tiles.
	level.set_physics_process(false)
	await _capture_north_apron(camera,world)
	await _capture_ring_shadow()
	if failures==0:
		print("CRACKSHOT FIELD RENDER PASS: native Compatibility captures of roads, gates, terrain and hands")
	quit(0 if failures==0 else 1)
