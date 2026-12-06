extends SceneTree
const Arena := preload("res://scripts/arena.gd")
const Base := preload("res://scripts/meridian_base.gd")
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _need(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		printerr("CRACKSHOT MERIDIAN SIDE PORTAL FLOOR FAIL: ",label)

func _run() -> void:
	var arena := Arena.new()
	root.add_child(arena)
	arena.build()
	arena.set_process(false)
	arena.set_physics_process(false)
	var base: Node3D = arena.open_world.base
	base.set_physics_process(false)
	var origin := arena._deck_origin
	var count := 0
	for child: Node in arena.get_children():
		if not child is StaticBody3D:
			continue
		var at: float = child.position.x-origin.x
		if absf(at-30.375)>.001 or absf(child.position.y-origin.y+.23)>.001:
			continue
		count += 1
		var collision := child.get_child(0) as CollisionShape3D
		var visual := child.get_child(1) as MeshInstance3D
		var col_half := (collision.shape as BoxShape3D).size.x*.5
		var draw_half := (visual.mesh as BoxMesh).size.x*.5
		var side := signf(at)
		var edge := absf(at+visual.position.x-side*draw_half)
		_need(absf(edge-27.05)<.001,"surface exactly touches Atrium edge without any coplanar overlap")
		var finish: Material = base.side_portal_tread_material() if at<0.0 else base.side_portal_deck_material()
		_need(visual.material_override==finish,"the continuation shares the correct Atrium walking finish")
		if at<0.0:
			var hall_edge := Arena.PRESSURE_HALL_X+Arena.FLOOR_CENTER_Z+Arena.FLOOR_LENGTH*.5
			_need(absf(at+visual.position.x-draw_half-hall_edge)<.001,
				"the west bridge and Pressure Hall no longer draw two floors over the same area")
		_need(is_equal_approx(col_half,3.725) and absf(at)-col_half < 27.05-.39,"original collision overlap stays in place")
	_need(count==1,"one original side link remains for the tutorial")
	if DisplayServer.get_name()!="headless":
		var floor := base.get_node("Station_tread") as MultiMeshInstance3D
		for s: float in [-1.0,1.0]:
			var found := false
			for i in floor.multimesh.instance_count:
				var t := floor.multimesh.get_instance_transform(i)
				if signf(t.origin.x)!=s or absf(t.origin.x)<15.0 or absf(t.origin.z)>.001:
					continue
				var near := absf(t.origin.x)-t.basis.x.length()*.5
				var far := absf(t.origin.x)+t.basis.x.length()*.5
				found = absf(near-4.50)<.001 and far>33.0
				_need(t.origin.y+t.basis.y.length()*.5 < Base.FLOOR_GUIDE_LIP_Y,"tread remains under the raised light lip")
			_need(found,"same inset tread spans the reported floor join all the way to the opposite threshold")
	await physics_frame
	await physics_frame
	var space := arena.get_world_3d().direct_space_state
	for s: float in [1.0]:
		for x: float in [26.39,26.50,26.65,26.85,27.04,27.06,27.45]:
			for z: float in [-5.23,0.0,1.63,5.0]:
				var point := origin+Vector3(s*x,0,z)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*.50,point-Vector3.UP*.30,1))
				_need(not hit.is_empty() and absf(hit.position.y-point.y+.04)<.003 and hit.normal.dot(Vector3.UP)>.999,
					"marked threshold retains smooth physical floor at (%s,%s)" % [s*x,z])
	var link := base.get_node("MeridianLayoutLinks")
	for side in [link.PORT,link.STARBOARD]:
		for i in side.size()-1:
			var point: Vector3 = side[i].lerp(side[i+1],.5)
			var p := base.to_global(point)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.34,p-Vector3.UP*.30,1))
			_need(not hit.is_empty() and absf(hit.position.y-p.y)<.01 and hit.normal.dot(Vector3.UP)>.999,
				"relocated passage retains a smooth physical floor")
	arena.free()
	if failed==0:
		print("CRACKSHOT MERIDIAN SIDE PORTAL FLOOR PASS")
	quit(int(failed>0))
