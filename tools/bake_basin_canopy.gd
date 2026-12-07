extends SceneTree
const Flora := preload("res://scripts/basin_flora.gd")
class Collector extends "res://scripts/open_world.gd":
	var canopy_labels: Array = Flora.LARGE_NAMES.map(func(n): return n.replace(" ",""))
	var packets: Dictionary = {}
	var capture_only := false

	func _batch(holder: Node3D,label: String,mesh: Mesh,instances: Array,colors: Array=[]) -> void:
		if not capture_only:
			super._batch(holder,label,mesh,instances,colors)
		if label in canopy_labels:
			packets[label] = [instances.duplicate(), colors.duplicate()]
			# _foliage still sets the per-species cull margin on one node.
			if capture_only and not instances.is_empty():
				var placeholder := MultiMeshInstance3D.new()
				placeholder.name = label
				holder.add_child(placeholder)

	func _field_cover(holder: Node3D,key: Vector2i,origin: Vector2,extent: Vector2,enhanced := true,use_resident_grid := true) -> void:
		if not capture_only:
			super._field_cover(holder,key,origin,extent,enhanced,use_resident_grid)

	func _add_natural_formation(holder: Node3D,origin: Vector2,at: Vector2,height: float,kind: int) -> void:
		if not capture_only:
			super._add_natural_formation(holder,origin,at,height,kind)

	func collect_without_generation(key: Vector2i) -> void:
		var p: Vector2 = _origin(key)
		var step: Vector2 = _cell_extent(key) / SUBDIVISIONS
		var r: int = SUBDIVISIONS+1
		# Match original float32 lattice quantization before placements,
		# without generating visuals, road meshes or entry/water/collision.
		var tile := PackedFloat32Array()
		tile.resize(r*r)
		for y in r:
			for x in r:
				var q := p+Vector2(x*step.x,y*step.y)
				tile[y*r+x] = _height_sample(q,_cell(q))
		_terrain_samples[key] = tile
		var holder := Node3D.new()
		capture_only = true
		_foliage(holder,key,p)
		capture_only = false
		holder.free()
		_terrain_samples.erase(key)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var mode:=0
	var reach:=15
	var output:=""
	var first_row:=-999
	var last_row:=999
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--mode="): mode=clampi(arg.trim_prefix("--mode=").to_int(),0,1)
		if arg.begins_with("--reach="): reach=clampi(arg.trim_prefix("--reach=").to_int(),1,100)
		if arg.begins_with("--output="): output=arg.trim_prefix("--output=")
		if arg.begins_with("--first-row="): first_row=arg.trim_prefix("--first-row=").to_int()
		if arg.begins_with("--last-row="): last_row=arg.trim_prefix("--last-row=").to_int()
	if not output.begins_with("/tmp/"):
		printerr("Output must be an isolated /tmp path")
		quit(2)
		return
	var w:=Collector.new()
	w.expansion_mode=mode
	root.add_child(w)
	var center:Vector2i=w._cell(Vector2(0,5250))
	var lo:=Vector2i(maxi(center.x-reach,w._grid_min()),maxi(center.y-reach,w._grid_min()))
	var hi:=Vector2i(mini(center.x+reach,w._grid_max()),mini(center.y+reach,w._grid_max()))
	lo.y=maxi(lo.y,first_row)
	hi.y=mini(hi.y,last_row)
	if hi.y<lo.y:
		w.free()
		quit(2)
		return
	var width:int=hi.x-lo.x+1
	var height:int=hi.y-lo.y+1
	var file:=FileAccess.open(output,FileAccess.WRITE)
	if file==null:
		quit(3)
		return
	file.store_32(0x314c5343) # CSL1
	file.store_16(mode)
	file.store_16(lo.x&65535)
	file.store_16(lo.y&65535)
	file.store_16(width)
	file.store_16(height)
	file.store_16(14)
	for cell in width*height:
		file.store_32(0)
		file.store_16(0)
	var dir_offset:=PackedInt32Array()
	var dir_counts:=PackedInt32Array()
	var total:=0
	var big:=0
	var errors:=0
	var at:=Time.get_ticks_usec()
	for y in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			w.packets.clear()
			w.collect_without_generation(Vector2i(x,y))
			dir_offset.append(file.get_position())
			var count:=0
			for species in w.canopy_labels.size():
				var kind:String=w.canopy_labels[species]
				var rows:Array=w.packets.get(kind,[])
				if rows.is_empty():continue
				for i in rows[0].size():
					var pose:Transform3D=rows[0][i]
					var tint:Color=rows[1][i]
					var size:=pose.basis.get_scale()
					var values:Array[int]=[roundi(pose.origin.x*128.),roundi(-pose.origin.z*128.),
						roundi(size.x*256.),roundi(size.y*256.)]
					for val in values:
						errors+=int(val<0 or val>65535)
						file.store_16(clampi(val,0,65535))
					var yaw:=atan2(pose.basis.z.x,pose.basis.z.z)
					file.store_8(roundi(fposmod(yaw,TAU)*256./TAU)&255)
					file.store_8(species)
					for channel in 4:
						file.store_8(roundi(clampf(tint[channel],0,1)*255.0))
					count+=1
			total+=count
			big=maxi(big,count)
			dir_counts.append(count)
		await process_frame
	var length:=file.get_position()
	file.seek(16)
	for j in dir_offset.size():
		file.store_32(dir_offset[j])
		file.store_16(dir_counts[j])
	file.close()
	var check:=FileAccess.open(output,FileAccess.READ)
	var bytes:=check.get_length()
	check.seek(16)
	var prev:=16+width*height*6
	for i in dir_offset.size():
		var read_offset:=check.get_32()
		var n:=check.get_16()
		errors+=int(read_offset!=prev or n!=dir_counts[i])
		prev=read_offset+n*14
	check.close()
	errors+=int(prev!=bytes)
	print("CANOPY ASSET mode=",mode," grid=",lo," to ",hi," cells=",width*height,
		" trees=",total," max/cell=",big," bytes=",length," bad=",errors," us=",Time.get_ticks_usec()-at)
	quit(int(errors>0 or total<100))

