extends SceneTree

const Arena := preload("res://scripts/commander_arena.gd")
const World := preload("res://scripts/open_world.gd")
const Player := preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool,note: String) -> void:
	if not ok:
		failures+=1
		printerr("GHOSTLIGHT ARENA SHIFT FAIL: ",note)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func sees_shutter(room: Node3D,x: float) -> bool:
	var ray:=PhysicsRayQueryParameters3D.create(room.to_global(Vector3(x,1.2,5)),room.to_global(Vector3(x,1.2,1)),1)
	var hit:=room.get_world_3d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and String(hit.collider.name).begins_with("RetractableShield")

func _run() -> void:
	var world:=World.new()
	world.defer_initialization=true
	root.add_child(world)
	var room:=Arena.new()
	room.position.y=104
	room.ghostlight_foundry=true
	room.seals_during_fight=true
	world.add_child(room)
	room.build("Ghostlight",Color.CORAL,true)
	var player:=Player.new()
	root.add_child(player)
	player.set_physics_process(false)
	player.position=room.to_global(Vector3(-9,.09,3))
	expect(world.begin_relay_rooftop(room,2,255.,func(): pass),"actual relay encounter binds the deck")
	var boss:=world._commander
	boss.set_physics_process(false)
	await frames(4)
	expect(not sees_shutter(room,-9) and not sees_shutter(room,9),"full health preserves the original open layout")
	boss.health=boss.max_health*.50
	await frames(10)
	expect(room._phase_started and room._phase_guides[0].visible and not sees_shutter(room,9),"the deck visibly warns before rising")
	await frames(110)
	expect(not sees_shutter(room,-9) and sees_shutter(room,9) and not sees_shutter(room,0),
		"an occupied shutter waits while the clear one becomes real cover; the center stays open")
	player.position=room.to_global(Vector3(0,.1,15))
	await frames(49)
	expect(sees_shutter(room,-9) and sees_shutter(room,9),"the paused shutter rises once that space clears")
	world.close_command_arena()
	await frames(3)
	expect(not sees_shutter(room,-9) and not sees_shutter(room,9),
		"ending or retrying resets the original geometry and collision")
	if failures==0:
		print("CRACKSHOT GHOSTLIGHT ARENA SHIFT PASS: phase warning, two changing cover lanes, actor clearance, real collision and reset")
	quit(int(failures>0))
