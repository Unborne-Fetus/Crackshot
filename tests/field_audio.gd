extends SceneTree
const BodyRain := preload("res://tests/body_rain_regression.gd")
const BodyVisibility := preload("res://tests/body_visibility_regression.gd")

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

func power(clip: AudioStreamWAV, from_seconds: float, until_seconds: float) -> float:
	var step := 5 # broad energy measure; no fragile exact waveform hash
	var start := floori(from_seconds*clip.mix_rate)
	var end := mini(floori(until_seconds*clip.mix_rate),clip.data.size()/2)
	var energy := 0.0
	var count := 0
	for i in range(start,end,step):
		var value := clip.data.decode_s16(i*2)/32768.0
		energy += value*value
		count += 1
	return energy/maxi(1,count)

func color_ratio(clip: AudioStreamWAV, from_seconds: float = 0.0, until_seconds: float = .125) -> float:
	var level := 0.0
	var derivative := 0.0
	var previous := 0.0
	for i in range(floori(from_seconds*clip.mix_rate),mini(clip.data.size()/2,floori(until_seconds*clip.mix_rate))):
		var value := clip.data.decode_s16(i*2)/32768.0
		level += value*value
		derivative += pow(value-previous,2.0)
		previous = value
	return derivative/maxf(0.00001,level)

func onset_edge(clip: AudioStreamWAV) -> float:
	var samples := clip.data
	var count := floori(.008*clip.mix_rate)
	var previous := 0.0
	var total := 0.0
	for i in count:
		var current := samples.decode_s16(i*2)/32768.0
		total += pow(current-previous,2)
		previous = current
	return total/maxi(count,1)

