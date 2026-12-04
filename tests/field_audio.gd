extends SceneTree

const Player := preload("res://scripts/player.gd")
const Guard := preload("res://scripts/enemy.gd")
const Guns := preload("res://scripts/arsenal.gd")
const Sounds := preload("res://scripts/field_audio.gd")
var failed := 0
var strides: Array[StringName] = []

func _initialize() -> void:
	call_deferred("_run")

func check(good: bool, label: String) -> void:
	if not good:
		failed += 1
		printerr("FIELD AUDIO FAIL: ",label)

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func floor_fixture(at: Vector3, name_text: String) -> void:
	var body := StaticBody3D.new()
	body.name = name_text
	body.position = at
	var box := BoxShape3D.new()
	box.size = Vector3(15,1,60)
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	root.add_child(body)

func walk(player: CharacterBody3D, at: Vector3) -> void:
	player.reset_player(at)
	await ticks(23)
	Input.action_press(&"move_forward")
	await ticks(28)
	Input.action_release(&"move_forward")

func _run() -> void:
	Sounds.allow_headless_preview = true
	for action in [&"move_left",&"move_right",&"move_forward",&"move_back",&"crouch",&"jump",&"sprint",&"dash"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	floor_fixture(Vector3(0,-0.5,0),"TerrainCollision")
	floor_fixture(Vector3(20,-0.5,0),"CatwalkSteel")
	var player := Player.new()
	player.position = Vector3(0,0.1,0)
	root.add_child(player)
	player.footstep.connect(func(gait: StringName): strides.append(gait))
	await walk(player,Vector3(0,0.1,0))
	var grit: AudioStreamWAV = player._step_audio.stream
	check(grit==Sounds.sample(&"grit",(player._step_index-1)%4) and not strides.is_empty(),"walking over actual terrain plays a grit step and keeps gameplay step signal")
	await walk(player,Vector3(20,0.1,0))
	var metal: AudioStreamWAV = player._step_audio.stream
	check(metal==Sounds.sample(&"metal",(player._step_index-1)%4) and metal!=grit,"real steel floor changes the triggered footstep sample")
	player.reset_player(Vector3(20,4.2,6))
	await ticks(47)
	check(player.is_on_floor() and player._landing_audio.stream==Sounds.sample(&"land",1) and player._landing_audio.volume_db>-22.0,"a physical fall on steel triggers force-scaled landing")
	var gun := Guns.new()
	root.add_child(gun)
	gun.setup(player,player.camera)
	gun._build_audio(true)
	gun.magazines[0] = 1
	check(gun.reload_weapon() and gun._sound.get_node_or_null("reload")!=null,"actual reload creates release voice")
	gun.tick_timers(float(gun.WEAPONS[0]["reload"])*0.68)
	check(gun._sound.get_node_or_null("shell_seat")!=null and gun._sound.get_node_or_null("seat")!=null and gun._sound.get_node_or_null("close_action")==null,"seat voice follows release without early action close")
	gun.tick_timers(float(gun.WEAPONS[0]["reload"])*0.28)
	check(gun._sound.get_node_or_null("close_action")!=null,"late physical closure emits distinct voice")
	var guard := Guard.new()
	guard.position = Vector3(20,0.02,12)
	guard.player = player
	guard.spawn_delay = 0.04
	guard.active = true
	root.add_child(guard)
	var windup := false
	var pulse := false
	for i in 140:
		await physics_frame
		for node: Node in get_nodes_in_group(&"field_audio_voice"):
			if node is AudioStreamPlayer3D:
				windup = windup or String(node.name).begins_with("FoeWindup")
				pulse = pulse or String(node.name).begins_with("FoePulse")
		if windup and pulse:
			break
	check(windup and pulse,"a guard gaining sight sounds a positional windup and distinct actual discharge")
	if failed==0:
		print("CRACKSHOT FIELD AUDIO PASS: actual surface steps, landing, reload beats and spatial warning/fire")
	for child in root.get_children():
		child.queue_free()
	await ticks(20)
	# The dummy audio driver drains stopped playbacks on real, not fixed, time.
	var deadline := Time.get_ticks_msec()+330
	while Time.get_ticks_msec()<deadline:
		OS.delay_msec(8)
		await process_frame
	quit(failed)
