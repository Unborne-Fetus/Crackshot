extends SceneTree

const Arena := preload("res://scripts/arena.gd")
const Bridge := preload("res://scripts/meridian_twin_skybridge.gd")
var fails := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		fails += 1
		printerr("TWIN KEELS BRIDGE FAIL: ", message)

func _trace(base: Node3D, a: Vector3, b: Vector3, rider: RID) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(base.to_global(a),base.to_global(b),1,[rider])
	return base.get_world_3d().direct_space_state.intersect_ray(ray)

func _walk(base: Node3D, actor: CharacterBody3D, route: Array[Vector3]) -> bool:
	for target in route:
		var reached := false
		var goal := base.to_global(target)
		for _i in 870:
			await physics_frame
			var flat := goal-actor.global_position
			flat.y = 0
			if flat.length()<.28 and absf(actor.global_position.y-goal.y)<.35:
				reached = true
				break
			var drive := flat.normalized()*minf(12.0,flat.length()*22.0)
			actor.velocity = Vector3(drive.x,maxf(actor.velocity.y-.5,-20),drive.z)
			actor.move_and_slide()
		if not reached:
			printerr("Bridge traversal stopped near ",base.to_local(actor.global_position)," while headed to ",target)
			return false
	return true

func _run() -> void:
	var arena := Arena.new()
	root.add_child(arena)
	arena.build()
	arena.set_ai_active(false)
	var base: Node3D = arena.open_world.base
	var bridge: Node3D = base.get_node("TwinKeelSkybridge")
	var actor := CharacterBody3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .32
	capsule.height = 1.72
	var shape := CollisionShape3D.new()
	shape.position.y = .86
	shape.shape = capsule
	actor.floor_snap_length = .30
	actor.collision_layer = 0
	actor.collision_mask = 1
	actor.add_child(shape)
	root.add_child(actor)
	actor.global_position = base.to_global(Vector3(Bridge.PORTAL_X,9.07,-16.8))
	for _i in 5:
		await physics_frame
	var boundaries := 0
	for i in Bridge.ROUTE.size()-1:
		var a := Bridge.ROUTE[i] as Vector3
		var b := Bridge.ROUTE[i+1] as Vector3
		for j in 5:
			var u := (.5+float(j))/5.0
			var side := Vector3(-(b-a).z,0,(b-a).x).normalized()
			var p := a.lerp(b,u)+side*.034
			var deck_hit := _trace(base,p+Vector3.UP*.38,p-Vector3.UP*.36,actor.get_rid())
			var roof_hit := _trace(base,p+Vector3.UP*2.64,p+Vector3.UP*3.40,actor.get_rid())
			_check(deck_hit.get("collider")==bridge.get_node("SkybridgeCollision"),"seamless constructed deck %s hit %s" % [p,deck_hit.get("collider")])
			_check(roof_hit.get("collider")==bridge.get_node("SkybridgeCollision"),"covered ceiling along the whole route %s hit %s" % [p,roof_hit.get("collider")])
			_check(arena.zone_at(base.to_global(p+Vector3.UP*.10))==Arena.RangeId.ATRIUM,"bridge keeps indoor world/room policy")
			# Far enough from either open bend/portal that a normal ray is
			# required to hit glazing instead of leaving through an opening.
			if a.distance_to(b)<12.0 and j in [0,4]:
				continue
			for direction in [-1.0,1.0]:
				var pane := _trace(base,p+Vector3.UP*1.60,p+Vector3.UP*1.60+side*3.0*direction,actor.get_rid())
				_check(pane.get("collider")==bridge.get_node("SkybridgeCollision"),"glazed side really keeps player in %s %s hit %s" % [p,direction,pane.get("collider")])
				boundaries += 1
	var route: Array[Vector3] = []
	for v: Vector3 in Bridge.ROUTE:
		route.append(v)
	route.append(Vector3(-Bridge.PORTAL_X,9,-16.8))
	var from_keel := await _walk(base,actor,route)
	_check(from_keel,"actual standing capsule walks one complete wing-to-wing route")
	if from_keel:
		route.reverse()
		route.append(Vector3(Bridge.PORTAL_X,9,-16.8))
		_check(await _walk(base,actor,route),"whole route walks equally in reverse")
	var floor_batch := bridge.get_node("RecessedFloorCrossbars") as MultiMeshInstance3D
	var prior: Color = floor_batch.multimesh.mesh.material.albedo_color
	base.set_atrium_night(1.0)
	var amber: Color = floor_batch.multimesh.mesh.material.albedo_color
	_check(not amber.is_equal_approx(prior) and amber.r>amber.b,"shared Meridian phase warms the bridge floor")
	if fails==0:
		print("CRACKSHOT TWIN KEELS BRIDGE PASS: both directions, ",boundaries," side traces and warm night crossbars")
	quit(int(fails>0))
