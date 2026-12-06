extends SceneTree
const Arena := preload("res://scripts/arena.gd")
const Base := preload("res://scripts/meridian_base.gd")
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _need(ok: bool, message: String) -> void:
	if not ok:
		failed += 1
		printerr("CRACKSHOT TRAINING FLOOR GUIDES FAIL: ",message)

func _lens_at(group: MultiMeshInstance3D,local: Vector3) -> bool:
	var placements: Array = group.get_meta(&"floor_guide_placements",[])
	for t: Transform3D in placements:
		var d := t.basis.inverse()*(local-t.origin)
		if absf(d.x)<=.505 and absf(d.z)<=.505 and absf(d.y)<.1:
			return true
	return false

func _run() -> void:
	var arena := Arena.new()
	arena.sky_cycle_enabled=true
	root.add_child(arena)
	arena.build()
	arena.set_process(false)
	arena.set_physics_process(false)
	arena.open_world.base.set_physics_process(false)
	var base: Node3D = arena.open_world.base
	var origin := arena._deck_origin
	var rim_y := Base.FLOOR_GUIDE_LIP_Y-Base.DECK_TOP-.05
	var lens_y := Base.FLOOR_GUIDE_LENS_Y-Base.DECK_TOP-.04
	var amber := arena.get_node("Shell_floor_guide_amber") as MultiMeshInstance3D
	var teal := arena.get_node("Shell_floor_guide_cyan") as MultiMeshInstance3D
	var rim := arena.get_node("Shell_floor_guide_lip") as MultiMeshInstance3D
	_need(amber.multimesh.instance_count==10 and teal.multimesh.instance_count==2 and rim.multimesh.instance_count==24,
		"all fixtures in three fixed draw batches, not per segment")
	_need(amber.material_override==base.floor_guide_material(&"floor_guide_amber")
		and teal.material_override==base.floor_guide_material(&"floor_guide_cyan"),
		"same instance used on both sides of each transition")
	var base_amber := base.get_node("Station_floor_guide_amber") as MultiMeshInstance3D
	var base_teal := base.get_node("Station_floor_guide_cyan") as MultiMeshInstance3D
	var base_rim := base.get_node("Station_floor_guide_lip") as MultiMeshInstance3D
	for group: MultiMeshInstance3D in [amber,teal,rim,base_amber,base_teal,base_rim]:
		var placements: Array=group.get_meta(&"floor_guide_placements",[])
		_need(placements.size()==group.multimesh.instance_count,"all actual guide placements retained")
		if DisplayServer.get_name()!="headless":
			for i in placements.size():
				var authored: Transform3D=placements[i]
				_need(authored.is_equal_approx(group.multimesh.get_instance_transform(i)),"retained guide matches the rendered instance")
	for side: float in [-1.0,1.0]:
		for point: Vector2 in [Vector2(26.501,0),Vector2(31.25,0),Vector2(33.19,0),Vector2(34.0,0),
				Vector2(36, Arena.PORT_TRAINING_DEPTH),Vector2(50,Arena.PORT_TRAINING_DEPTH),
				Vector2(72.1,Arena.PORT_TRAINING_DEPTH),Vector2(101.0,Arena.PORT_TRAINING_DEPTH),Vector2(104.0,Arena.PORT_TRAINING_DEPTH)]:
			var z := point.y+side*4.60
			_need(_lens_at(amber,origin+Vector3(point.x,lens_y,z)),"unbroken warm route at %s" % point)
			for edge: float in [-1.0,1.0]:
				_need(_lens_at(rim,origin+Vector3(point.x,rim_y,z+edge*.071)),"both raised steel bezels at %s" % point)
		for x: float in [-26.499,-26.0,26.0,26.499]:
			var lens_point: Vector3=base.to_local(arena.to_global(origin+Vector3(x,lens_y,side*4.60)))
			_need(_lens_at(base_amber,lens_point),"Atrium lens reaches the link seam at %s" % x)
			for edge: float in [-1.0,1.0]:
				var rim_point: Vector3=base.to_local(arena.to_global(origin+Vector3(x,rim_y,side*4.60+edge*.071)))
				_need(_lens_at(base_rim,rim_point),"Atrium bezels reach the link seam")
		for z: float in [19.801,20.0,24.9,30.4]:
			_need(_lens_at(teal,origin+Vector3(side*4.44,lens_y,z)),"unbroken south seam at %s" % z)
		var south_lens: Vector3=base.to_local(arena.to_global(origin+Vector3(side*4.44,lens_y,19.799)))
		_need(_lens_at(base_teal,south_lens),"Atrium teal lens reaches the south seam")
	arena.set_outdoor_view(false,true)
	_need(is_zero_approx(amber.material_override.emission_energy_multiplier),"orange off by day")
	arena.set_outdoor_view(false,false)
	arena._basin_clock=fposmod(-Arena.BASIN_INITIAL_PHASE,1.0)*Arena.BASIN_DAY_SECONDS
	arena._sync_basin_sky()
	_need(amber.material_override.emission_energy_multiplier>.7 and teal.material_override.emission.r>teal.material_override.emission.b,
		"both lens colors warm naturally at midnight")
	var body := CharacterBody3D.new()
	body.collision_mask=1
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height=1.6
	capsule.radius=.31
	collider.shape=capsule
	body.add_child(collider)
	root.add_child(body)
	await physics_frame
	await physics_frame
	var space := arena.get_world_3d().direct_space_state
	for slot: Vector2 in [Vector2(26.501,0),Vector2(29.8,0),Vector2(33.5,0),Vector2(36.0,Arena.PORT_TRAINING_DEPTH),
			Vector2(39.33,Arena.PORT_TRAINING_DEPTH),Vector2(102.2,Arena.PORT_TRAINING_DEPTH)]:
		var point := origin+Vector3(slot.x,0,slot.y+4.60)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*.2,point-Vector3.UP*.3,1))
		_need(not hit.is_empty() and absf(hit.position.y-point.y+.04)<.006,"no change to floor collision across strip at %s" % slot)
	for route: Array in [[32.7,38.2],[38.2,32.7]]:
		body.position=origin+Vector3(route[0],.80,Arena.PORT_TRAINING_DEPTH)
		for i in 32:
			var step := Vector3((route[1]-route[0])/32.0,0,0)
			_need(body.move_and_collide(step)==null,"walking capsule enters and exits Pressure Hall uninterrupted")
		var expected: int = Arena.RangeId.PLATES if route[1]>35.0 else Arena.RangeId.ATRIUM
		_need(arena.zone_at(body.position)==expected,"entry ends in the actual authored gameplay zone")
	body.free()
	arena.free()
	await process_frame
	await process_frame
	if failed==0:
		print("CRACKSHOT TRAINING FLOOR GUIDES PASS")
	quit(int(failed>0))
