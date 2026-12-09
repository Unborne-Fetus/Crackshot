extends SceneTree

const ARENA = preload("res://scripts/arena.gd")
const BASE = preload("res://scripts/meridian_base.gd")
const PLAYER = preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func _expect(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT RANGES FAIL: ",description)

func _settle(frames: int = 3) -> void:
	for _i in frames:
		await physics_frame

func _cast(level: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from,to,1)
	var actor := get_first_node_in_group(&"player") as CharacterBody3D
	if is_instance_valid(actor):
		query.exclude = [actor.get_rid()]
	return level.get_world_3d().direct_space_state.intersect_ray(query)

func _walk(actor: CharacterBody3D, motion: Vector3, distance: float) -> bool:
	var n := ceili(distance/0.24)
	for _i in n:
		var hit := actor.move_and_collide(motion*distance/n)
		if hit:
			printerr("Path blocked at ",actor.global_position," by ",hit.get_collider()," normal ",hit.get_normal())
			return false
		await physics_frame
	return true

func _run() -> void:
	for action:StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"jump",&"crouch",&"sprint"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var level := ARENA.new()
	root.add_child(level)
	level.build()
	level.set_ai_active(false)
	var base:Node3D=level.open_world.base
	var hub:Node3D=base._new_hub
	level.open_world.warm_base()
	var actor:=PLAYER.new()
	root.add_child(actor)
	actor.active=false
	await _settle()
	var spawn:Vector3=level.spawn_point
	_expect(level.zone_at(spawn)==ARENA.RangeId.ATRIUM and spawn.distance_to(hub.service_anchor(&"ArrivalCheckpoint"))<.2,"spawn on the real rebuilt Atrium")
	_expect(level.targets.size()==15 and level._pressure_runners.size()==3 and level.enemies.size()==10 and level.tutorial_enemies.size()==5,"all 15 plate targets, three runners, ten Foundry and five tutorial enemies still work")
	_expect(level.find_child("StealthTraining",true,false)==null and level.zone_enemies(ARENA.RangeId.STEALTH).is_empty(),"removed stealth course has neither collision scene nor enemies")
	for route: Array in [
		[Vector3(70,11.09,0),Vector3(-69,11.09,0),"glass bridge crossing from starboard"],
		[Vector3(-69,11.09,0),Vector3(70,11.09,0),"glass bridge crossing from port"],
		[Vector3(91,11.09,69),Vector3(91,11.09,-77),"ramp hall into the museum"],
		[Vector3(-83,11.09,-35),Vector3(-101,11.09,-35),"entry into Sentry Foundry"]]:
		var a:Vector3=hub.to_global(route[0])
		var b:Vector3=hub.to_global(route[1])
		actor.relocate_player(a)
		await _settle(1)
		_expect(await _walk(actor,(b-a).normalized(),a.distance_to(b)),route[2])
	# The former exterior door is now deliberately glazed. Use the
	# shared entrance and walk the actual dogleg without teleporting.
	# Sample the pane on either side of its central solid mullion, then
	# independently check the mullion at the original centerline.
	for sample_z:float in [34.0,36.0]:
		var old_entry := _cast(level,hub.to_global(Vector3(-83,12,sample_z)),hub.to_global(Vector3(-90,12,sample_z)))
		_expect(old_entry.get("collider")==hub.get_node("PortTraining/SharedRoomEntryInfillBody"),"retired Pressure Hall entrance stays sealed at "+str(sample_z))
	var central_post := _cast(level,hub.to_global(Vector3(-83,12,35)),hub.to_global(Vector3(-90,12,35)))
	_expect(not central_post.is_empty() and String(central_post.collider.name).begins_with("SharedRoomGlazingMullion"),"central glazing post remains solid")
	# The actual opening spans z=58.2..61.8. A centerline at 58.4
	# leaves only .20 m beside the glass, less than the .34 m capsule.
	# Witness safe and obstructed lanes with the full player shape.
	for offset:float in [-1.6,-1.2,0.0,1.2,1.6]:
		var lane_start:=hub.to_global(Vector3(-83,11.09,60.0+offset))
		var lane_end:=hub.to_global(Vector3(-89,11.09,60.0+offset))
		var pose:=actor.global_transform
		pose.origin=lane_start
		var blocked:=actor.test_move(pose,lane_end-lane_start)
		_expect(blocked==(absf(offset)>1.4),"full capsule clearance at portal offset "+str(offset))
	# Passing the central opening witness is not enough to pass the full
	# dogleg: the nearer edge of the low cover blocks that center line.
	# Use the corridor that clears both the glass and that authored cover.
	const WALK_LANE_Z := 59.15
	var through_shared: Array[Vector3] = [Vector3(-83,11.09,WALK_LANE_Z),Vector3(-94,11.09,WALK_LANE_Z),
		Vector3(-94,11.09,35),Vector3(-103,11.09,35)]
	actor.relocate_player(hub.to_global(through_shared[0]))
	await _settle(1)
	for i in range(1,through_shared.size()):
		var end: Vector3 = hub.to_global(through_shared[i])
		var delta: Vector3 = end-actor.global_position
		delta.y=0.0
		if not await _walk(actor,delta.normalized(),delta.length()):
			_expect(false,"walk into Pressure Hall through the shared entrance, leg %d"%i)
			break
	_expect(actor.global_position.distance_to(hub.to_global(through_shared[-1]))<.3,"real player reaches Pressure Hall interior through shared route")
	for key: StringName in [&"TrainingTutorial",&"TrainingPlates",&"TrainingFoundry"]:
		var p:Vector3=hub.service_anchor(key)
		_expect(not _cast(level,p+Vector3.UP*.8,p-Vector3.UP*.3).is_empty(),"training rooms have actual deck collisions")
	# Verify the independent port access against the actual streamed
	# Basin terrain, not only the standalone station model.
	for x_offset:float in [-3.8,0.0,3.8]:
		for step in range(1,28):
			var z:=96.0+70.0*float(step)/28.0
			var y:=lerpf(11.0,-hub.arrival_drop,(z-96.0)/70.0)
			var at:=hub.to_global(Vector3(-91.0+x_offset,y,z))
			var surface:=_cast(level,at+Vector3.UP*.5,at-Vector3.UP*.5)
			_expect(surface.get("collider")==hub.get_node("PortArrival/PortSlopingArrivalLaneBody"),"port ramp floor on integrated terrain")
			_expect(level.open_world.road_supports_travel(at),"port ramp is recognized as paved support")
		# Sample the actual terrain lattice at the last few metres and
		# through the dirt runout, not only across the suspended ramp.
		for z:float in [156.0,160.0,164.0,166.0,170.0,174.0,178.0]:
			var y:=lerpf(11.0,-hub.arrival_drop,clampf((z-96.0)/70.0,0.0,1.0))
			var surface_at:=hub.to_global(Vector3(-91.0+x_offset,y,z))
			var map_at:Vector2=level.open_world._map(surface_at)
			var mapped:Vector2=level.open_world._port_ramp_map_local(map_at)
			_expect(mapped.distance_to(Vector2(x_offset,z))<.02,"grade coordinates match the rotated live station")
			var terrain_y:float=level.open_world._rendered_height(map_at)
			_expect(terrain_y<=surface_at.y+.02,"terrain stays below port pavement at "+str(z)+" lane="+str(x_offset)+" clearance="+str(surface_at.y-terrain_y))
			_expect(not level.open_world._growth_clearance(map_at,9.5),"port ramp and dirt runout reserve vegetation clearance")
		# Exact reported strip: the former twelve-metre port landing is
		# native walkable terrain, not invisible asphalt collision.
		for z:float in [166.3,170.0,174.0,177.8]:
			var landing:=hub.to_global(Vector3(-91.0+x_offset,-hub.arrival_drop,z))
			var ground_hit:=_cast(level,landing+Vector3.UP*.4,landing-Vector3.UP*.45)
			var body:=ground_hit.get("collider") as StaticBody3D
			_expect(body!=null and not hub.is_ancestor_of(body) and not level.open_world.road_supports_travel(landing),
				"former port strip is solid Basin dirt rather than ramp or roadway at "+str(z))
			_expect(hub.layout_zone(hub.to_local(landing))==&"outside","former strip is outside the ramp zone")

	# Both independent approaches must carry the real player and vehicle.
	for side:float in [91.0,-91.0]:
		var lower_z:=156.0 if side>0.0 else 173.0
		var descent_z:=155.0 if side>0.0 else 170.0
		for descending: bool in [true,false]:
			var start_local:Vector3=Vector3(side,11.09,82) if descending else Vector3(side,-hub.arrival_drop+.12,lower_z)
			actor.reset_player(hub.to_global(start_local))
			actor.rotation.y=0.0 if descending else PI
			actor.active=true
			await _settle(8)
			actor._set_motorcycle_active(true)
			Input.action_press(&"move_forward")
			var crossed:=false
			var trace:Array[String]=[]
			for frame in 420:
				await physics_frame
				var local:Vector3=hub.to_local(actor.global_position)
				if side<0.0 and descending and local.z>=153.0 and local.z<=178.0:
					for contact_index:int in actor.get_slide_collision_count():
						var contact:=actor.get_slide_collision(contact_index)
						var normal:=contact.get_normal()
						if normal.y<.70:
							trace.append("obstruction "+str(local)+" collider="+str(contact.get_collider())+" normal="+str(normal))
				if frame%30==0:
					trace.append("%d: %s velocity=%s floor=%s paved=%s mounted=%s"%[frame,str(local),str(actor.velocity),str(actor.is_on_floor()),str(level.open_world.road_supports_travel(actor.global_position)),str(actor.motorcycle_active)])
				if (local.z>descent_z and absf(local.y+hub.arrival_drop)<.6) if descending else (local.z<92.0 and absf(local.y-11.)<.6):
					crossed=true
					break
			Input.action_release(&"move_forward")
			if not crossed:
				printerr("RAMP TRACE: "," | ".join(trace)," final=",hub.to_local(actor.global_position))
			_expect(crossed and actor.motorcycle_active,"real rider crosses ramp side="+str(side)+" descent="+str(descending))
			actor._set_motorcycle_active(false)
	var port_guard:=hub.get_node("PortArrival/PortRoadGuard") as MeshInstance3D
	var starboard_guard:=hub.get_node("StarboardArrival/RoadGuard") as MeshInstance3D
	var port_finish := port_guard.material_override as ShaderMaterial
	var starboard_finish := starboard_guard.material_override as ShaderMaterial
	_expect(port_finish != null and starboard_finish != null and port_finish.shader == starboard_finish.shader,
		"both access rails use the same exposed steel shader")
	if port_finish != null and starboard_finish != null:
		for parameter: Dictionary in port_finish.shader.get_shader_uniform_list():
			var key := StringName(parameter["name"])
			if key != &"station_arrival_rail_end":
				_expect(port_finish.get_shader_parameter(key) == starboard_finish.get_shader_parameter(key),
					"both access rails retain the same exposed steel recipe: "+String(key))
		var port_taper: Variant = port_finish.get_shader_parameter(&"station_arrival_rail_end")
		var starboard_taper: Variant = starboard_finish.get_shader_parameter(&"station_arrival_rail_end")
		_expect((port_taper == null or is_zero_approx(float(port_taper)))
			and starboard_taper is float and is_equal_approx(starboard_taper,starboard_guard.get_aabb().size.y*.5),
			"only the marked starboard rail tapers to charcoal at its upper endpoint")
	var port_shape:=hub.get_node("PortArrival/PortRoadGuardBody").get_child(0) as CollisionShape3D
	var starboard_shape:=hub.get_node("StarboardArrival/RoadGuardBody").get_child(0) as CollisionShape3D
	_expect(port_shape.get_meta(&"crackshot_surface_id",-1)==starboard_shape.get_meta(&"crackshot_surface_id",-2),"both rail solids use the same surface identity")
	if failures==0:
		print("CRACKSHOT RANGES PASS: rebuilt span, three full port drills, museum, removed stealth, continuous rideable approach")
	quit(int(failures>0))
