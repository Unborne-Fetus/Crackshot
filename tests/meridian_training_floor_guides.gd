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
	for i in group.multimesh.instance_count:
		var t := group.multimesh.get_instance_transform(i)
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
	_need(amber.multimesh.instance_count==12 and teal.multimesh.instance_count==2 and rim.multimesh.instance_count==28,
		"all fixtures in three fixed draw batches, not per segment")
	_need(amber.material_override==base.floor_guide_material(&"floor_guide_amber")
		and teal.material_override==base.floor_guide_material(&"floor_guide_cyan"),
		"same instance used on both sides of each transition")
	if DisplayServer.get_name()!="headless":
		for side: float in [-1.0,1.0]:
			for x: float in [-104.0,-101.95,-100.99,-99.5,-99.2,-72.1,-50.0,-35.3,-33.5,-26.501,26.501,31.25,33.19,34.0]:
				_need(_lens_at(amber,origin+Vector3(x,lens_y,side*4.60)),"unbroken warm seam at %s" % x)
				_need(_lens_at(rim,origin+Vector3(x,rim_y,side*4.60+.071)),"raised steel bezel at %s" % x)
			for z: float in [19.801,20.0,24.9,30.4]:
				_need(_lens_at(teal,origin+Vector3(side*4.44,lens_y,z)),"unbroken south seam at %s" % z)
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
	for x: float in [-25.2,-26.501,-27.3,-32.9,-34.0,-39.33,26.501,29.8,33.5]:
		var point := origin+Vector3(x,0,4.60)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*.2,point-Vector3.UP*.3,1))
		_need(not hit.is_empty() and absf(hit.position.y-point.y+.04)<.006,"no change to floor collision across strip at %s" % x)
	for route: Array in [[-24.0,-40.0],[-40.0,-24.0]]:
		body.position=origin+Vector3(route[0],.80,0)
		for i in 32:
			var step := Vector3((route[1]-route[0])/32.0,0,0)
			_need(body.move_and_collide(step)==null,"walking capsule enters and exits Pressure Hall uninterrupted")
		var expected: int = Arena.RangeId.PLATES if route[1]<-35.0 else Arena.RangeId.ATRIUM
		_need(arena.zone_at(body.position)==expected,"entry ends in the actual authored gameplay zone")
	body.free()
	arena.free()
	await process_frame
	await process_frame
	if failed==0:
		print("CRACKSHOT TRAINING FLOOR GUIDES PASS")
	quit(int(failed>0))
