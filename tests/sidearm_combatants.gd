extends SceneTree
const Gear := preload("res://scripts/arsenal.gd")
const Creature := preload("res://scripts/basin_fauna_actor.gd")
const Player := preload("res://scripts/player.gd")
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var actor := Player.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	var combat := Gear.new()
	root.add_child(combat)
	combat.setup(actor,actor.camera)
	combat.set_process(false)
	var animals: Array[CharacterBody3D] = []
	for extent: Array in [[Creature.TERRITORIAL,Creature.State.CHASE],[Creature.DEFENSIVE,Creature.State.ROAM],[Creature.PASSIVE,Creature.State.FLEE]]:
		var target := Creature.new()
		target.configure(extent[0],Vector3(50.0*animals.size(),0,-9),actor)
		root.add_child(target)
		target.set_physics_process(false)
		target.behavior_state = extent[1]
		animals.append(target)
	await physics_frame
	await physics_frame
	for target in animals:
		combat._damage_ray(Vector3(target.global_position.x,.48,0),Vector3.FORWARD,25.0,11.0,1,Color.WHITE,
			12.0,.44,-1,{},Gear.PISTOL_SLOT,false,{},{})
	var ok: bool = animals[0].health==0.0 and animals[1].health>0.0 and animals[1].health<animals[1].max_health \
		and animals[2].health>0.0 and animals[2].health<animals[2].max_health
	if ok:
		print("CRACKSHOT SIDEARM COMBATANTS PASS: direct hit defeats hostile fauna only; ambient wildlife retains ordinary health")
	else:
		printerr("CRACKSHOT SIDEARM COMBATANTS FAIL: ",animals.map(func(target):return target.health))
	quit(int(not ok))
