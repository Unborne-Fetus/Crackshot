extends SceneTree

const Arsenal = preload("res://scripts/arsenal.gd")
const Actor = preload("res://scripts/player.gd")
const Mounts := [&"rocket",&"minigun"]
const LocalBores := [Vector3(0,.052,-.534),Vector3(.047,0,-.263)]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var actor := Actor.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	var arsenal := Arsenal.new()
	root.add_child(arsenal)
	arsenal.setup(actor,actor.camera)
	arsenal.set_physics_process(false)
	arsenal.set_process(false)
	for slot: int in 2:
		arsenal.set_commander_reward(Mounts[slot])
		assert(arsenal.slot==slot)
		var rig: Dictionary = arsenal._viewmodel_rigs[slot]
		var mount: Node3D = rig.reward_mount
		var shell: Node3D = rig.reward_shell
		var stock: Node3D = rig.chassis
		assert(mount.is_visible_in_tree() and not stock.is_visible_in_tree())
		assert(mount.get_parent()==rig.model and shell.get_parent()==mount)
		assert(shell.name==[&"SiegeBore",&"WardenRotor"][slot])
		assert(mount.find_children("*","MeshInstance3D",true,false).size()>=16)
		assert(mount.find_children("*","CollisionObject3D",true,false).is_empty())
		assert(arsenal._barrel_end.global_position.is_equal_approx(shell.to_global(LocalBores[slot])))
		arsenal._model_artist.update_reward_shell(rig,true,PI*.5)
		arsenal._align_reward_muzzle()
		assert(arsenal._barrel_end.global_position.is_equal_approx(shell.to_global(LocalBores[slot])))
		if slot==1:
			assert(absf(shell.rotation.z-PI*.5)<.0001)
			assert(mount.get_node("WardenMotorHousing").rotation.z==0)
		arsenal.set_commander_reward(&"")
		assert(stock.is_visible_in_tree() and not mount.is_visible_in_tree())
	arsenal.free()
	actor.free()
	print("CRACKSHOT REWARD VISUALS PASS: separate mesh mounts; stock hides/restores; both bores track live visual origins")
	quit(0)
