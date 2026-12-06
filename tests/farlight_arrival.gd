extends SceneTree
## Farlight's pavement end is deliberate. Stream the route arrivals and
## verify they explain it without adding road geometry or obstacles.
const World := preload("res://scripts/open_world.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const Player := preload("res://scripts/player.gd")
const APPROACHES := [
	[Vector2(2292.178,8862.913),Vector2(-.87871,-.47735)],
	[Vector2(2215.187,8806.954),Vector2(.72527,.68846)],
]
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func _run() -> void:
	for action: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"jump",&"dash"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world := World.new()
	root.add_child(world)
	for i in APPROACHES.size():
		for lateral: float in [-3.8,0.0,3.8,4.8]:
			for speed: float in [16.0,27.0]:
				await _ride_approach(world,i,lateral,speed)
	# Deliberately unload a tile only after the live rides have completed.
	for i in APPROACHES.size():
		await _check_approach(world,i)
	if failures==0:
		print("CRACKSHOT FARLIGHT ARRIVAL PASS: both active approaches are signed, grounded and clear")
	quit(int(failures>0))

func _check_approach(world: World,i: int) -> void:
	var at: Vector2 = APPROACHES[i][0]
	var dir: Vector2 = APPROACHES[i][1]
	var key := world._cell(at)
	world.update_view(world._world(at,world._rendered_height(at)),false)
	await physics_frame
	await physics_frame
	var holder: Node3D = world.chunks[key]
	var arrive := holder.get_node_or_null("FarlightArrival_%d"%i) as Node3D
	_check(world.road_supports_travel(world._world(at-dir*12.0,world._rendered_height(at-dir*12.0)))
		and not world.road_supports_travel(world._world(at+dir*12.0,world._rendered_height(at+dir*12.0))),
		"approach %d retains a real paved end and unpaved village pad"%i)
	var across := dir.orthogonal()
	var blocked := 0
	for station in range(0,25):
		for offset: float in [-4.0,-2.6,0.0,2.6,4.0]:
			var p := at-dir*float(station)+across*offset
			var ground := world._rendered_height(p)
			var cast := PhysicsRayQueryParameters3D.create(world._world(p,ground+4.2),world._world(p,ground+.12),1)
			blocked += int(not world.get_world_3d().direct_space_state.intersect_ray(cast).is_empty())
	_check(blocked==0,"approach %d still has clear roadway (%d blocked rays)"%[i,blocked])
	_check(is_instance_valid(arrive),"approach %d streams a wayfinding station before the cutoff"%i)
	if not is_instance_valid(arrive):
		return
	var outward := Vector3(-dir.x,0,dir.y).normalized()
	_check(arrive.global_basis.z.dot(outward)>.9998,"signs face the approaching driver")
	_check(arrive.find_children("*","CollisionObject3D",true,false).is_empty(),"arrival scenery adds no collision")
	for row: Array in [["ColonyName","FARLIGHT COLONY"],["PavementEnd","END OF PAVED ROAD"],["TrackDirection","SETTLEMENT TRACK AHEAD"]]:
		var label := arrive.get_node_or_null(row[0]) as Label3D
		_check(is_instance_valid(label) and label.text==row[1] and not label.double_sided,
			"arrival panel identifies %s for the approach"%row[0])
		if is_instance_valid(label):
			var width := ThemeDB.fallback_font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.font_size).x*label.pixel_size
			_check(width<4.92,"the full %s legend fits its sign face"%row[0])
			var safe_area: Vector2 = label.get_meta(&"sign_safe_area",Vector2.ZERO)
			var measured := SignFit.dimensions(label)
			_check(is_equal_approx(safe_area.x,4.60) and is_equal_approx(safe_area.y,.46 if row[0]=="ColonyName" else .40),"each legend has its own row bounds")
			_check(measured.x<=safe_area.x+.001 and measured.y<=safe_area.y+.001,"outlined legend fits both row axes")
	var metal := arrive.get_node_or_null("FarlightWayfinding0") as MultiMeshInstance3D
	var emit := arrive.get_node_or_null("FarlightWayfinding1") as MultiMeshInstance3D
	_check(is_instance_valid(metal) and is_instance_valid(emit)
		and metal.multimesh.instance_count==17 and emit.multimesh.instance_count==6,
		"exact approach model is two bounded draw batches")
	# Use the source builder because GPU transforms are unavailable to
	# dummy headless. Check all boxes, including the boards and lamps.
	var layout: Script = load("res://scripts/farlight_arrival.gd")
	var sample := func(p: Vector3) -> float:
		return world._rendered_height(world._map(arrive.to_global(p)))-arrive.global_position.y
	var duplicate := Node3D.new()
	var parts: RefCounted = layout.build(duplicate,sample)
	duplicate.free()
	for group: Array in parts.groups:
		for t: Transform3D in group:
			var reach := (absf(t.basis.x.x)+absf(t.basis.y.x)+absf(t.basis.z.x))*.5
			_check(absf(t.origin.x)-reach>=layout.INNER_CLEARANCE,"visible parts don't intrude into a lane")
	for index: int in [0,6]:
		var pad: Transform3D = parts.groups[0][index]
		_check(absf(pad.origin.y-sample.call(pad.origin)-.18)<.01,"pier feet sit on actual terrain")
	world._forget_chunk(key)
	world._ensure_chunk(key)
	_check(world.chunks[key].has_node("FarlightArrival_%d"%i),"arrival rebuilds when the scenery tile returns")

func _ride_approach(world: World,i: int,lateral: float,speed: float) -> void:
	# Vertical lane rays before the pavement cutoff could not catch a fence
	# deeper into the arrival. Ride the actual player past the old barrier.
	var end: Vector2 = APPROACHES[i][0]
	var heading: Vector2 = APPROACHES[i][1]
	var start := end-heading*22.0+heading.orthogonal()*lateral
	var rider := Player.new()
	rider.position = world._world(start,world._rendered_height(start)+.075)
	rider.rotation.y = atan2(-heading.x,heading.y)
	root.add_child(rider)
	rider.set_traversal_mode(&"motorcycle")
	world.update_view(rider.global_position,false)
	for tick in 18:
		await physics_frame
	var mounted := rider.use_traversal()
	_check(mounted,"rider mounts on paved approach %d"%i)
	if mounted:
		rider.velocity = -rider.global_basis.z*speed
		Input.action_press(&"move_forward",speed/Player.MOTORCYCLE_SPEED)
		var progress := -22.0
		var lowest := speed
		var grounded := 0
		var samples := 0
		for tick in 180:
			await physics_frame
			progress = (world._map(rider.global_position)-end).dot(heading)
			lowest = minf(lowest,rider.motorcycle_speed())
			grounded += int(rider.is_on_floor())
			samples += 1
			if progress>=14.0:
				break
		Input.action_release(&"move_forward")
		_check(progress>=14.0 and lowest>=speed*.90 and grounded>=samples*.92,
			"mounted approach %d at %.1f m offset keeps speed beyond the cutoff (%.1f m/s, %.1f m beyond)"%[i,lateral,lowest,progress])
	rider.queue_free()
	await physics_frame

func _check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		printerr("FARLIGHT ARRIVAL FAIL: "+message)
