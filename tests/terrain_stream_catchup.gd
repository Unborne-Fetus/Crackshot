extends SceneTree
# Run: godot --headless --path . --script res://tests/terrain_stream_catchup.gd

const WORLD = preload("res://scripts/open_world.gd")
const MARKED := Vector3(-819.6,5.09,-5608.67)
var _failures := 0

class CountedWorld extends WORLD:
	var coarse_steps := 0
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
	if _failures==0:
		print("CRACKSHOT TERRAIN STREAM CATCH-UP PASS")
	quit(_failures)
