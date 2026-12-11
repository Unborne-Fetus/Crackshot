extends SceneTree
const LadderPitch := preload("res://tests/ladder_pitch_regression.gd")

const World := preload("res://scripts/open_world.gd")
const Towers := preload("res://scripts/waypoint_towers.gd")
const Player := preload("res://scripts/player.gd")
const Arsenal := preload("res://scripts/arsenal.gd")
const Clips := preload("res://scripts/finishers.gd")
var failed := 0

func _initialize() -> void:
	_run.call_deferred()

func expect(ok: bool,issue: String) -> void:
	if not ok:
		failed+=1
		printerr("RELAY CLIMB HANDS FAIL: ",issue)

func _run() -> void:
	for action: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"dash",&"jump",&"aim"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world := World.new()
	root.add_child(world)
	var towers := Towers.new()
	root.add_child(towers)
	towers.setup(world)
	# The player-facing label is Relay 21; its persistent atlas ID is 25.
	const RELAY := &"basin_relay_25"
	const REPORT_FEET := Vector3(4360,73.36,-9118.19)
	if not towers._items.has(RELAY):
		printerr("Relay 21 missing")
		quit(1)
		return
	var row: Dictionary = towers._items[RELAY]
	var base := towers._center(row)
	towers.update_view(base)
	var tower: StaticBody3D = towers._live[RELAY]
	var ladder := tower.get_node("RelayLadder") as Marker3D
	expect(absf(REPORT_FEET.x-ladder.global_position.x)<.02
		and absf(REPORT_FEET.z-ladder.global_position.z)<.02,"reproduce the marked report ladder, not a nearby relay")
	LadderPitch.check_pitch(ladder,expect)
	var rung_mesh := tower.get_node("LadderRungs") as MultiMeshInstance3D
	expect(int(ladder.get_meta(&"rung_count"))==rung_mesh.multimesh.instance_count,
		"rung spacing and count belong to the actual Relay 21 ladder geometry")
	var player := Player.new()
	root.add_child(player)
	player.relocate_player(REPORT_FEET+Vector3(0,0,.13))
	var gun := Arsenal.new()
	root.add_child(gun)
	gun.setup(player,player.camera)
	gun.set_process(false)
	gun.set_physics_process(false)
	Input.action_press(&"move_forward")
	for i in 33:
		await physics_frame
		gun._process(1.0/60.0)
	expect(player.relay_ladder_for_pose()==ladder and player.ladder_climb_axis>.8,
		"real forward input mounts and climbs the reported relay")
	expect(not gun._view.visible and gun._grab_glove.visible and gun._melee_palm.visible,
		"weapon is stowed and both articulated gloves reach the nearby ladder")
	var left_before := gun._grab_glove.position
	var climb_phase: float = gun._climb_phase
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	await physics_frame
	await physics_frame
	gun._process(1.0/60.0)
	expect(player.ladder_climb_axis<-.8 and wrapf(gun._climb_phase-climb_phase,-.5,.5)<0.0,
		"real reverse input winds the same hand cycle backward")
	expect(gun._grab_glove.position.distance_to(left_before)<.15,
		"the reaching glove does not teleport on direction reversal")
	Input.action_release(&"move_back")
	for i in 24:
		await physics_frame
		gun._process(1.0/60.0)
	expect(is_equal_approx(gun._ladder_rest_blend,1.0),"hands settle, rather than freezing halfway through an air reach")
	for i in 2:
		var hand: Node3D = gun._grab_glove if i==0 else gun._melee_palm
		var current := ladder.to_local(hand.global_position)
		var rung_origin: Vector3 = ladder.get_meta(&"rung_origin")
		var index := roundi((current.y+.066-rung_origin.y)/float(ladder.get_meta(&"rung_spacing")))
		# Dummy headless renderer does not return uploaded MultiMesh transforms.
		var built := Vector3(0,.24+float(index)*.43,Towers.LADDER_Z)
		var local_mesh := ladder.to_local(tower.to_global(built))
		expect(absf(current.y+.066-local_mesh.y)<.004 and absf(current.z-.098-local_mesh.z)<.004,
			"settled wrist is physically parked just under one actual rung")
		var fingers: Array = gun._grab_fingers if i==0 else gun._palm_fingers
		expect(fingers.size()==4 and fingers[0].rotation.x>.48,"all fingers on both hands curl around the rung")
	player.set_process(false)
	var world_left := gun._grab_glove.global_position
	var neutral := player.camera.global_transform
	player.camera.global_basis = neutral.basis*Basis.from_euler(Vector3(.15,.22,0))
	gun._process(.06)
	expect(gun._grab_glove.global_position.distance_to(world_left)<.006,
		"moving the camera while stationary does not drag the planted hand away")
	player.camera.global_basis = neutral.basis*Basis(Vector3.UP,PI)
	gun._process(.06)
	expect(not gun._grab_glove.visible and not gun._melee_palm.visible and not gun._view.visible,
		"looking back never stretches out-of-frame arms across the front")
	player.camera.global_transform = neutral
	player._ladder_dismounting = true
	for i in 12:
		gun._process(1.0/60.0)
	expect(not gun._grab_glove.visible and not gun._melee_palm.visible and gun._view.visible,
		"crest release fades the climb out and returns the weapon")
	player._leave_relay_ladder()
	gun._finisher_style=5
	gun._melee_elapsed=Arsenal.MELEE_IMPACT
	gun._process(.02)
	expect(gun._melee_palm.visible and is_equal_approx(gun._palm_fingers[0].rotation.x,-.10),
		"open palm finisher never inherits ladder finger curl")
	if failed==0:
		print("CRACKSHOT RELAY CLIMB HANDS PASS: real Relay 21 climb, rung contact, symmetrical grip, camera independence, clean dismount")
	quit(int(failed>0))
