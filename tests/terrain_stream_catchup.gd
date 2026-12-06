extends SceneTree
# Run: godot --headless --path . --script res://tests/terrain_stream_catchup.gd

const WORLD = preload("res://scripts/open_world.gd")
const MARKED := Vector3(-819.6,5.09,-5608.67)
const MERIDIAN_COLD_HANDOFF := Vector3(158.9,121.95,-5203.548)
var _failures := 0

class CountedWorld extends WORLD:
	var coarse_steps := 0
	var added: Array[Vector2i] = []
	func _ensure_chunk(key: Vector2i) -> void:
		if not chunks.has(key):
			added.append(key)
		super(key)
	func _step_coarse(center: Vector2i) -> void:
		coarse_steps += 1
		super(center)

func _initialize() -> void:
	call_deferred(&"_test")

func _expect(condition: bool, description: String) -> void:
	if not condition:
		push_error(description)
		_failures += 1

func _test() -> void:
	var world := CountedWorld.new()
	root.add_child(world)
	world.update_view(MARKED,false,true)
	var pending: int = world._stream_queue.size()
	_expect(pending>=8,"Fixture must have enough terrain jobs to simulate a full catch-up frame.")
	await physics_frame
	_expect(Engine.is_in_physics_frame(),"Burst must exercise the physics-present-frame throttle.")
	var frame := Engine.get_process_frames()
	var began := Time.get_ticks_usec()
	for i in 8:
		world.update_view(MARKED,false)
	var consumed: int = pending-world._stream_queue.size()
	print("Terrain catch-up: %d fine jobs, %d coarse steps, %.2f ms in eight same-frame calls" % [
		consumed,world.coarse_steps,(Time.get_ticks_usec()-began)*.001])
	_expect(consumed==1,"Eight physics calls in one display frame may advance distant terrain once, not eight times.")
	_expect(world.coarse_steps==1,"Horizon baking must share the same frame budget.")

	# Reaching a new cell in that same catch-up slice still installs safe
	# footing and collision synchronously, even when scenery is throttled.
	var moved := MARKED + Vector3(128.,0.,0.)
	world.update_view(moved,false)
	var cell: Vector2i = world._cell(world._map(moved))
	for z in range(-1,2):
		for x in range(-1,2):
			var near := cell+Vector2i(x,z)
			_expect(world.chunks.has(near) and world.colliders.has(near),
				"Each immediate walk-ring tile must stay solid after crossing a boundary.")
	var remaining: int = world._stream_queue.size()
	while Engine.get_process_frames()==frame:
		await process_frame
	await physics_frame
	world.update_view(moved,false)
	_expect(world._stream_queue.size()==remaining-1,"Distant scenery must resume on the next physics/render cycle.")
	_expect(world.coarse_steps==2,"Horizon baking must resume on the next physics/render cycle.")
	# On a genuinely cold present frame, mandatory ground and existing
	# plant blockers are immediate, but unrelated background work waits.
	await process_frame
	await physics_frame
	var cold_frame := Engine.get_process_frames()
	var coarse_before := world.coarse_steps
	world.added.clear()
	world.update_view(MERIDIAN_COLD_HANDOFF,false)
	var port: Vector2i = world._cell(world._map(MERIDIAN_COLD_HANDOFF))
	_expect(not world.added.is_empty(),"Fixture actually takes a cold walk handoff.")
	for key: Vector2i in world.added:
		var distance: Vector2i = (key-port).abs()
		_expect(maxi(distance.x,distance.y)<=world.WALK_RADIUS,
			"Cold footing must not stack a far fine tile on the same present frame.")
	var plant_tiles := 0
	for z in range(-world.WALK_RADIUS,world.WALK_RADIUS+1):
		for x in range(-world.WALK_RADIUS,world.WALK_RADIUS+1):
			var key := port+Vector2i(x,z)
			_expect(world.chunks.has(key) and world.colliders.has(key),"Cold walk-ring ground stays immediate.")
			var holder := world.chunks[key] as Node3D
			if not (holder.get_meta(&"growth_collision",[]) as Array).is_empty():
				plant_tiles+=1
				var growth := world._flora_collision.get(key) as StaticBody3D
				_expect(growth!=null and growth.collision_layer==1,"Cold walk-ring flora remains solid.")
	_expect(plant_tiles>0,"Fixture exercises fitted foliage as well as ground.")
	var cold_queued: int = world._stream_queue.size()
	_expect(cold_queued>0 and world.coarse_steps==coarse_before,"Cold handoff spends no background budget.")
	world.update_view(MERIDIAN_COLD_HANDOFF,false)
	_expect(world._stream_queue.size()==cold_queued and world.coarse_steps==coarse_before,
		"A catch-up tick after the cold handoff cannot spend the same frame.")
	while Engine.get_process_frames()==cold_frame:
		await process_frame
	await physics_frame
	world.update_view(MERIDIAN_COLD_HANDOFF,false)
	_expect(world._stream_queue.size()==cold_queued-1 and world.coarse_steps==coarse_before+1,
		"Deferred background work resumes on the next present frame.")
	if _failures==0:
		print("CRACKSHOT TERRAIN STREAM CATCH-UP PASS")
	quit(_failures)
