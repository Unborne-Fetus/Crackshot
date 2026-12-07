extends SceneTree
const World := preload("res://scripts/open_world.gd")
const Land := preload("res://scripts/frontier_landscape.gd")
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var w := World.new()
	w.expansion_mode = 1
	root.add_child(w)
	var at := Vector3(0,24,0)
	var proxy := Land.new()
	w._hostile_fort_proxy(proxy,at)
	var poses: Array = proxy.groups[0]
	var has_left := false
	var has_right := false
	for pose: Transform3D in poses:
		if pose.basis.get_scale().y>19.0:
			has_left = has_left or pose.origin.x<-8.0
			has_right = has_right or pose.origin.x>8.0
	var fort: Vector2 = w.site_map(World.GHOSTLIGHT_SITE)
	var group: Vector2i = w._coarse_key(w._cell(fort))
	w._refresh_proxies(w._cell(fort))
	var stop: Node3D = w._proxy_nodes.get(group)
	var ok: bool = poses.size()==6 and has_left and has_right and proxy.solids.is_empty() and not proxy.has_method(&"collision_layer")
	ok = ok and stop!=null and not w.chunks.has(w._cell(fort)) and stop.find_children("*","MultiMeshInstance3D",false,false).size()>0
	ok = ok and stop.find_children("*","StaticBody3D",true,false).is_empty() and stop.find_children("*","Light3D",true,false).is_empty()
	if ok:
		print("CRACKSHOT FORTRESS HORIZON IDENTITY PASS: remote hostile profile, existing batches and no distant collision or lights")
	else:
		printerr("CRACKSHOT FORTRESS HORIZON IDENTITY FAIL: ",poses.size()," ",stop)
	quit(int(not ok))
