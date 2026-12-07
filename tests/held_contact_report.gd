extends SceneTree
## v553 marked screenshot shows the approved Breakbeam while sprinting
## down this Basin slope. Sample the real viewmodel after the tuck settles.
const World := preload("res://scripts/open_world.gd")
const Player := preload("res://scripts/player.gd")
const Arsenal := preload("res://scripts/arsenal.gd")
const MARK := Vector3(64.27,8.54,-5919.11)
var faults := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for action: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"jump",&"crouch",&"dash",&"sprint"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world := World.new()
	root.add_child(world)
	world.update_view(MARK,false)
	var player := Player.new()
	root.add_child(player)
	var held := Arsenal.new()
	root.add_child(held)
	held.setup(player,player.camera)
	held.select_weapon(0)
	player.relocate_player(Vector3(64.75,10.09,-5909.29))
	player.rotation.y=deg_to_rad(2.8)
	for tick in 4:
		await physics_frame
	player.velocity=-player.global_basis.z*Player.SPRINT_SPEED
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	var near_samples := 0
	var max_gap := 0.0
	var max_wrist := 0.0
	for tick in 62:
		await physics_frame
		if not player.is_sprinting or not player.is_on_floor() or player.global_position.distance_to(MARK)>4.0:
			continue
		player._process(1.0/60.0)
		held._process(1.0/60.0)
		if not held._view.is_visible_in_tree():
			faults += 1
			continue
		var rig: Dictionary = held._viewmodel_rigs[0]
		if not rig.fitted_support.is_visible_in_tree() or not rig.fitted_firing.is_visible_in_tree():
			faults += 1
			continue
		max_gap=maxf(max_gap,_digit_gap(rig))
		for index in 2:
			var sleeve: MeshInstance3D = held._continuous_sleeves[index]
			var hand: Node3D = rig.offhand if index==0 else rig.firing
			var target := player.camera.to_local(hand.to_global(Vector3(0,-.016,.058)))
			max_wrist=maxf(max_wrist,sleeve.endpoints()[3].distance_to(target))
		near_samples+=1
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	if faults>0 or near_samples<6 or max_gap>=.009 or max_wrist>=.002:
		printerr("CRACKSHOT HELD CONTACT REPORT FAIL: %d samples, prop %.4f m, cuff %.4f m, %d hidden poses"%[near_samples,max_gap,max_wrist,faults])
		quit(1)
		return
	print("CRACKSHOT HELD CONTACT REPORT PASS: %d samples, prop %.4f m, cuff %.4f m"%[near_samples,max_gap,max_wrist])
	quit()

func _digit_gap(rig: Dictionary) -> float:
	var grip: MeshInstance3D = rig.short_grip.get_node("CarbonForegrip")
	var digit: MeshInstance3D = rig.fitted_support.get_node("ContactFinger1")
	var shell := PackedVector3Array()
	for surface in grip.mesh.get_surface_count():
		for vertex: Vector3 in grip.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if absf(vertex.z+.430)<.018:
				shell.append(vertex)
	var gap := INF
	for vertex: Vector3 in digit.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var local := grip.to_local(digit.to_global(vertex))
		for sample: Vector3 in shell:
			gap=minf(gap,local.distance_to(sample))
	return gap
