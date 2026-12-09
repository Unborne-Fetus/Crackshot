extends SceneTree

const PLAYER := preload("res://scripts/player.gd")
const ARSENAL := preload("res://scripts/arsenal.gd")
const MOTION := preload("res://scripts/traversal_view.gd")
const AMBIENCE := preload("res://scripts/world_ambience.gd")
var failures := 0
var observed: Array[StringName] = []

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT TRAVERSAL SOUNDSCAPE FAIL: ",what)

func _run() -> void:
	for action in [&"move_left",&"move_right",&"move_forward",&"move_back",&"crouch",&"sprint",&"jump",&"dash"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var floor_panel := StaticBody3D.new()
	floor_panel.position.y=-.25
	var hit := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size=Vector3(45,.5,45)
	hit.shape=slab
	floor_panel.add_child(hit)
	root.add_child(floor_panel)
	var player := PLAYER.new()
	player.position.y=.12
	root.add_child(player)
	var gear := ARSENAL.new()
	root.add_child(gear)
	gear.setup(player,player.camera)
	player.traversal_motion.connect(func(tag: StringName,_strength: float,_lean: float): observed.append(tag))
	gear.active = true
	player.active = true
	for i in 8:
		await physics_frame
	check(player.is_on_floor(),"player stands on the physical floor")
	Input.action_press(&"jump")
	await physics_frame
	await physics_frame
	Input.action_release(&"jump")
	check(&"jump" in observed and gear._motion_beat==&"jump","a normal jump dispatches first-person gear movement")
	var first := MOTION.response(&"jump",.08,1.0,0.0)
	var landing := MOTION.response(&"land",.08,1.0,0.0)
	check((first.pos as Vector3).distance_to(landing.pos)>.055,"landing is a distinct compression, not the jump animation replayed")
	for i in 175:
		await physics_frame
		if &"land" in observed:
			break
	check(&"land" in observed and gear._motion_beat==&"land","physical ground contact dispatches the landing beat")
	Input.action_press(&"dash")
	await physics_frame
	await physics_frame
	Input.action_release(&"dash")
	check(&"dash" in observed and gear._motion_beat==&"dash","the actual dash starts the bracing beat")
	var fade := MOTION.response(&"land",MOTION.duration(&"land"),1.0,0.0)
	check((fade.pos as Vector3).is_zero_approx() and (fade.rot as Vector3).is_zero_approx(),"motion eases back to rest")
	# Two ordinary traversal signals may arrive before the previous
	# authored beat settled. The first rendered recovery must not snap.
	player.traversal_motion.emit(&"dash",1.0,1.0)
	var previous := gear._tick_traversal_motion(.061,false)
	player.traversal_motion.emit(&"land",1.0,0.0)
	var first_recovery := gear._tick_traversal_motion(1.0/120.0,false)
	check((previous.pos as Vector3).length()>.10 and (previous.rot as Vector3).length()>.20,
		"supposed interrupted dash was visibly braced")
	check((previous.pos as Vector3).distance_to(first_recovery.pos)<.030
		and (previous.rot as Vector3).distance_to(first_recovery.rot)<.085,
		"an immediate landing begins from the last displayed dash pose instead of snapping")
	var later := gear._tick_traversal_motion(.13,false)
	var authored := MOTION.response(&"land",.13+1.0/120.0,1.0,0.0)
	check((later.pos as Vector3).distance_to(authored.pos)<.0001 and (later.rot as Vector3).distance_to(authored.rot)<.0001,
		"the bridge rejoins the original landing animation without changing its timing")
	var rest := gear._tick_traversal_motion(.40,false)
	check((rest.pos as Vector3).is_zero_approx() and (rest.rot as Vector3).is_zero_approx(),
		"the crossed animation leaves no pose offset")
	gear.input_suspended = true
	gear._process(.03)
	check(gear._motion_beat==&"","interruption clears the active motion")
	var bed := AMBIENCE.new()
	root.add_child(bed)
	bed.set_process(false)
	bed.set_scene(AMBIENCE.Zone.INTERIOR,false)
	check(not bed._lanes[0].voice.playing and not bed._lanes[1].voice.playing, "title preparation never starts ambience")
	bed.set_scene(AMBIENCE.Zone.INTERIOR,true)
	for i in 30:
		bed._process(.016)
		if bed._clips.has(AMBIENCE.Zone.INTERIOR):
			break
	bed._process(.7)
	bed.set_scene(AMBIENCE.Zone.BASIN,true)
	bed._process(.016)
	check(bed._audible_scene==AMBIENCE.Zone.INTERIOR,"old ambience stays audible while the next zone prepares")
	for i in 30:
		bed._process(.016)
		if bed._clips.has(AMBIENCE.Zone.BASIN):
			break
	bed._process(.15)
	var indoor := bed._clips.get(AMBIENCE.Zone.INTERIOR) as AudioStreamWAV
	var outdoor := bed._clips.get(AMBIENCE.Zone.BASIN) as AudioStreamWAV
	check(indoor!=null and outdoor!=null and float(bed._lanes[0].gain)>0 and float(bed._lanes[1].gain)>0,
		"moving between areas crossfades both voices as soon as the next loop is ready")
	if indoor!=null and outdoor!=null:
		check(indoor.data!=outdoor.data and indoor.loop_mode==AudioStreamWAV.LOOP_FORWARD,"the world beds are distinct seamless loop assets")
		check(absi(outdoor.data.decode_s16(0)-outdoor.data.decode_s16(outdoor.data.size()-2))<2600,"loop endpoints transition without a sharp discontinuity")
	bed.set_scene(AMBIENCE.Zone.BASIN,false)
	bed._process(.75)
	check(is_zero_approx(float(bed._lanes[0].gain)) and is_zero_approx(float(bed._lanes[1].gain)),"pause ends both environmental voices")
	if failures==0:
		print("CRACKSHOT TRAVERSAL SOUNDSCAPE PASS: physical animation events, distinct environmental loops, crossfade and pause")
	for node in [bed,gear,player,floor_panel]:
		node.queue_free()
	var deadline := Time.get_ticks_msec()+330
	while Time.get_ticks_msec()<deadline:
		OS.delay_msec(8)
		await process_frame
	quit(0 if failures==0 else 1)
