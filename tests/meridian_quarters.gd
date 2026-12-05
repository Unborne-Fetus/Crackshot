extends SceneTree

const Base := preload("res://scripts/meridian_base.gd")
const Q := preload("res://scripts/meridian_quarters.gd")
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
		"bed, armory and gear are distinct visible furnishing groups")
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
		"bed and armory match their fitted physical footprint")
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
	var proxy := bike.get_node_or_null("ParkedMotorcycleCollision")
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
	if failed==0:
		print("CRACKSHOT MERIDIAN QUARTERS PASS: bed, safe lanes, wordless two-row Super armory, exact parked art and per-unlock gear displays")
	quit(failed)
