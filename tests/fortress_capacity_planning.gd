extends SceneTree

const World := preload("res://scripts/open_world.gd")
const District := preload("res://scripts/fortress_district.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures := 0
	var count_samples := 0
	var full_samples := 0
	var planned_tiles := 0
	var limited_tiles := 0
	var slots := 0
	var flat_height := func(_point: Vector2) -> float: return 0.0
	for mode in 2:
		var world := World.new()
		world.expansion_mode = mode
		root.add_child(world)
		var key_hasher:=HashingContext.new()
		key_hasher.start(HashingContext.HASH_SHA256)
		for key: Vector2i in world._fort_cells:
			var indices: Array = world._fort_cells[key]
			for index: int in indices:
				var center := world.site_map(index)
				var origin := world._origin(key)
				var extent := world._cell_extent(key)
				var time := Time.get_ticks_usec()
				var full := District.garrison_sockets(origin,extent,center,index,flat_height)
				full_samples+=Time.get_ticks_usec()-time
				time=Time.get_ticks_usec()
				var capacity := District.garrison_capacity(origin,extent,center,index)
				count_samples+=Time.get_ticks_usec()-time
				planned_tiles+=1
				limited_tiles+=int(capacity==0 or full.size()<100)
				slots+=capacity
				key_hasher.update(var_to_bytes([index,key,full]))
				if capacity!=full.size():
					failures+=1
					printerr("FORTRESS CAPACITY FAIL: ",index," ",key," count ",capacity," full ",full.size())
		for index: int in World.FORT_IDS:
			if world.fort_garrison_size(index)!=int(world._fort_original_counts[index])*World.FORT_DEFENDER_MULTIPLIER:
				failures+=1
				printerr("FORTRESS CAPACITY FAIL: actual runtime reserve changed for ",index)
		print("FORTRESS CAPACITY topology ",mode," socket fingerprint ",key_hasher.finish().hex_encode())
		world.free()
	if planned_tiles<500 or limited_tiles<=0 or slots<planned_tiles:
		failures+=1
		printerr("FORTRESS CAPACITY FAIL: broad fixture did not include interior and clipped blocks")
	print("FORTRESS CAPACITY %d cells, %d available sockets; full arrays %.2fms, count-only %.2fms" % [
		planned_tiles,slots,full_samples*.001,count_samples*.001])
	if failures==0:
		print("CRACKSHOT FORTRESS CAPACITY PASS")
	quit(0 if failures==0 else 1)
