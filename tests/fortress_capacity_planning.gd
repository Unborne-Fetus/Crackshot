extends SceneTree

const World := preload("res://scripts/open_world.gd")
const District := preload("res://scripts/fortress_district.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var failures := 0
	var count_samples := 0
	var full_samples := 0
	var reserved_samples := 0
	var reserved_slots := 0
	var planned_tiles := 0
	var limited_tiles := 0
	var slots := 0
	var sample_height := func(_point: Vector2) -> float: return sin(_point.x*.114)*4.25+cos(_point.y*.138)*.76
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
				var full := District.garrison_sockets(origin,extent,center,index,sample_height)
				full_samples+=Time.get_ticks_usec()-time
				var reserve := int(world._fort_tile_counts.get(key,0))
				time=Time.get_ticks_usec()
				var prefix := District.reserved_garrison_sockets(origin,extent,center,index,sample_height,reserve)
				reserved_samples+=Time.get_ticks_usec()-time
				reserved_slots+=prefix.size()
				if prefix!=full.slice(0,reserve):
					failures+=1
					printerr("FORTRESS RESERVE FAIL: ",index," ",key," prefix ",prefix.size()," expected ",reserve)
				if planned_tiles%39==0:
					@warning_ignore("integer_division")
					for boundary: int in [0,1,2,3,full.size()/2,full.size()+1]:
						if District.reserved_garrison_sockets(origin,extent,center,index,sample_height,boundary)!=full.slice(0,boundary):
							failures+=1
							printerr("FORTRESS RESERVE FAIL: edge limit ",boundary," at ",key)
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
	if reserved_slots<1000 or planned_tiles<500 or limited_tiles<=0 or slots<planned_tiles:
		failures+=1
		printerr("FORTRESS CAPACITY FAIL: broad fixture did not include interior and clipped blocks")
	print("FORTRESS CAPACITY %d cells, %d available sockets; full arrays %.2fms, count-only %.2fms" % [
		planned_tiles,slots,full_samples*.001,count_samples*.001])
	print("FORTRESS RESERVED PREFIX: %d exact slots, %.2fms across both layouts" % [reserved_slots,reserved_samples*.001])
	if failures==0:
		print("CRACKSHOT FORTRESS CAPACITY PASS")
	quit(0 if failures==0 else 1)
