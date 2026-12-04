extends SceneTree
const FLORA = preload("res://scripts/basin_flora.gd")

## The dummy renderer does not return retained MultiMesh transforms. Audit
## the same transforms sent to the renderer and used to build each tile.
class RecordWorld extends "res://scripts/open_world.gd":
	var safe := true
	var watched := Vector2i(-1,-1)
	var routed := 0
	func _batch(holder: Node3D,label: String,mesh: Mesh,instances: Array,colors: Array=[]) -> void:
		super._batch(holder,label,mesh,instances,colors)
		if watched.x<0 or str(holder.name)!="Frontier_%d_%d"%[watched.x,watched.y]:
			return
		var canopy := label in FLORA.LARGE_NAMES.map(func(n): return n.replace(" ",""))
		var grass := label in FLORA.GROUND_NAMES.map(func(n): return n.replace(" ",""))
		if not (canopy or grass):
			return
		for transform: Transform3D in instances:
			var pos := transform.origin
			var q := _origin(watched)+Vector2(pos.x,-pos.z)
			if not _growth_clearance(q,20.0 if canopy else 9.5):
				safe = false
			if _trail_distance(q,watched)<24.0:
				routed += 1

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world := RecordWorld.new()
	root.add_child(world)
	var found: Dictionary = {}
	var samples := 0
	var all_canopy := 0
	var all_understory := 0
	# The three open cups should not cost more than the former needle
	# mesh. Only the unchanged stalk is allowed to drive collision.
	var censer: Mesh = world._growth_mesh[10]
	var stalk: PackedVector3Array = world._flora_species.trunks[4]
	var failed := censer.get_faces().size()>360*3 or stalk.size()!=96*3 or censer.get_aabb().end.y>1.02
	for y: float in [300.0,1430.0,2930.0,4850.0,7260.0,9100.0]:
		for x: float in [-3350.0,-2650.0,3020.0]:
			var q := Vector2(x,y)
			var key: Vector2i = world._cell(q)
			world.watched=key
			world._ensure_chunk(key)
			var h := world.chunks[key] as Node3D
			var a := int(h.get_meta(&"flora_canopy_count"))
			var b := int(h.get_meta(&"flora_understory_count"))
			var biome := world.biome_at(q)
			if a>0 and b>0:
				found[biome] = true
			all_canopy += a
			all_understory += b
			samples += 1
			if a>10 or b>68:
				failed = true
			world._forget_chunk(key)
			await process_frame
	if found.size()!=6 or all_canopy<60 or all_understory<500 or not world.safe:
		failed=true
	var detail := "%d tiles, %d/6 biomes, %d canopy and %d understory, %d road-adjacent" % [samples,found.size(),all_canopy,all_understory,world.routed]
	if failed:
		printerr("CRACKSHOT BASIN FLORA FAIL: placement, density, or budget mismatch; ",detail)
	else:
		print("CRACKSHOT BASIN FLORA PASS: ",detail)
	quit(int(failed))
