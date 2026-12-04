extends SceneTree
const World = preload("res://scripts/open_world.gd")
const Player = preload("res://scripts/player.gd")
const INCIDENT := Vector3(1121.43,-10.20,-877.94)
# A gently sloped eastern bank of the same lake. Terrain height is
# used only for spawn height; travel uses the live tile collider.
const SHORE := Vector3(1341.43,0,-935.94)
const INTO_LAKE := Vector3(-.70710678,0,-.70710678)
const LIMIT := World.WATER_LEVEL-.75
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		printerr("MOTORCYCLE WATER FAIL: ",detail)

func _run() -> void:
	for key: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"jump",&"dash"]:
		if not InputMap.has_action(key):
			InputMap.add_action(key)
	var world := World.new()
	root.add_child(world)
	world.update_view(INCIDENT,false)
	world.update_view(SHORE,false)
	for i in 15:
		await physics_frame
	var shore := SHORE
	shore.y = world._rendered_height(world._map(shore))+.035
	var rider := Player.new()
	rider.position = shore
	rider.rotation.y = PI*.25
	root.add_child(rider)
	rider.set_traversal_mode(&"motorcycle")
	for i in 12:
		await physics_frame
	check(rider.is_on_floor() and rider.use_traversal(),"normal dry mounting works at the actual lake's eastern bank")
	Input.action_press(&"move_forward")
	var shallow_ride := false
	var minimum_y := rider.position.y
	for i in 145:
		await physics_frame
		minimum_y = minf(minimum_y,rider.position.y)
		shallow_ride = shallow_ride or (rider.position.y<World.WATER_LEVEL and rider.position.y>=LIMIT and rider.motorcycle_speed()>.1)
	Input.action_release(&"move_forward")
	var stopped_at := rider.position
	check(stopped_at.distance_to(shore)>3.0 and shallow_ride,"real rider traveled through the shallow part of the ford (%s)"%stopped_at)
	check(minimum_y>=LIMIT-.04 and rider.motorcycle_active and rider.motorcycle_speed()<.1,
		"throttle does not drive down deep lakebed (min %.2f, speed %.2f)"%[minimum_y,rider.motorcycle_speed()])
	Input.action_press(&"move_back")
	for i in 65:
		await physics_frame
	Input.action_release(&"move_back")
	check(rider.motorcycle_active and (rider.position-stopped_at).dot(INTO_LAKE)<-1.0,"reverse takes the stopped bike back to shore")
	rider.queue_free()
	await physics_frame
	var submerged := Player.new()
	submerged.position = INCIDENT + Vector3.UP*.06
	root.add_child(submerged)
	submerged.set_traversal_mode(&"motorcycle")
	for i in 12:
		await physics_frame
	check(submerged.is_swimming and submerged.position.y<LIMIT and not submerged.use_traversal(),
		"a submerged player swims instead of mounting at the reported position")
	# An old submerged save/mounted state must not keep driving.
	var legacy_at := submerged.position
	submerged._set_motorcycle_active(true)
	Input.action_press(&"move_forward")
	await physics_frame
	await physics_frame
	Input.action_release(&"move_forward")
	check(not submerged.motorcycle_active and submerged.position.distance_to(legacy_at)<.50,
		"legacy submerged bike dismounts in place rather than teleporting")
	submerged.queue_free()
	await physics_frame
	var dropped := Player.new()
	dropped.position = Vector3(INCIDENT.x,LIMIT+1.3,INCIDENT.z)
	root.add_child(dropped)
	dropped.set_traversal_mode(&"motorcycle")
	dropped._set_motorcycle_active(true)
	dropped.velocity = Vector3(2,-7,0)
	var seen_entry := false
	for i in 70:
		await physics_frame
		if dropped.position.y<LIMIT:
			seen_entry = true
			break
	await physics_frame
	check(seen_entry and not dropped.motorcycle_active and dropped.position.distance_to(INCIDENT)<7.0,
		"direct airborne entry dismounts locally when the bike reaches deep water")
	dropped.queue_free()
	if failures==0:
		print("CRACKSHOT MOTORCYCLE WATER PASS: shallow ford, deep cutoff, shoreline reverse, submerged mount, direct drop")
	quit(0 if failures==0 else 1)
