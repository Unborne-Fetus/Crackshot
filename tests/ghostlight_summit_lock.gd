extends SceneTree

const World := preload("res://scripts/open_world.gd")
const Towers := preload("res://scripts/waypoint_towers.gd")
const Player := preload("res://scripts/player.gd")
const Arena := preload("res://scripts/commander_arena.gd")
const ID := &"basin_relay_16"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	if not ok:
		failures+=1
		printerr("GHOSTLIGHT SUMMIT LOCK FAIL: ",note)

func _step(frames: int) -> void:
	for i in frames:
		await physics_frame

func _blocked(player: Player, room: Arena, at: Vector3, motion: Vector3) -> bool:
	var from := Transform3D(Basis.IDENTITY,room.to_global(at))
	var hit := KinematicCollision3D.new()
	if not player.test_move(from,motion,hit):
		return false
	var body := hit.get_collider() as Node
	return is_instance_valid(body) and body.get_parent().name==&"SummitLockField"

func _run() -> void:
	var world := World.new()
	root.add_child(world)
	var towers := Towers.new()
	root.add_child(towers)
	towers.setup(world)
	var player := Player.new()
	root.add_child(player)
	player.set_physics_process(false)
	player.active = true
	var row: Dictionary = towers._items[ID]
	var entry := towers._challenge_point(row)
	player.global_position = entry
	towers.update_view(entry,true)
	var room := towers._roofs[ID] as Arena
	var crest := towers._center(row)+Vector3(0,towers.summit_height(row)+.025,Towers.HOIST_Z)
	await _step(2)
	_check(room.seals_during_fight and "GHOSTLIGHT" in String(row.title).to_upper(),"target is the reported Ghostlight tower")
	_check(not _blocked(player,room,Vector3(0,.08,30.3),Vector3.BACK*5),"the approach from the hoist dock is open before engagement")
	towers.update_summit_encounter(entry,true)
	var boss: CharacterBody3D = world._commander
	boss.set_physics_process(false)
	await _step(2)
	_check(world.active_relay_room()==room,"crossing threshold starts encounter")
	_check(_blocked(player,room,Vector3(0,.08,30.3),Vector3.BACK*5),"the retreat toward the ore-cage dock hits a physical gate")
	_check(_blocked(player,room,Vector3(0,5.8,30.3),Vector3.BACK*5),"jumping does not bypass the gate")
	_check(_blocked(player,room,Vector3(27,6.4,0),Vector3.RIGHT*5),"jumping over the side parapet hits the field")
	_check(_blocked(player,room,Vector3(0,10,0),Vector3.UP*8),"double jumping or climbing cannot crest the roofless arena")
	player.global_position = crest
	_check(not towers.use_ghost_hoist(player),"the dock control cannot call the hoist during the fight")
	player.global_position = entry
	_check(not _blocked(player,room,Vector3(0,.1,9),Vector3.FORWARD*4),"interior dodge lane remains usable")
	player.health = 0.0
	player.active = false
	await _step(3)
	_check(not world.command_arena_active() and not _blocked(player,room,Vector3(0,.08,30.3),Vector3.BACK*5),
		"death releases the lock before retry")
	player.health = 100.0
	player.active = true
	towers.update_summit_encounter(entry,true)
	world.close_command_arena()
	await _step(3)
	_check(not _blocked(player,room,Vector3(0,.08,30.3),Vector3.BACK*5),"explicit reset also releases the lock")
	towers.update_summit_encounter(entry,true)
	boss = world._commander
	boss.set_physics_process(false)
	boss._arena_stage = 2
	boss._arena_exposed = 2.0
	boss._arena_recovery = 0.0
	boss.health = 1.0
	boss.take_damage(99.0)
	await _step(3)
	_check(ID in towers.pending_ids() and not ID in towers.unlocked_ids() and not world.command_arena_active(),"winning records the defeated guard, ends the fight, and leaves the terminal to activate")
	_check(not _blocked(player,room,Vector3(0,.08,30.3),Vector3.BACK*5),"victory reopens the path to the hoist")
	if failures==0:
		print("CRACKSHOT GHOSTLIGHT SUMMIT LOCK PASS: physical ladder/perimeter/cap and death, reset, victory reopening")
	quit(int(failures>0))
