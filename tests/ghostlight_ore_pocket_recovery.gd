extends SceneTree
## Exact Windows route and incidental save coordinate from the trapped report.
const World := preload("res://scripts/open_world.gd")
const Towers := preload("res://scripts/waypoint_towers.gd")
const Player := preload("res://scripts/player.gd")
const START := Vector3(.55,10.52,-6826.80)
const TRAPPED := Vector3(.22,10.34,-6828.14)
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok:bool,label:String) -> void:
	if not ok:
		failures+=1
		printerr("GHOSTLIGHT ORE POCKET FAIL: ",label)

func _frames(count:int) -> void:
	for i in count:
		await physics_frame

func _run() -> void:
	for action:StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world:=World.new()
	world.expansion_mode=1
	root.add_child(world)
	var towers:=Towers.new()
	root.add_child(towers)
	towers.setup(world)
	towers._ghost_hoist_parked_top=true
	towers.update_view(START,true)
	world.update_view(START,false,true)
	var row:Dictionary=towers._items[Towers.GHOSTLIGHT]
	var center:=towers._center(row)
	var tower:StaticBody3D=towers._live[Towers.GHOSTLIGHT]
	var actor:=Player.new()
	actor.active=false
	root.add_child(actor)
	await _frames(8)
	var space:=world.get_world_3d().direct_space_state
	var rescued:=towers.recover_interior_checkpoint(TRAPPED)
	_check(rescued.distance_to(towers._access_point(row))<.10,"recorded underfloor checkpoint returns to the ground landing")
	var ordinary:=center+Vector3(-3.3,Towers.PAD_TOP+.040,10.30)
	_check(ordinary==towers.recover_interior_checkpoint(ordinary),"valid adjacent apron position stays unchanged")
	for sample:Vector3 in [START,TRAPPED]:
		var expected_top:=center.y+Towers.PAD_TOP-Towers.HOIST_SIZE.y-.025
		var start:=Vector3(sample.x,center.y+.40,sample.z)
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(start,sample-Vector3.UP*.75,1,[actor.get_rid()]))
		print("GHOSTLIGHT pocket at ",sample,", support ",hit.get("position")," body ",hit.get("collider"))
		_check(hit.get("collider")==tower and absf((hit.get("position",Vector3.ZERO) as Vector3).y-expected_top)<.007,
			"recorded corner has a solid shallow floor that clears the docked car by 25 mm")
	var gate:StaticBody3D=towers._ghost_hoist.lower
	var cross:=center+Vector3(0,Towers.PAD_TOP+.85,Towers.HOIST_POCKET_FRONT)
	var door:=space.intersect_ray(PhysicsRayQueryParameters3D.create(cross+Vector3.BACK,cross+Vector3.FORWARD,1,[actor.get_rid()]))
	_check(door.get("collider")==gate,"with car upstairs the lower landing gate still blocks entry")
	actor.reset_player(START+Vector3.UP*.075)
	actor.rotation.y=deg_to_rad(-126.7)
	actor.active=true
	Input.action_press(&"move_back")
	await _frames(3)
	_check(absf(actor.global_position.y-(center.y+Towers.PAD_TOP))<.14 and actor.global_position.x<-1.3,
		"live recovery puts the player outside the cage guard on the lower apron")
	await _frames(92)
	Input.action_release(&"move_back")
	print("GHOSTLIGHT exact backward replay ends ",actor.global_position," from ",START)
	_check(actor.is_on_floor() and actor.global_position.distance_to(START)>5.0,"actual player no longer remains beneath the deck against the two waypoint walls")
	actor.free()
	towers.free()
	world.free()
	if failures==0:
		print("CRACKSHOT GHOSTLIGHT ORE POCKET PASS: reported live route and checkpoint recover; shaft gate remains solid")
	quit(int(failures>0))
