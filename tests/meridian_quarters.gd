extends SceneTree
const RAMP_BASE := preload("res://scripts/meridian_base.gd")

const Game := preload("res://main.tscn")
const Stream := preload("res://scripts/playtest_stream.gd")
const Base := preload("res://scripts/meridian_base.gd")
const Q := preload("res://scripts/meridian_quarters.gd")
const Bike := preload("res://scripts/motorcycle_presentation.gd")
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, detail: String) -> void:
	if not ok:
		printerr("MERIDIAN QUARTERS FAIL: ",detail)
		failed += 1

func ray(base: Node3D,start: Vector3,end: Vector3) -> Dictionary:
	return base.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(base.to_global(start),base.to_global(end),1))

func distinct_geometry(issued: Mesh,super_mesh: Mesh) -> bool:
	if issued.get_surface_count()!=super_mesh.get_surface_count():
		return true
	for surface in issued.get_surface_count():
		if issued.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]!=super_mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			return true
	return false

func bike_bounds(bike: Node3D,coordinate_space: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for part: MeshInstance3D in bike.find_children("*","MeshInstance3D",true,false):
		var local_bounds := coordinate_space.global_transform.affine_inverse()*part.global_transform*part.get_aabb()
		result = local_bounds if first else result.merge(local_bounds)
		first = false
	return result

func _run() -> void:
	var base:=Base.new()
	base.position=Vector3(19,3,-17)
	base.rotation.y=PI
	root.add_child(base)
	base.build(Callable())
	await physics_frame
	await physics_frame
	var rooms: Node3D = base.get_node("MeridianQuarters")
	check(base.find_children("*AtriumFittedSeating*","MeshInstance3D",false,false).is_empty(),
		"remove repeated seating meshes")
	check(rooms.has_node("CrewBunk") and rooms.has_node("Armory") and rooms.has_node("GearDisplay"),
		"charging pod, armory and gear are distinct visible furnishing groups")
	var silhouette := rooms.get_node("FurnishingGeometry") as MeshInstance3D
	check(silhouette.mesh.get_surface_count()<=8,"unchanging static furniture batches into eight or fewer draws")
	check(rooms._slots.size()==10 and not is_instance_valid(rooms._bike),"new game has no displayed rewards")
	for record: Dictionary in rooms._slots.values():
		check(not record.display.visible,"unearned gear is absent")
	check(ray(base,Vector3(0,10,6),Vector3(0,10,19)).is_empty(),"north ramp entry remains open")
	check(ray(base,Vector3(-24,10,5),Vector3(24,10,5)).is_empty(),"cross hall remains open")
	check(ray(base,Vector3(14,10,-17),Vector3(14,10,-9)).get("collider")!=rooms._rack,
		"lift approach is untouched")
	check(ray(base,Vector3(Q.BED_X,10,Q.WALL_Z),Vector3(Q.BED_X,9.1,Q.WALL_Z)).get("collider")==rooms._rack and
		ray(base,Vector3(Q.ARMORY_X,10,Q.ARMORY_Z-1.1),Vector3(Q.ARMORY_X,10,Q.ARMORY_Z+.5)).get("collider")==rooms._rack,
		"charging pod and armory match their fitted physical footprint")
	var pod := Vector3(Q.BED_X,Q.DECK_Y,Q.WALL_Z)
	var canopy := ray(base,pod+Vector3(0,2.45,.90),pod+Vector3(0,1.70,.90))
	check(canopy.get("collider")==rooms._rack and absf(base.to_local(canopy.position).y-(Q.DECK_Y+2.15))<.06,
		"raised translucent canopy has a fitted physical roof")
	check(ray(base,pod+Vector3(0,1.55,-2.0),pod+Vector3(0,1.55,.74)).is_empty(),
		"foot opening and reclining camera remain clear inside the pod")
	check(rooms.can_rest(base.to_global(pod+Vector3(0,0,-2.2)))
		and not rooms.can_rest(base.to_global(pod+Vector3(0,0,2.0))),
		"charging pod preserves the same reachable rest trigger, not through the head shell")
	var survey := rooms.get_node("BasinSurveyTable") as Node3D
	var survey_spot := Q.SURVEY_TABLE
	check(survey.position.is_equal_approx(survey_spot) and survey.find_children("*","Label3D",true,false).is_empty(),
		"survey furnishing fills only the marked window bay without more signage")
	check(ray(base,survey_spot+Vector3(0,1.32,0),survey_spot+Vector3(0,.80,0)).get("collider")==rooms._rack,
		"the visible survey table cannot be walked through")
	for x: float in [survey_spot.x-2.44,survey_spot.x+2.44]:
		check(ray(base,Vector3(x,9.95,-18.40),Vector3(x,9.95,-4.8)).is_empty(),
			"real travel around both sides of the survey table remains available")
	var mark := Vector3(-13.24,10.65,-3.532)
	var sight := (Vector3(-.324,0,-.946)).normalized()
	var line := mark+Vector3.DOWN*.61+sight*13.45
	check(ray(base,mark,line).get("collider")==rooms._rack,
		"the marked viewing direction actually reaches the new fixture")
	var armory := rooms.get_node("Armory") as Node3D
	check(armory.position.z>19.3,"armory sits against the Atrium wall, not on the walking path")
	for zone: String in ["Armory","GearDisplay","MotorcycleBerth"]:
		check(rooms.get_node(zone).find_children("*","Label3D",true,false).is_empty(),
			"%s contains no display lettering"%zone)
	check(armory.find_children("*", "MeshInstance3D",true,false).size()==8,
		"armory contains exactly four issued and four Super meshes")
	for slot in 4:
		var issued := armory.get_node("WeaponBay%d/IssuedModel%d"%[slot,slot]) as MeshInstance3D
		var super_model := armory.get_node("SuperBay%d/SuperModel%d"%[slot,slot]) as MeshInstance3D
		for display in [issued,super_model]:
			var bounds: AABB = display.transform * display.mesh.get_aabb()
			check(display.mesh.get_surface_count()>=3 and bounds.size.x>.30 and display.visibility_range_end<50.0,
				"%s is genuine, baked and distance bounded"%display.name)
			check(bounds.position.y>=-.35 and bounds.end.y<=.35 and bounds.end.z<-.07
				and bounds.position.x>=-.72 and bounds.end.x<=.72,
				"%s is framed within its row and wholly in front of its inset: %s"%[display.name,bounds])
		check(distinct_geometry(issued.mesh,super_model.mesh),
			"Super %d is geometrically distinct from its issued variant"%slot)
		var issued_low := (issued.transform * issued.mesh.get_aabb()).position.y
		check(ray(base,Vector3(Q.ARMORY_X,10.53,12.35),
			Vector3(Q.ARMORY_X+(float(slot)-1.5)*1.54,Q.ARMORY_Y+.66+issued_low,Q.ARMORY_Z-.48)).is_empty(),
			"issued row %d remains fully above furniture from the main aisle"%slot)
		check(ray(base,Vector3(Q.ARMORY_X+(float(slot)-1.5)*1.54,10.8,17.7),
			Vector3(Q.ARMORY_X+(float(slot)-1.5)*1.54,10.8,18.95)).is_empty(),
			"approach to display column %d has no blocking wall or furniture"%slot)
	base.set_earned_gear_on_display({&"motorcycle":true,&"grapple":true,&"glider":false})
	await process_frame
	var bike: Node3D = rooms._bike
	check(is_instance_valid(bike) and bike.name==&"ParkedMotorcycle" and bike.get_node("Chassis/RearWheel")!=null,
		"a real parked bike appears if earned")
	await physics_frame
	await physics_frame
	var stock_display := Bike.new()
	stock_display.parked_display = true
	root.add_child(stock_display)
	var stock_bounds := bike_bounds(stock_display,stock_display)
	var showcase_bounds := bike_bounds(bike,bike)
	check(showcase_bounds.size.is_equal_approx(stock_bounds.size*1.25),
		"the reward exhibit is one quarter bigger in all three dimensions")
	check(bike.scale.is_equal_approx(Vector3.ONE),
		"display physics root is not scaled")
	var on_berth := bike_bounds(bike,rooms._park)
	check(on_berth.position.x>=-2.26 and on_berth.end.x<=2.26 and
		on_berth.position.z>=-.82 and on_berth.end.z<=.82 and
		absf(on_berth.position.y-.235)<.035,
		"showpiece still fits between tie-downs and its tires meet the berth: %s"%on_berth)
	stock_display.free()
	var proxy := bike.get_node_or_null("ParkedMotorcycleCollision") as StaticBody3D
	var front := proxy.get_child(0) as CollisionShape3D if is_instance_valid(proxy) else null
	check(is_instance_valid(front) and front.position.is_equal_approx(Bike.FRONT_VISUAL_AXLE*1.25) and
		(front.shape as BoxShape3D).size.is_equal_approx(Vector3(.38,.63,.58)*1.25),
		"showcase front-wheel collider follows enlarged wheel without scaling physics nodes")
	check(is_instance_valid(proxy) and ray(base,Vector3(Q.BIKE_X,9.8,Q.WALL_Z-1.4),Vector3(Q.BIKE_X,9.8,Q.WALL_Z+.4)).get("collider")==proxy,
		"earned display has a physical silhouette rather than walking through the engine")
	check(ray(base,Vector3(Q.BIKE_X,10.8,Q.WALL_Z-1.4),Vector3(Q.BIKE_X,10.8,Q.WALL_Z+.4)).is_empty(),
		"collision does not extend into empty air over the parked bike")
	check(is_equal_approx(rooms._slots[&"grapple"].display.rotation.z,-.36),"gear keeps its diagonal orientation without brackets")
	check(bike.find_children("*","SubViewport",true,false).is_empty()
		and bike.find_children("*","AudioStreamPlayer",true,false).is_empty()
		and bike.find_children("*Rider*","MeshInstance3D",true,false).all(func(n): return n.name==&"RiderSaddle"),
		"parked model has no live mirrors, rider or sound")
	check(bike.find_children("*","SpotLight3D",true,false).is_empty(),"parked bike creates no light")
	check(rooms._slots[&"grapple"].display.visible and not rooms._slots[&"glider"].display.visible,
		"display is gated separately per reward and honors false values")
	base.set_earned_gear_on_display({&"motorcycle":true,&"grapple":true,&"glider":true})
	check(rooms._bike==bike and rooms._slots[&"glider"].display.visible,"later awards update in place")
	base.set_earned_gear_on_display({})
	check(not is_instance_valid(rooms._bike) and not rooms._slots[&"grapple"].display.visible,
		"clearing flags empties the stand")
	base.free()
	await _exercise_rest_timeline()
	if failed==0:
		print("CRACKSHOT MERIDIAN QUARTERS PASS: charging pod, safe lanes, wordless two-row Super armory, exact parked art and per-unlock gear displays")
	quit(failed)

func _exercise_rest_timeline() -> void:
	var game = Game.instantiate()
	var name_key := "user://qa-rest-%d" % OS.get_process_id()
	game.campaign_save_path = name_key + ".cfg"
	game.reward_save_path = name_key + ".rewards"
	root.add_child(game)
	await process_frame
	game._start(false)
	game._apply_capture_state(1.0,true)
	game.set_process(false)
	game.player.set_physics_process(false)
	game.arena.set_physics_process(false)
	game.player.relocate_player((Vector3(18.73,96.95,-5293.49)+Vector3.UP*RAMP_BASE.FLIGHT_RISE))
	game._sync_zone()
	check(game._can_use_crew_bunk(),"recorded coordinate is inside the real crew-rest interaction range")
	var upload := Stream.new()
	upload.spool_directory = name_key + "-chunks"
	game.add_child(upload)
	upload.set_process(false) # Never call the network; fixture uses local spool.
	check(upload.configure(true,"",""),"isolated local recorder configured")
	game._playtest_stream = upload
	game._playtest.set_enabled(true)
	game._playtest.tick(game.player,"MERIDIAN ATRIUM",1000,60)
	upload.tick(game.player,"MERIDIAN ATRIUM",1000,60,null)
	game._begin_bunk_rest()
	check(game._bunk_rest_elapsed>=0.0,"normal rest activation starts the cinematic")
	# Move the actual rest state through its full animation; synthetic times
	# are for the recorder only, so the test need not wait in real time.
	game._tick_bunk_rest(game.BUNK_REST_SECONDS+.04)
	check(game._bunk_rest_elapsed<0.0,"normal cinematic returns control")
	game._playtest.tick(game.player,"MERIDIAN ATRIUM",3984,60)
	upload.tick(game.player,"MERIDIAN ATRIUM",3984,60,null)
	upload.inactive()
	var manual: Dictionary = JSON.parse_string(game._playtest.contents("0.0.0").get_string_from_utf8())
	check(manual.timeline.size()==2 and int(manual.timeline[-1].largest_frame_ms)==0,
		"manual report must not count intentional 2.984-second rest as a freeze: %s" % manual.timeline[-1].largest_frame_ms)
	var files = upload._queued()
	check(files.size()==2,"continuous report closes the first segment without discarding it")
	for file: String in files:
		var path := upload.spool_directory.path_join(file)
		var stored: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		check(stored.timeline.size()==1 and int(stored.timeline[0].largest_frame_ms)==0,
			"continuous report excludes intentional cinematic gap and keeps both samples")
		DirAccess.remove_absolute(path)
	game.free()
