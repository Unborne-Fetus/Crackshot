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
	var kept := _ray(w,eye,-Basis(Vector3.UP,yaw+deg_to_rad(28.0)).z)
	var remaining := kept.get("collider") as Node
	check(remaining!=null and String(remaining.name).contains("MeridianPromenadeCollision"),
		"the kiosk in the other row remains solid")
	var hub: Node3D = w.chunks[w._cell(w.HUB_MAP)].get_node("MERIDIAN_EXCHANGE")
	check(hub.has_node("NorthernPromenade") and w.POIS[w.HUB_SITE][0]=="MERIDIAN EXCHANGE",
		"named Exchange and north approach remain intact")
	if failed==0:
		print("CRACKSHOT MARKED MAP PASS: four fully paved approaches and only the two mapped anonymous kiosks removed")
	quit(int(failed>0))
