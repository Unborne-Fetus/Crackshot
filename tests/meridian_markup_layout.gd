extends SceneTree

const Game := preload("res://main.tscn")
const Arena := preload("res://scripts/arena.gd")
const Hub := preload("res://scripts/meridian_twin_keels.gd")
var errors := 0
var samples := 0

func _initialize() -> void:
	call_deferred(&"_run")

func _check(ok: bool, issue: String) -> void:
	if not ok:
		errors += 1
		printerr("MERIDIAN MARKUP FAIL: ", issue)

func _walk(hub: Node3D, actor: CharacterBody3D, route: Array[Vector2], returning: bool) -> bool:
	var datum := Hub.DECK_Y
	for i in range(1, route.size()):
		var from := route[i-1] if not returning else route[route.size()-i]
		var to := route[i] if not returning else route[route.size()-1-i]
		var intervals := maxi(1,ceili(from.distance_to(to)/.33))
		for step in range(intervals+1):
			if i>1 and step==0:
				continue
			var local := from.lerp(to,float(step)/float(intervals))
			var feet := hub.to_global(Vector3(local.x,datum+.07,local.y))
			var ray := PhysicsRayQueryParameters3D.create(feet+Vector3.UP*.07,feet-Vector3.UP*.20,1,[actor.get_rid()])
			var floor := actor.get_world_3d().direct_space_state.intersect_ray(ray)
			if floor.is_empty() or not hub.is_ancestor_of(floor.get("collider")) or absf(floor.position.y-feet.y)>.12 or floor.normal.y<.72:
				printerr("No physical deck at ", local, " return=", returning, ", floor=",floor)
				return false
			if i==1 and step==0:
				actor.global_position=feet
				continue
			var hit := actor.move_and_collide(feet-actor.global_position)
			if hit!=null:
				printerr("Actor blocked at ",hub.to_local(hit.get_position()), " by ", hit.get_collider(), " on route toward ", to, " return=",returning)
				return false
			samples+=1
		if to.y==-35.0 and (to.x==-81.5 or to.x==-91.0):
			# Advance the normal proximity-controlled shutter at its approach point.
			for frame in 24:
				await physics_frame
	return true

func _run() -> void:
	var game := Game.instantiate()
	var test_path := "user://qa_meridian_live_markup_%s" % Time.get_ticks_usec()
	game.campaign_save_path = test_path + ".cfg"
	game.reward_save_path = test_path + ".rewards"
	game.graphics_settings_path = test_path + ".graphics"
	root.add_child(game)
	for i in 18:
		await process_frame
	game.play_button.pressed.emit()
	game._apply_capture_state(1.0,true)
	var arena: Node3D = game.arena
	arena.set_ai_active(false)
	var carrier: Node3D = arena.open_world.base
	var hub: Node3D = carrier._new_hub
	var actor: CharacterBody3D = game.player
	actor.set_physics_process(false)
	await physics_frame
	await physics_frame
	var path := Vector2(hub.HUB_SPAWN.x,hub.HUB_SPAWN.z)
	var museum := Vector2(91,0)
	var middle := Vector2(-79,0)
	var pressure: Array[Vector2] = [path,museum,middle,Vector2(-79,-35),Vector2(-81.5,-35),Vector2(-91,-35)]
	var simulation: Array[Vector2] = [path,museum,middle,Vector2(-79,61),Vector2(-89.5,61),Vector2(-89.5,35)]
	for route: Array in [[pressure, Arena.RangeId.PLATES],[simulation, Arena.RangeId.ROBOTS]]:
		_check(await _walk(hub,actor,route[0],false),"continuous route from arrival into service "+str(route[1]))
		_check(arena.zone_at(actor.global_position)==route[1],"route reaches actual service volume "+str(route[1]))
		_check(await _walk(hub,actor,route[0],true),"route is bidirectional from service "+str(route[1]))
	_check(arena.zone_at(hub.service_anchor(&"TrainingTutorial"))==Arena.RangeId.TUTORIAL,
		"actual tutorial belongs to the same port-side training complex")
	_check(arena.zone_at(hub.service_anchor(&"TrackAccess"))==Arena.RangeId.RACETRACK and hub.lift_landing(hub.to_global(Vector3(-88,Hub.TRACK_Y,0)))==1,
		"live port lift still leads to the upper race landing")
	var legacy := carrier.to_global(Vector3(0,9,-54))
	_check(arena.recover_meridian_room_checkpoint(legacy).distance_to(arena.open_world.spawn_at_base())<.05,
		"old interior checkpoint recovers into the current playable atrium")
	game.queue_free()
	await process_frame
	if errors==0:
		print("CRACKSHOT MERIDIAN MARKUP PASS: ",samples," live capsule steps through starboard gallery and port rooms, active checkpoints")
	quit(int(errors>0))
