extends SceneTree
const Game := preload("res://main.tscn")
const Hub := preload("res://scripts/meridian_twin_keels.gd")
const POINT := Vector3(-6.59,87.95,-5342.52)
var faults := 0
func _initialize() -> void: call_deferred(&"_run")
func check(p: bool, detail: String) -> void:
	if not p:
		faults+=1
		printerr("CRACKSHOT RAMP UNDERSIDE FAIL: ",detail)
func _run() -> void:
	var game = Game.instantiate()
	root.add_child(game)
	await process_frame
	var world = game.arena.open_world
	world.update_view(POINT,false)
	var hub: Node3D = world.base._new_hub
	var rider: CharacterBody3D = game.player
	await physics_frame
	for height: float in [0.0,.02,.06]:
		for degrees in range(0,360,30):
			var at := Transform3D(Basis.IDENTITY,POINT+Vector3.UP*height)
			var hit := KinematicCollision3D.new()
			var motion := Vector3.FORWARD.rotated(Vector3.UP,deg_to_rad(float(degrees)))*1.4
			var blocked := rider.test_move(at,motion,hit,.006,true)
			if blocked and hit.get_normal().y>.88 and hit.get_travel().length()<.025:
				# Report position is rounded to centimetres. Resolve only the
				# ordinary initial floor overlap before replaying the same input.
				at.origin += Vector3.UP*maxf(.014,hit.get_travel().y+.007)
				blocked = rider.test_move(at,motion,hit,.002,false)
			var along := hit.get_travel().dot(motion.normalized()) if blocked else motion.length()
			check(along>1.20,"recorded Basin feet can move out at %d degrees and %.2f m"%[degrees,height])
	var space := hub.get_world_3d().direct_space_state
	for side: float in [-1.0,1.0]:
		for fraction: float in [.24,.48,.72]:
			var top := hub.to_global(hub.dry_ramp_foot().lerp(Hub.ARRIVAL_THRESHOLD,fraction)+Vector3(side*6.22,-.08,0))
			var query := PhysicsRayQueryParameters3D.create(top+Vector3.UP*.30,top-Vector3.UP*.20,1)
			var omitted: Array[RID] = []
			var hit: Dictionary = {}
			for attempt in 6:
				query.exclude=omitted
				hit=space.intersect_ray(query)
				if hit.is_empty() or String(hit.collider.name).begins_with("ArrivalRampMetalShoulder"):
					break
				omitted.append(hit.rid)
			check(not hit.is_empty() and String(hit.collider.name).begins_with("ArrivalRampMetalShoulder") and hit.normal.y>.60,
				"top shoulder still supports players at "+str([side,fraction]))
	game.queue_free()
	await process_frame
	if faults==0:print("CRACKSHOT RAMP UNDERSIDE PASS: exact marked feet travel and six top contact checks")
	quit(int(faults>0))
