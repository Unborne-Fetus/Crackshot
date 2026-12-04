extends SceneTree
const PLAYER := preload("res://scripts/player.gd")
const ARSENAL := preload("res://scripts/arsenal.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT FIRST PERSON BODY FAIL: ",label)

func _run() -> void:
	for move: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"jump",&"crouch",&"sprint",&"dash"]:
		if not InputMap.has_action(move):
			InputMap.add_action(move)
	var floor := StaticBody3D.new()
	var zone := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60,1,60)
	zone.shape = box
	zone.position.y = -.5
	floor.add_child(zone)
	root.add_child(floor)
	var player := PLAYER.new()
	root.add_child(player)
	for i in 5:
		await physics_frame
	player._process(.08)
	var body = player._lower_suit
	var boot: MeshInstance3D = body._legs[0].boot
	var torso: MeshInstance3D = body._torso
	_check(body.visible and player.is_on_floor() and body._legs.size()==2,"grounded player has an attached torso and two feet")
	_check(player.get_child_count()>2 and body.find_children("*","CollisionShape3D",true,false).is_empty(),"presentation adds no collision shape")
	_check(not player.camera.is_position_in_frustum(torso.global_position),"body does not block level center view")
	player._apply_look_angles(Vector2(0,deg_to_rad(84)))
	_check(player.camera.is_position_in_frustum(torso.global_position) and player.camera.is_position_in_frustum(boot.global_position),
		"looking down reveals both boot and torso, not only floating arms")
	var guns := ARSENAL.new()
	root.add_child(guns)
	guns.setup(player,player.camera)
	guns.set_process(false)
	guns.set_physics_process(false)
	guns._process(.04)
	for side in [-1,1]:
		var sleeve: MeshInstance3D = guns._continuous_sleeves[0 if side<0 else 1]
		_check(sleeve.visible and sleeve._shoulder.distance_to(player.camera.to_local(player.first_person_shoulder(side)))<.012,
			"lowering the view connects sleeve %s to the visible chest"%side)
	var before := player.position
	var low := INF
	var high := -INF
	Input.action_press(&"move_forward")
	for i in 40:
		await physics_frame
		player._process(.016)
		low = minf(low,boot.position.y)
		high = maxf(high,boot.position.y)
	Input.action_release(&"move_forward")
	_check(player.position.distance_to(before)>2.0 and high-low>.035,
		"moving player drives visible lift from actual traveled gait")
	var stand_y: float = body._pelvis.position.y
	Input.action_press(&"crouch")
	for i in 16:
		await physics_frame
		player._process(.016)
	Input.action_release(&"crouch")
	_check(player.is_crouched and body._pelvis.position.y<stand_y-.24,"crouching lowers and folds the suit")
	player._set_motorcycle_active(true)
	player._process(.016)
	_check(not body.visible,"bike does not show a second on-foot body")
	player._set_motorcycle_active(false)
	player.set_finisher_locked(true)
	player._process(.016)
	_check(not body.visible,"cinematic pose does not duplicate on-foot legs")
	player.set_finisher_locked(false)
	player.relocate_player(Vector3(15,.03,3))
	player._process(.016)
	_check(body.visible and body.global_position.distance_to(player.global_position)<.05,
		"relocation snaps visual feet without leaving a ghost at the old location")
	guns.queue_free()
	player.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT FIRST PERSON BODY PASS: downward silhouette, real gait, crouch, clean cinematic and bike transitions")
	quit(int(failures>0))
