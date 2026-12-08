extends SceneTree
const World:=preload("res://scripts/open_world.gd")
const Towers:=preload("res://scripts/waypoint_towers.gd")
const Player:=preload("res://scripts/player.gd")
const Arena:=preload("res://scripts/commander_arena.gd")
const WALK_ACTIONS:Array[StringName]=[&"move_left",&"move_right",&"move_forward",&"move_back"]
var failures:=0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok:bool,note:String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT RELAY ROOFTOP PLAN FAIL: ",note)

func _frames(count:int) -> void:
	for i in count:
		await physics_frame

func _step_to(player:Player,target:Vector3) -> bool:
	var reached:=false
	for i in 340:
		await physics_frame
		var relative:=target-player.global_position
		if absf(relative.y)>.9:
			break
		if Vector2(relative.x,relative.z).length()<.56:
			reached=true
			break
		Input.action_press(&"move_left",clampf(-relative.x,0.0,1.0))
		Input.action_press(&"move_right",clampf(relative.x,0.0,1.0))
		Input.action_press(&"move_forward",clampf(-relative.z,0.0,1.0))
		Input.action_press(&"move_back",clampf(relative.z,0.0,1.0))
	for action in WALK_ACTIONS:
		Input.action_release(action)
	return reached

func _run() -> void:
	for action:StringName in WALK_ACTIONS+[&"jump",&"dash",&"crouch",&"sprint",&"run"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action,.1)
	var world:=World.new()
	root.add_child(world)
	var towers:=Towers.new()
	root.add_child(towers)
	towers.setup(world)
	var player:=Player.new()
	root.add_child(player)
	var layouts:Dictionary={}
	for id:StringName in towers._items:
		if id!=Towers.GHOSTLIGHT:
			var layout:=posmod(String(id).hash(),Arena.RELAY_COVER_PLANS.size())
			if not layouts.has(layout):
				layouts[layout]=id
	_check(layouts.size()==3,"three distinct deck arrangements ship through the actual tower roster")
	# This is the completed route and escape pass; the separate combat test
	# replays climb, live armor, reward and terminal progression.
	towers.set_unlocked(layouts.values())
	var signatures:Array[String]=[]
	for layout:int in layouts:
		var id:StringName=layouts[layout]
		var row:Dictionary=towers._items[id]
		towers.update_view(towers._access_point(row),true)
		var roof:Arena=towers._roofs[id]
		var covers:=roof.find_children("BlastCover*","StaticBody3D",false,false)
		_check(covers.size()==6 and roof.has_node("RelayReturnLabel") and roof.has_node("RelayLinkLabel"),"six solid covers plus correctly named destinations")
		var entry:=roof.to_global(Vector3(0,.055,28.8))
		player.relocate_player(entry)
		await _frames(8)
		var profile:=str(covers[0].position,covers[0].rotation.y,covers[2].position,covers[2].rotation.y)
		var old_save_spot:Vector3=covers[0].global_position-Vector3.UP*1.5
		_check(towers.recover_interior_checkpoint(old_save_spot).is_equal_approx(towers._challenge_point(row)+Vector3.UP*.12)
			and towers.recover_interior_checkpoint(entry)==entry,"old rooftop saves crossing new cover recover onto clear deck without moving normal arrival saves")
		_check(profile not in signatures,"roof cover transforms physically differ from the other layouts")
		signatures.append(profile)
		for block:StaticBody3D in covers:
			var center:Vector3=block.global_position
			var across:Vector3=block.global_basis.z*4.0
			var sweep:=PhysicsRayQueryParameters3D.create(center+across,center-across,1,[player.get_rid()])
			_check(world.get_world_3d().direct_space_state.intersect_ray(sweep).get("collider")==block,"angled refuge is backed by its own actual collision")
		for point:Vector3 in [Vector3(0,.05,23),Vector3(-21.7,.05,23),Towers.TERMINAL_SITE+Vector3(0,.05,1.4),
			Vector3(-23.8,.05,22.2),Vector3(-23.7,.05,-13),Vector3(0,.05,-18),
			Vector3(22.7,.05,-18),Vector3(22.7,.05,23),Vector3(0,.05,23),Vector3(0,.05,30.5)]:
			if not await _step_to(player,roof.to_global(point)):
				_check(false,"player can walk terminal access, both flank lanes and ladder return at %s in plan %d from %s"%[point,layout,roof.to_local(player.global_position)])
				break
		_check(roof.contains_feet(player.global_position),"arena extents continue to cover the escape landing")
		_check(towers.landing(id).is_finite(),"the existing waypoint ID still resolves to its summit")
		Input.action_press(&"move_back")
		await _frames(100)
		Input.action_release(&"move_back")
		_check(player.is_ladder_climbing and player.global_position.y<entry.y-2.0
			and not world.command_arena_active(),"the unlocked player can descend the original ladder without restarting the fight")
	if failures==0:
		print("CRACKSHOT RELAY ROOFTOP PLAN PASS: three live layouts, physical cover, continuous walks to terminal and ladder return")
	quit(int(failures>0))
