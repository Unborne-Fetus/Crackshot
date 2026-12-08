extends SceneTree
## Two nearby cell records in a real CSLD payload. Test production decoding,
## culling and batch ownership, not a duplicate of the culling decision.
const Far := preload("res://scripts/basin_far_canopy.gd")
const FIRST := Vector2i(0,0)
const SECOND := Vector2i(1,0)
const PAYLOAD := "user://far-canopy-additive.cslod"
var failures := 0

class FixtureWorld extends Node3D:
	const COARSE_GROUP_SIZE := 8
	var chunks: Dictionary = {}
	func windows_expansion_enabled() -> bool:
		return false
	func _origin(cell: Vector2i) -> Vector2:
		return Vector2(cell)*128.0
	func _cell_extent(_cell: Vector2i) -> Vector2:
		return Vector2.ONE*128.0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var fixture := FixtureWorld.new()
	root.add_child(fixture)
	var host := Node3D.new()
	fixture.add_child(host)
	_write_payload()
	var layer := Far.new()
	if not layer.load_asset(PAYLOAD,0):
		printerr("CANOPY ADDITIVE FAIL: valid packed fixture required")
		quit(1)
		return
	var owned := {FIRST:[0,_land(0.0)], SECOND:[0,_land(128.0)]}
	layer.set_view(fixture,Vector2(-1880,64),true)
	layer.sync_group(fixture,FIRST,host,owned)
	_drain(layer,fixture)
	var initial: Node3D = layer.groups[FIRST].draw
	_check(_visible_trees(host)==1,"first batch draws the original tree")
	layer.set_view(fixture,Vector2(-1752,64),true)
	var pending_visible := _visible_trees(host)
	print("CANOPY ADDITIVE HANDOFF: existing visible instances before decoding=",pending_visible)
	_check(pending_visible==1 and initial.visible and not layer.queue.is_empty(),
		"while expansion is pending the original visible subset stays drawn")
	layer.set_view(fixture,Vector2(-1880,64),true)
	_check(_visible_trees(host)==1 and layer.queue.is_empty(),"canceling expansion restores no work when current batch already matches")
	layer.set_view(fixture,Vector2(-1752,64),true)
	_drain(layer,fixture)
	_check(_visible_trees(host)==2 and not initial.visible,"new batch replaces old in the same tick")
	fixture.chunks[FIRST]=true
	owned.erase(FIRST)
	layer.sync_group(fixture,FIRST,host,owned)
	_check(_visible_trees(host)==0,"removed cell immediately yields to upcoming detailed geometry")
	_drain(layer,fixture)
	_check(_visible_trees(host)==1,"remaining distant tree returns exactly once")
	owned[SECOND]=[2,_land(128.,.5)]
	layer.sync_group(fixture,FIRST,host,owned)
	_check(_visible_trees(host)==0,"changed terrain mask invalidates prior tree seating before next draw")
	_drain(layer,fixture)
	_check(_visible_trees(host)==1,"reseating publishes the replacement draw")
	# The headless renderer does not expose GPU instance transforms.
	# Check the transform consumed by the real packing step before upload.
	var decoded: Array = [[],[],[],[],[],[]]
	layer._decode(fixture,SECOND,Vector2.ZERO,owned[SECOND][1],decoded)
	var transform: Transform3D = decoded[0][0][0]
	_check(is_equal_approx(transform.origin.y,.35),"tree follows the newly published terrain")
	layer.drop(FIRST)
	_check(_visible_trees(host)==0,"dropping the horizon owner hides all its instances")
	fixture.free()
	layer.table=null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PAYLOAD))
	if failures==0: print("CRACKSHOT FAR CANOPY ADDITIVE HANDOFF PASS")
	quit(mini(1,failures))

func _land(x: float,height := 0.0) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(x,height,0),Vector3(x+128,height,0),
		Vector3(x,height,-128),Vector3(x+128,height,-128)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0,1,2,2,1,3])
	return a

func _write_payload() -> void:
	var f := FileAccess.open(PAYLOAD,FileAccess.WRITE)
	f.store_32(0x314c5343)
	for header: int in [0,0,0,80,80,14]:
		f.store_16(header)
	var offset := 16+80*80*6
	for i in 80*80:
		var count := 1 if i<2 else 0
		f.store_32(offset)
		f.store_16(count)
		offset += 14*count
	for i in 2:
		for short: int in [48*128,37*128,7*256,15*256]:
			f.store_16(short)
		for byte: int in [0,0,220,200,150,255]:
			f.store_8(byte)
	f.close()

func _drain(layer: RefCounted,world: Node) -> void:
	for i in 16:
		layer.step(world)
		if layer.queue.is_empty() and layer.packet.is_empty():
			return
	_check(false,"staged payload should finish within sixteen slices")

func _visible_trees(host: Node3D) -> int:
	var count := 0
	for draw: Node3D in host.get_children():
		if draw.visible:
			for batch: MultiMeshInstance3D in draw.get_children():
				count += batch.multimesh.instance_count
	return count

func _check(ok: bool,what: String) -> void:
	if not ok:
		failures+=1
		printerr("CANOPY ADDITIVE FAIL: ",what)
