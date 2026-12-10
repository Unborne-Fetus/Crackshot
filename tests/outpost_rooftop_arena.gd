extends SceneTree
const Arena := preload("res://scripts/commander_arena.gd")
const Commander := preload("res://scripts/commander.gd")

class TestAvatar extends Node3D:
	var active := true
	var health := 100.0
	func take_damage(_damage: float) -> void:
		pass

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		printerr("OUTPOST ROOFTOP ARENA FAIL: ",message)

func hit(room: Arena,a: Vector3,b: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(room.to_global(a),room.to_global(b),1)
	return not room.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _run() -> void:
	var room := Arena.new()
	room.position = Vector3(8,14,-12)
	root.add_child(room)
	room.build("Expanded roof",Color.WHITE,true,0,true)
	room.seals_during_fight = true
	room.set_rooftop_sealed(true)
	var relay := Arena.new()
	relay.position = Vector3(-125,14,30)
	root.add_child(relay)
	relay.build("Ordinary relay",Color.WHITE,true,0)
	relay.seals_during_fight = true
	relay.set_rooftop_sealed(true)
	var avatar := TestAvatar.new()
	root.add_child(avatar)
	var guard := Commander.new()
	guard.configure_commander(0)
	root.add_child(guard)
	guard.set_physics_process(false)
	guard.active=true
	guard.player=avatar
	guard.set_arena_combat(room.global_position.y,room.global_position,room)
	await physics_frame
	await physics_frame
	check(Arena.ENTRY.is_equal_approx(Vector3(0,.10,27)),"ordinary Atlas dropoff unchanged")
	check(room.contains_feet(room.to_global(Vector3(39,0,-51))),"expanded rear corner belongs to the arena")
	check(not room.contains_feet(room.to_global(Vector3(41,0,-51))),"outside edge is not playable arena")
	check(not room.contains_feet(room.to_global(Vector3(39,0,-53))),"outside rear edge is not playable arena")
	check(not room.contains_feet(room.to_global(Vector3(0,0,32.25))),"front boundary remains at z32")
	check(hit(room,Vector3(38,.4,-50),Vector3(38,-1,-50)),"rear extension has real supporting floor")
	check(hit(room,Vector3(39,1,-48),Vector3(42,1,-48)),"wide side is physically bounded")
	check(hit(room,Vector3(35,1,-51),Vector3(35,1,-54)),"rear is physically bounded")
	check(not hit(room,Vector3(5.4-1.23,1.8,30.9),Vector3(5.4-1.23,1.8,34)),"left of center fits through the new lift opening")
	check(not hit(room,Vector3(5.4+1.23,2.39,30.9),Vector3(5.4+1.23,2.39,34)),"right of center fits through the new lift opening")
	check(hit(room,Vector3(5.4,3.2,30.9),Vector3(5.4,3.2,34)),"sealed doorway has a solid overhead header")
	check(hit(room,Vector3(0,1.2,30.9),Vector3(0,1.2,34)) and hit(room,Vector3(11,1.2,30.9),Vector3(11,1.2,34)),"other front spans remain solid")
	check(hit(room,Vector3(39,14,-50),Vector3(39,16,-50)),"sealed roof cap covers the new floor")
	avatar.global_position = room.to_global(Vector3(39,12,-51))
	check(guard._in_live_duel(),"world-owned outpost commander stays engaged at the wide high rear corner")
	avatar.global_position = room.to_global(Vector3(41,12,-51))
	check(not guard._in_live_duel(),"world-owned outpost commander rejects positions beyond the actual side wall")
	var deck_shape := relay.get_node("Deck").find_children("*","CollisionShape3D",false,false)[0] as CollisionShape3D
	var deck := deck_shape.shape as BoxShape3D
	check(deck.size.is_equal_approx(Vector3(60,1,66)),"ordinary relay floor dimensions are identical")
	check(not relay.contains_feet(relay.to_global(Vector3(30,0,-31))),"ordinary relay keeps its old playable bounds")
	check(hit(relay,Vector3(0,1.2,30.9),Vector3(0,1.2,34)),"ordinary relay lock still seals its central entry")
	room.set_rooftop_sealed(false)
	await physics_frame
	await physics_frame
	check(not hit(room,Vector3(5.4,3.2,30.9),Vector3(5.4,3.2,34)),"outpost seal releases after being cleared")
	guard.free()
	room.free()
	relay.free()
	avatar.free()
	if failures == 0:
		print("CRACKSHOT OUTPOST ROOFTOP ARENA PASS: expanded physical deck, continuous bounds, guarded lift opening and unchanged relay")
	quit(0 if failures==0 else 1)
