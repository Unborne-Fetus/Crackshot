extends SceneTree
## Atlas destination materialization: real authored fleet, atlas cover and
## actual travel preparation path; no increase to the combat radius.
const World := preload("res://scripts/open_world.gd")
var failures := 0

func _initialize() -> void: call_deferred("_run")

func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT ATLAS PREWARM FAIL: ",detail)

func _run() -> void:
	var world := World.new()
	root.add_child(world)
	# The live atlas suspends the Arena before calling this method.
	# Stage one real, unrelated garrison in the origin view for rollback.
	var origin_map: Vector2 = world.site_map(16)+Vector2(0,-106)
	var origin := world._world(origin_map,world._rendered_height(origin_map)+.08)
	world.update_view(origin,false,true)
	await world.prewarm_fortress_checkpoint(origin)
	var original: Dictionary = world._fort_live.duplicate()
	_check(not original.is_empty(),"origin garrison already staged")
	var point: Vector2 = world.site_map(0)+Vector2(0,-93)
	var dest := world._world(point,world._rendered_height(point)+.08)
	var guard_before := _nearby(world,dest)
	_check(guard_before.is_empty(),"destination starts without streamed guards")
	var cancelled := not await world.prepare_travel_ground(dest,func() -> bool: return _nearby(world,dest).is_empty(),true)
	_check(cancelled,"cancellation occurs once the first destination defenders stage")
	_check(_nearby(world,dest).is_empty(),"cancelled travel removes its staged guards")
	for id: String in original:
		_check(world._fort_live.get(id)==original[id],"aborted atlas move preserves original loaded identity")

	var ok := await world.prepare_travel_ground(dest,func() -> bool: return true,true)
	_check(ok,"normal atlas destination preparation succeeds")
	var before := _nearby(world,dest)
	_check(before.size()>=12 and before.size()<=World.FORT_ACTIVE_MAX,
		"authored destination defenders are staged while the atlas is still presented")
	for guard: CharacterBody3D in before.values():
		_check(not guard.active and guard.visible,"prepositioned guard does not activate behind atlas")
	world.update_view(dest,false,true)
	var newcomers := {}
	for _i in 45:
		world.update_view(dest,true)
		await physics_frame
		for id: String in _nearby(world,dest):
			if not before.has(id):
				newcomers[id] = true
	_check(newcomers.is_empty(),"no combat-range defender visibly appears on atlas arrival")
	print("ATLAS PREWARM: destination staged ",before.size()," nearby; after arrival ",newcomers.size()," new nearby")
	world.free()
	if failures==0: print("CRACKSHOT ATLAS DEFENDER PREWARM PASS")
	quit(mini(1,failures))

func _nearby(world: Node,at: Vector3) -> Dictionary:
	var result := {}
	for id: String in world._fort_live:
		var guard: CharacterBody3D = world._fort_live[id]
		if is_instance_valid(guard) and guard.visible and guard.global_position.distance_to(at)<=65.0:
			result[id] = guard
	return result
