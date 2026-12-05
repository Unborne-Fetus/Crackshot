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
		ray(base,Vector3(Q.ARMORY_X,10,Q.WALL_Z-1.1),Vector3(Q.ARMORY_X,10,Q.WALL_Z+.5)).get("collider")==rooms._rack,
		"bed and armory match their fitted physical footprint")
	base.set_earned_gear_on_display({&"motorcycle":true,&"grapple":true,&"glider":false})
	await process_frame
	var bike: Node3D = rooms._bike
	check(is_instance_valid(bike) and bike.name==&"ParkedMotorcycle" and bike.get_node("Chassis/RearWheel")!=null,
		"a real parked bike appears if earned")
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
		print("CRACKSHOT MERIDIAN QUARTERS PASS: bed, safe lanes, armory, exact parked art and per-unlock gear displays")
	quit(failed)