func wall_fixture(at: Vector3, material_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = material_name
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(9,5,0.5)
	shape.shape = box
	body.add_child(shape)
	root.add_child(body)
	return body

func materials() -> Array[StringName]:
	var found: Array[StringName] = []
	for node in get_nodes_in_group(&"field_audio_material_voice"):
		if not found.has(node.name):
			found.append(node.name)
	return found

func _listen_to_fired_rounds() -> void:
	# Steady fire fixture uses the real Arsenal route and real collision, not
	# direct sample calls masquerading as functionality.
	var shooter := Player.new()
	shooter.position = Vector3(44,0,0)
	root.add_child(shooter)
	shooter.set_physics_process(false)
	shooter.set_process(false)
	shooter.camera.global_position = Vector3(44,1.5,0)
	var gun := Guns.new()
	root.add_child(gun)
	gun.setup(shooter,shooter.camera)
	gun._build_audio(true)
	var wall := wall_fixture(Vector3(44,1.4,-9),"SteelTrialPanel")
	await ticks(4)
	check(gun.fire_weapon(),"real Breakbeam fire accepted")
	var shot: AudioStreamPlayer = gun._sound.get_node_or_null("scatter")
	check(shot!=null and shot.stream==Sounds.sample(&"scatter"),"shotgun renders its heavy report from the real fire path")
	check(get_node_count_in_group(&"field_audio_material_voice")==1 and materials()==[&"hit_metal"],"a close shotgun hitting steel plays one positional steel ring, not one per pellet")
	wall.queue_free()
	# Clear prior steel voice to inspect the replacement material clearly.
	for voice in get_nodes_in_group(&"field_audio_material_voice"):
		voice.queue_free()
	var grit_wall := wall_fixture(Vector3(44,1.4,-9),"TerrainFace")
	await ticks(4)
	gun.select_weapon(2)
	gun._equip_remaining=0.0
	check(gun.fire_weapon(),"real Blondie sidearm fire accepted")
	var pivot: AudioStreamPlayer = gun._sound.get_node_or_null("pistol")
	check(pivot!=null and shot!=null and pivot.stream!=shot.stream and pivot.volume_db>=shot.volume_db-2.0 and pivot.volume_db<=shot.volume_db,"sidearm bang has its own waveform and sits near shotgun level")
	check(materials()==[&"hit_grit"],"terrain impact replaces steel ring with a dust cue")
	grit_wall.queue_free()
	gun.select_weapon(3)
	gun._equip_remaining=0.0
	check(gun.fire_weapon(),"real Farline fire accepted")
	var sniper: AudioStreamPlayer = gun._sound.get_node_or_null("long")
	check(sniper!=null and sniper.stream==Sounds.sample(&"long") and sniper.stream!=shot.stream,
		"the Farline live fire uses its own crack/echo clip rather than the shotgun clip")
	gun.select_weapon(0)
	gun._equip_remaining=0.0
	gun._shot_cooldowns[0]=0.0
	check(gun.fire_weapon(),"repeat Breakbeam fire accepted")
	var last_shot: AudioStreamPlayer
	for child in gun._sound.get_children():
		if child is AudioStreamPlayer and child.stream==Sounds.sample(&"scatter",1):
			last_shot = child
	check(is_instance_valid(last_shot) and last_shot.stream!=shot.stream and last_shot.volume_db<=-5.0,
		"repeat fire uses another bounded original take with headroom")
	gun.play_menu_tone()
	var menu: AudioStreamPlayer = gun._sound.get_node_or_null("menu")
	check(menu!=null and menu.stream==Sounds.sample(&"menu"),"buttons use a tonal interface cue rather than a percussion asset")

func _listen_to_ordinary_defeats() -> void:
	# Clear unrelated voices first: the same shared voice budget remains active.
	for voice: Node in get_nodes_in_group(&"field_audio_voice"):
		voice.queue_free()
	await process_frame
	var samples: Array[AudioStream] = []
	for outside: bool in [false,true]:
		var guard := Guard.new()
		guard.exterior_creature = outside
		guard.position = Vector3(9.0 if outside else -9.0,.02,-8.0)
		guard.active = false
		root.add_child(guard)
		var cue := &"remnant_power_down" if outside else &"dummy_power_down"
		guard.take_damage(1.0)
		check(guard.get_node_or_null(NodePath(String(cue)))==null,"a non-defeating hit stays quiet")
		guard.take_damage(guard.health)
		var voice := guard.get_node_or_null(NodePath(String(cue))) as AudioStreamPlayer3D
		check(voice!=null and voice.stream==Sounds.sample(cue) and voice.bus==&"SFX"
			and voice.is_in_group(&"field_audio_voice") and voice.max_distance<=26.0
			and voice.global_position.is_equal_approx(guard.global_position+Vector3.UP*.58),
			"normal defeat emits the correct positional bounded clip: "+String(cue))
		if voice!=null:
			samples.append(voice.stream)
		var voices := get_node_count_in_group(&"field_audio_voice")
		guard.take_damage(100.0)
		check(get_node_count_in_group(&"field_audio_voice")==voices,"an already defeated enemy cannot emit a duplicate shutdown")
		guard.queue_free()
		await process_frame
	check(samples.size()==2 and samples[0]!=samples[1],"dummy clatter and remnant power-down are genuinely different cues")
	var held := Guard.new()
	held.active = false
	root.add_child(held)
	held.begin_finisher(Vector3.ZERO)
	var prior := get_node_count_in_group(&"field_audio_voice")
	held.take_damage(held.health)
	check(get_node_count_in_group(&"field_audio_voice")==prior,"held presentation acquires no ordinary defeat audio")
	held.queue_free()
	await process_frame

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
	await ticks(8)
	player._process(.08)
	check(not player.camera.is_position_in_frustum(player._lower_suit.to_global(player._lower_suit._chest_pose.origin)),
		"normal forward view keeps the torso outside the center of the view")
	player._apply_look_angles(Vector2(0,deg_to_rad(84)))
	BodyVisibility.check_torso(player,check)
	player._apply_look_angles(Vector2(0,-deg_to_rad(84)))
	BodyVisibility.check_slide_pose(player._lower_suit,check)
	BodyRain.check_finish(player._lower_suit,check)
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
	gun.magazines[0] = 14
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
	var long: AudioStreamWAV = Sounds.sample(&"long")
	var scatter: AudioStreamWAV = Sounds.sample(&"scatter")
	var auto: AudioStreamWAV = Sounds.sample(&"automatic")
	var pistol: AudioStreamWAV = Sounds.sample(&"pistol")
	# Every rotating take needs a clear direct hit, without flattening peaks
	# or trading the extra presence for a louder prolonged tail.
	var floor_power := {&"scatter":.091,&"pistol":.039,&"long":.030}
	for cue: StringName in floor_power:
		for take in 4:
			var clip := Sounds.sample(cue,take)
			var peak := 0
			for byte in range(0,clip.data.size(),2):
				peak = maxi(peak,absi(clip.data.decode_s16(byte)))
			check(power(clip,0.0,.065)>float(floor_power[cue]) and peak<30000,
				"each %s take has a punchy onset and bounded headroom (%d)"%[cue,take])
	var metallic: AudioStreamWAV = Sounds.sample(&"hit_metal")
	var sandy: AudioStreamWAV = Sounds.sample(&"hit_grit")
	check(power(long,.10,.14)>0.00009 and power(pistol,0.0,.008)>power(pistol,.10,.14)*25.0,"sidearm has a stronger attack than its short reverb tail")
	check(power(pistol,0.0,.03)>.022 and pistol.get_length()<.20,"sidearm bang carries a strong short punch")
	check(power(auto,.008,.020)>power(auto,.045,.100)*65.0,"Gridline has a stronger short body than its receding action tail")
	check(power(long,.008,.020)>.012,"Farline holds a brief body behind the dominant first crack")
	check(power(pistol,.049,.054)<.00625,"sidearm tail does not repeat the sharp opening as a second hit")
	check(color_ratio(auto)>color_ratio(scatter)*1.4,"Gridline has a crisp transient and Breakbeam a lower, heavier body")
	check(color_ratio(long,0.0,.025)>color_ratio(scatter,0.0,.025)*5.0,"rifle crack is much brighter than the shotgun blast at onset")
	check(power(scatter,.010,.075)>power(scatter,.105,.185)*10.0,"shotgun energy stays in its short close thump, not a sandy tail")
	check(onset_edge(scatter)>.0011,"Breakbeam has a crisp initial edge before the body")
	check(power(long,0.0,.006)>power(long,.010,.075)*30.0,"rifle report is a single dominant crack, not a sequence of electronic notes")
	check(power(long,.139,.166)<power(long,.102,.134)*.45 and power(long,.22,.30)<power(long,.10,.14)*.01,"rifle reflections blend and decay without spaced replies or sandy late noise")
	check(power(metallic,.15,.24)>power(sandy,.15,.24)*4.0,"metal rings after the analogous dust burst has faded")
	check(Sounds.sample(&"grit",2)==Sounds.sample(&"grit",2) and Sounds.sample(&"grit",1).data!=Sounds.sample(&"grit",2).data,"material takes are cached and have independent textures")
	var bytes := 0
	var cost_usec := 0
	for cue in Sounds.Palette.WARM_CUES:
		var start := Time.get_ticks_usec()
		var clip: AudioStreamWAV = Sounds.sample(cue)
		cost_usec = maxi(cost_usec,Time.get_ticks_usec()-start)
		bytes += clip.data.size()
		check(power(clip,0.0,clip.get_length())>0.00015 and clip.data.decode_s16(0)==0,"audible, cleanly faded authored voice: %s"%cue)
	check(bytes<470000,"stock effects bank stays below 470KB decoded PCM")
	print("FIELD AUDIO PALETTE: ",bytes," bytes decoded, slowest cold clip ",cost_usec," us")
	await _listen_to_fired_rounds()
	await _listen_to_ordinary_defeats()
	if failed==0:
		print("CRACKSHOT FIELD AUDIO PASS: physical steps and reloads, positional enemy and material sounds, distinct actual weapon reports and tone")
	for child in root.get_children():
		child.queue_free()
	await ticks(20)
	# The dummy audio driver drains stopped playbacks on real, not fixed, time.
	var deadline := Time.get_ticks_msec()+330
	while Time.get_ticks_msec()<deadline:
		OS.delay_msec(8)
		await process_frame
	quit(failed)
