extends SceneTree
const ARENA := preload("res://scripts/arena.gd")
const LINKS := preload("res://scripts/meridian_layout_links.gd")
const SKYWAY := preload("res://scripts/meridian_racetrack.gd")

var errors := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, issue: String) -> void:
	if not ok:
		errors += 1
		printerr("MERIDIAN MARKUP FAIL: ",issue)

func _walk(base: Node3D, actor: CharacterBody3D, route: Array) -> bool:
	for point: Vector3 in route:
		var reached := false
		var goal := base.to_global(point)
		for i in 1000:
			await physics_frame
			var delta := goal-actor.global_position
			if Vector2(delta.x,delta.z).length()<.23 and absf(delta.y)<.20:
				reached = true
				break
			var flat := Vector3(delta.x,0,delta.z).limit_length(1.0)*10.0
			actor.velocity = Vector3(flat.x,maxf(-15.0,actor.velocity.y-.62),flat.z)
			actor.move_and_slide()
		if not reached:
			printerr("Travel stalled at ",base.to_local(actor.global_position)," aiming for ",point)
			for j in actor.get_slide_collision_count():
				var impact := actor.get_slide_collision(j)
				printerr("LINK HIT ",impact.get_collider()," local=",base.to_local(impact.get_position())," normal=",impact.get_normal())
			return false
	return true

func _run() -> void:
	var arena := ARENA.new()
	root.add_child(arena)
	arena.build()
	arena.set_ai_active(false)
	var base: Node3D = arena.open_world.base
	var actor := CharacterBody3D.new()
	actor.collision_layer = 0
	actor.collision_mask = 1
	actor.floor_snap_length = .25
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .30
	capsule.height = 1.72
	collider.position.y = .86
	collider.shape = capsule
	actor.add_child(collider)
	root.add_child(actor)
	for side in 2:
		var route: Array = LINKS.PORT.duplicate() if side==0 else LINKS.STARBOARD.duplicate()
		var x := -8.46 if side==0 else 8.46
		actor.global_position = base.to_global(Vector3(x,9.06,-18.1))
		actor.velocity = Vector3.ZERO
		await physics_frame
		route.append(Vector3(-36,9.04,-42) if side==0 else Vector3(94,9,-38))
		_check(await _walk(base,actor,route), "continuous Atrium connection for side "+str(side))
		var zone := ARENA.RangeId.PLATES if side==0 else ARENA.RangeId.ATRIUM
		_check(arena.zone_at(actor.global_position)==zone, "leads into the intended playable room")
		route.reverse()
		route.append(Vector3(x,9,-18.1))
		_check(await _walk(base,actor,route),"room connection is bidirectional "+str(side))
	_check(arena.zone_at(arena.foundry_room.to_global(Vector3(0,.1,0)))==ARENA.RangeId.ROBOTS,"real Foundry is classified under the port keel")
	_check(base.to_local(arena.foundry_room.global_position).x<0 and base.to_local(arena.hall_room.global_position).x<0
		and base.to_local(arena.tutorial_room.to_global(Vector3(0,.08,-48))).x<0,"working training rooms occupy port, not the old starboard wing")
	_check(SKYWAY.LOWER.x<0.0,"the physical lift is mounted to port")
	var old_room := arena.to_global(arena._deck_origin+Vector3(-70,.09,0))
	var moved := arena.recover_meridian_room_checkpoint(old_room)
	_check(arena.zone_at(moved)==ARENA.RangeId.PLATES and moved.distance_to(old_room)>80.0,"old starboard room save appears in the matching port room")
	var old_lift := base.to_global(Vector3(13,37.01,-21.95))
	var landing := base.to_local(arena.recover_meridian_room_checkpoint(old_lift))
	_check(landing.x<0.0 and landing.y<10.0,"old lift save uses a fixed port landing")
	if errors==0:
		print("CRACKSHOT MERIDIAN MARKUP PASS: playable port training and starboard museum routes, port lift, compatible checkpoints")
	quit(int(errors>0))
