extends SceneTree
const World:=preload("res://scripts/open_world.gd")
var bad:=0
var tracking:=false
var last_usec:=0
var longest_usec:=0
var samples:=0

func _initialize()->void:
	process_frame.connect(_sample_interval)
	call_deferred("_run")

func _sample_interval()->void:
	if tracking:
		var now:=Time.get_ticks_usec()
		longest_usec=maxi(longest_usec,now-last_usec)
		last_usec=now
		samples+=1

func check(ok:bool,message:String)->void:
	if not ok:
		bad+=1
		printerr("WINDOWS ROAD INDEX STARTUP FAIL: ",message)

func _digest(world:Node3D)->String:
	var data := {}
	for key:StringName in World.WEB_INDEX_FIELDS+[
		&"_frontier_highway_pads",&"_frontier_highway_road_ids",
		&"_frontier_highway_stops",&"_frontier_legacy_split",
		&"_frontier_highway_node_count",
	]:
		data[key]=world.get(key)
	var sha := HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(var_to_bytes(data))
	return sha.finish().hex_encode()

func _run()->void:
	var begin := Time.get_ticks_usec()
	var synchronous := World.new()
	synchronous.expansion_mode=1
	root.add_child(synchronous)
	var sync_usec:=Time.get_ticks_usec()-begin
	var original := _digest(synchronous)
	var index_size: int = synchronous.road_network_inputs().roads.size()
	synchronous.free()
	await process_frame
	var staged := World.new()
	staged.expansion_mode=1
	staged.defer_initialization=true
	root.add_child(staged)
	check(not staged.initialized,"no world is advertised before the async index starts")
	last_usec=Time.get_ticks_usec()
	tracking=true
	await staged.initialize(true)
	_sample_interval()
	tracking=false
	check(staged.initialized and staged.map_area_sq_miles()==160 and index_size>80,
		"the Windows expanded frontier, not the compact Web index, loaded")
	check(index_size==staged.road_network_inputs().roads.size() and original==_digest(staged),
		"synchronous and staged layout indices are byte-equivalent")
	check(samples>=8,"heavy route indexing allows multiple view updates")
	print("WINDOWS ROAD INDEX: sync_usec=",sync_usec," staged_largest_slice_usec=",longest_usec," staged_samples=",samples)
	staged.free()
	if bad==0:
		print("CRACKSHOT WINDOWS ROAD INDEX STARTUP PASS")
	quit(int(bad>0))
