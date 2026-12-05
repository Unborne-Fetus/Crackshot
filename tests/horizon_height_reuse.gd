extends SceneTree

const World := preload("res://scripts/open_world.gd")
# Long-lived Windows ride/horizon work has no crash dump; this is a direct
# repeatable test for one expensive streaming operation, not a crash repro.
const MARKED := Vector3(-819.6,5.09,-5608.67)

class Probe extends World:
	var use_history := false
	var source_heights := 0
	func height_at(point: Vector2) -> float:
		source_heights += 1
		return super(point)
	func _raw_height(point: Vector2) -> float:
		source_heights += 1
		return super(point)
	func _baked_height(point: Vector2, cache: Dictionary, fine := false) -> float:
		if use_history:
			return super(point,cache,fine)
		# The previous production one-build memo.
		var key := Vector3(point.x,point.y,3.0 if fine else 2.0)
		if not cache.has(key):
			cache[key] = height_at(point) if fine else _horizon_height(point)
		return cache[key]

var failures := 0
func _initialize() -> void:
	call_deferred("_run")
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("HORIZON HEIGHT REUSE FAIL: ",label)

func sweep(world: Probe, key: Vector2i, use_history: bool) -> Dictionary:
	world.use_history = use_history
	world.source_heights = 0
	var start := Time.get_ticks_usec()
	var signatures: Array[int] = []
	for offset: Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ZERO,Vector2i.RIGHT]:
		var detailed := key+offset
		var neighbor := world.chunks.get(detailed) as Node3D
		var group := world._coarse_key(detailed)
		var origin := world._origin(group*World.COARSE_GROUP_SIZE)
		# Only ownership changes in this fixture; mesh generation and road
		# stitching use the production bake against the actual Basin index.
		if is_instance_valid(neighbor):
			neighbor.free()
			world.chunks.erase(detailed)
		else:
			var marker := Node3D.new()
			world.add_child(marker)
			world.chunks[detailed] = marker
		var cell_cache: Dictionary = {}
		for z in range(-1,2):
			for x in range(-1,2):
				var cell := detailed+Vector2i(x,z)
				if cell==detailed:
					continue
				var arrays := world._cached_coarse_cell({},cell,origin,cell_cache)
				signatures.append(hash(arrays))
	for offset: Vector2i in [Vector2i.ZERO,Vector2i.RIGHT]:
		var detailed := key+offset
		var marker := world.chunks.get(detailed) as Node3D
		if is_instance_valid(marker):
			marker.free()
			world.chunks.erase(detailed)
	return {"signatures":signatures,"calls":world.source_heights,"ms":(Time.get_ticks_usec()-start)*.001}

func _run() -> void:
	var world := Probe.new()
	root.add_child(world)
	var key := world._cell(world._map(MARKED))
	var old := sweep(world,key,false)
	var next := sweep(world,key,true)
	print("HORIZON HEIGHT REUSE: %d -> %d source height evaluations, %.2f -> %.2f ms (%d arrays)"%
		[old.calls,next.calls,old.ms,next.ms,old.signatures.size()])
	check(old.signatures==next.signatures,"fine/coarse switches produce identical mesh, normals and road arrays across repeat rebuilds")
	check(next.calls<old.calls*.67,"evaluate fewer than two-thirds as many source heights across repeat builds")
	check(world._horizon_height_cache.values().all(func(c): return c.size()<=World.HORIZON_HEIGHTS_PER_GROUP),
		"sample history is bounded per group")
	var resident := world._coarse_key(key)
	check(world._horizon_height_cache.has(resident),"fixture warms real source heights around the reported position")
	world._prune_coarse(Vector2i.ZERO,1)
	check(not world._horizon_height_cache.has(resident),"moving far away clears old region samples")
	if failures==0:
		print("CRACKSHOT HORIZON HEIGHT REUSE PASS")
	quit(int(failures>0))
