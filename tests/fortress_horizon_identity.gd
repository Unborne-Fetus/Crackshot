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
	var carrier := Land.new()
	w._meridian_horizon_proxy(carrier,at)
	var origin := at+World.MeridianBase.NEW_HUB_OFFSET+Vector3.UP*World.MeridianBase.FLIGHT_RISE
	var carrier_poses: Array = carrier.groups[0]
	var carrier_ok: bool = carrier_poses.size()==5 and carrier.groups[1].is_empty() and carrier.solids.is_empty()
	if carrier_ok:
		var expected_offsets: Array[Vector3] = [Vector3(-91,7,0),Vector3(-91,15,0),Vector3(91,7,0),Vector3(91,15,0),Vector3(0,12,0)]
		var expected_sizes: Array[Vector3] = [Vector3(50,8,196),Vector3(36,6,112),Vector3(50,8,196),Vector3(36,6,112),Vector3(182,4,9)]
		for i in 5:
			var pose: Transform3D = carrier_poses[i]
			carrier_ok = carrier_ok and pose.origin.is_equal_approx(origin+expected_offsets[i])
			carrier_ok = carrier_ok and pose.basis.get_scale().is_equal_approx(expected_sizes[i])
		carrier_ok = carrier_ok and carrier.tints[0]==[Land.STEEL,Land.SLATE,Land.STEEL,Land.SLATE,Land.OXIDE]
	# Exercise the actual proxy exclusion path in both directions. The
	# underlying cell's residency must not override carrier visibility.
	var hub_cell: Vector2i = w._cell(World.HUB_MAP)
	var hub_group: Vector2i = w._coarse_key(hub_cell)
	var hub_rows: Array = w._proxy_bins.get(hub_group,[])
	var hub_row := -1
	for i in hub_rows.size():
		if int(hub_rows[i][2])==0 and int(hub_rows[i][1])==World.HUB_SITE:
			hub_row=i
	carrier_ok = carrier_ok and hub_row>=0 and is_instance_valid(w.base)
	if hub_row>=0 and is_instance_valid(w.base):
		for show_ship: bool in [true,false,true]:
			w._update_party_ship_visibility(0.0 if show_ship else 1.0e12)
			w._refresh_proxies(hub_cell,{hub_group:true})
			var exclusions: Array = w._proxy_exclusions.get(hub_group,[])
			carrier_ok = carrier_ok and w.base.visible==show_ship and exclusions.has(hub_row)==show_ship
	if not carrier_ok:
		printerr("MERIDIAN HORIZON FAIL: muted five-piece silhouette or carrier visibility handoff")
	ok = ok and carrier_ok
	if ok:
		print("CRACKSHOT FORTRESS HORIZON IDENTITY PASS: remote hostile profile, muted Meridian silhouette, mutually exclusive carrier handoff and no distant collision or lights")
	else:
		printerr("CRACKSHOT FORTRESS HORIZON IDENTITY FAIL: ",poses.size()," ",stop)
	quit(int(not ok))
