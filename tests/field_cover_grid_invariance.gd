extends SceneTree
## Compare the optimized resident lattice against ordinary map sampling
## using actual authored tile grades and all output instance data.
const World := preload("res://scripts/open_world.gd")
const X44 := [Vector2i(44,36),Vector2i(44,37),Vector2i(44,38),Vector2i(44,39),Vector2i(44,40),Vector2i(44,41),Vector2i(44,42)]
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,label: String) -> void:
	if not ok:
		failures+=1
		printerr("FIELD COVER GRID FAIL: ",label)

func _snapshot(holder: Node3D) -> Dictionary:
	var result: Dictionary = {}
	for item: MultiMeshInstance3D in holder.get_children():
		var batch := item.multimesh
		result[item.name]=[batch.buffer,batch.instance_count,batch.visible_instance_count,
			item.visibility_range_end,item.extra_cull_margin]
	return result

func _compare(world: World,key: Vector2i, enhanced: bool) -> void:
	var origin: Vector2 = world._origin(key)
	var extent: Vector2 = world._cell_extent(key)
	var reference := Node3D.new()
	var candidate := Node3D.new()
	var clock := Time.get_ticks_usec()
	world._field_cover(reference,key,origin,extent,enhanced,false)
	var baseline := Time.get_ticks_usec()-clock
	clock = Time.get_ticks_usec()
	world._field_cover(candidate,key,origin,extent,enhanced)
	var elapsed := Time.get_ticks_usec()-clock
	var count := int(reference.get_meta(&"flora_supplement_count",0))
	_check(_snapshot(reference)==_snapshot(candidate) and count==int(candidate.get_meta(&"flora_supplement_count",0)),
		"case %s has identical instance buffers (poses and colors), counts and ranges"%key)
	if world._terrain_samples.has(key):
		_check(count>0,"real terrain case generated field cover")
		print("FIELD COVER GRID ",key," ",count," instances; ordinary ",baseline," us, tile-local ",elapsed," us")
	reference.free()
	candidate.free()

func _run() -> void:
	var world := World.new()
	world.expansion_mode=1
	root.add_child(world)
	await world.initialize(false)
	var keys: Array[Vector2i] = [Vector2i(41,39),Vector2i(79,39),Vector2i(80,39)]
	for key: Vector2i in X44:
		keys.append(key)
	for key in keys:
		_check(world._valid_cell(key),"actual terrain coordinate in selected Windows topology")
		world._ensure_chunk(key)
		_compare(world,key,true)
	var seam := Vector2i(79,39)
	var origin: Vector2 = world._origin(seam)
	var extent: Vector2 = world._cell_extent(seam)
	var edge := origin+extent
	var step := extent/World.SUBDIVISIONS
	var grid: PackedFloat32Array = world._terrain_samples[seam]
	for x: float in [origin.x-.003,origin.x,origin.x+step.x*.37,edge.x-.003,edge.x,edge.x+.003]:
		for y: float in [origin.y-.003,origin.y,origin.y+step.y*.61,edge.y-.003,edge.y,edge.y+.003]:
			var p := Vector2(x,y)
			_check(world._cover_height(p,origin,edge,step,grid)==world._rendered_height(p),
				"both sides of the variable-width tile seam retain the map sampler at %s"%p)
	# Deliberately remove the real resident grid without deleting the
	# holder. Both branches must still agree through the procedural path.
	world._terrain_samples.erase(seam)
	_compare(world,seam,false)
	_check(world._cover_height(origin+step*.2,origin,edge,step,PackedFloat32Array())==
		world._rendered_height(origin+step*.2),"nonresident procedural fallback is preserved")
	world.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT FIELD COVER GRID PASS: exact foliage, independent real sites, seam taps and procedural fallback")
	quit(int(failures>0))
