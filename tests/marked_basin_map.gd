extends SceneTree
const World := preload("res://scripts/open_world.gd")
const Paint := preload("res://scripts/frontier_crossroads.gd")
const HubView := Vector3(-19.6,87.95,-5377.21)
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		failed += 1
		printerr("CRACKSHOT MARKED MAP FAIL: ",reason)

func _ray(world: Node3D,start: Vector3,direction: Vector3) -> Dictionary:
	return world.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(start,start+direction*100,1))

func _run() -> void:
	var w := World.new()
	root.add_child(w)
	w.base.rotation.y = PI # Match Arena’s north-facing station placement.
	var at := w.EAST_LEDGE_CROSSING
	var key := w._cell(at)
	w._ensure_chunk(key)
	w._set_collision(key,true)
	var view := w.chunks[key].get_node("EastLedgeIntersectionMarkings") as MeshInstance3D
	check(w._paint_junction_for_cell(key)>=0 and view.mesh.get_surface_count()==1
		and view.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"crossroads have one compact paint mesh without shadows")
	var faces := view.mesh.get_faces()
	check(faces.size()<=360 and faces.size()>=300,
		"authored crossings, guide dashes, stop bars and arrows fit the visual budget")
	for vertex: Vector3 in faces:
		var actual := view.to_global(vertex)
		var sample := w._map(actual)
		var foot := w._rendered_height(sample)
		check(w.road_supports_travel(w._world(sample,foot)) and
			absf(actual.y-foot-Paint.PAINT_LIFT)<.004,
			"each painted point contacts the existing road, not an added collision surface")
	var lim := w._cell(w._map(HubView))
	for y in range(-1,2):
		for x in range(-1,2):
			var tile := lim+Vector2i(x,y)
			w._ensure_chunk(tile)
			w._set_collision(tile,true)
	await physics_frame
	await physics_frame
	var eye := HubView+Vector3.UP*1.66
	var yaw := deg_to_rad(-52.4)
	for angle: float in [-14.0,14.0]:
		var old_distance := .44 if angle<0.0 else .58
		var prior_kiosk := _ray(w,eye,-Basis(Vector3.UP,yaw+deg_to_rad(angle)).z*old_distance)
		var collider := prior_kiosk.get("collider") as Node
		check(collider==null or not String(collider.name).contains("MeridianPromenadeCollision"),
			"the two opposite-side kiosks are absent at their exact marked depths")
	# The new marker's camera showed the former gantry and spindle, not
	# the floating station behind the camera. Their previous exact
	# collision hits must now be open air, above the existing through-lane.
	var origin := Vector3(-5.37,89.61,-5348.03)
	for point: Vector3 in [Vector3(-8.80,94.42,-5358.12),Vector3(-2.42,103.79,-5374.74),
			Vector3(3.36,99.00,-5380.65)]:
		var hit := _ray(w,origin,(point-origin)*.0104)
		check(hit.is_empty() or hit.collider.name!=&"MeridianPromenadeCollision","the marked line of sight is clear of the old yard structure at "+str(point))
	var apron := w.base.to_global(Vector3(0.0,w.MeridianBase.RAMP_FOOT.y,w.MeridianBase.RAMP_APRON_END-2.5))
	check(not w.road_supports_travel(apron),"the short indexed road slice is gone beneath the apron")
	# Test both ends of the live ramp-to-promenade interface, rather
	# than requiring the replaced pre-Twin-Keels structural receiver name.
	var station: Node3D = w.base._new_hub
	var foot: Vector3 = station.dry_ramp_foot()
	for x: float in [-4.6,0.,4.6]:
		for offset: float in [-.35,.12,1.0]:
			var sample := station.to_global(foot+Vector3(x,0,offset))
			var hit := _ray(w,sample+Vector3.UP*.36,-Vector3.UP*.006)
			var expected := &"SlopingArrivalLaneBody" if offset<0.0 else &"MeridianPromenadeCollision"
			check(not hit.is_empty() and hit.collider.name==expected and absf(hit.position.y-sample.y)<.38,
				"the current structural ramp joins the named promenade across the full lane")
	for z: float in [71.0,92.0,97.0,110.0,169.0,178.0]:
		var spot := w._world(w.HUB_MAP+Vector2(0,z),apron.y+.25)
		var lane := _ray(w,spot+Vector3.UP*2.0,-Vector3.UP*.03)
		check(not lane.is_empty() and lane.collider.name in [&"MeridianPromenadeCollision",&"TerrainCollision"] and absf(lane.position.y-apron.y)<.36,
			"grounded through-lane preserved at station %.1f"%z)
	var hub: Node3D = w.chunks[w._cell(w.HUB_MAP)].get_node("MERIDIAN_EXCHANGE")
	check(hub.has_node("NorthernPromenade") and w.POIS[w.HUB_SITE][0]=="PROVIDENCE 3 EXCHANGE",
		"named Exchange and north approach remain intact")
	if failed==0:
		print("CRACKSHOT MARKED MAP PASS: four fully paved approaches and the named Meridian approach retained")
	quit(int(failed>0))
