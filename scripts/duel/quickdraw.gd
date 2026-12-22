extends Node3D

const Player := preload("res://scripts/player.gd")
const Arsenal := preload("res://scripts/arsenal.gd")
const Touch := preload("res://scripts/mobile_touch.gd")
const Marshal := preload("res://scripts/duel/marshal.gd")
const Crossing := preload("res://scripts/duel/crossing.gd")
const Hud := preload("res://scripts/duel/hud.gd")
const Ledger := preload("res://scripts/duel/ledger.gd")
const RIVALS := Ledger.RIVALS
const SCORE := [
	preload("res://audio/frontier_score/a_match_in_the_canyon.ogg"),
	preload("res://audio/frontier_score/coyote_at_the_switchback.ogg"),
	preload("res://audio/frontier_score/prairie_post_at_midnight.ogg"),
	preload("res://audio/frontier_score/judgment_at_shale_pass.ogg"),
	preload("res://audio/frontier_score/red_dust_reckoning.ogg")
]
const POINTS := 3
enum Phase { TITLE, WAIT, LIVE, RESULT, MATCH }
enum Mode { TRAIL, QUICK, DRILL, STREAK }
var phase := Phase.TITLE
var mode := Mode.TRAIL
var screen := "home"
var player := Player.new()
var gun := Arsenal.new()
var marshal := Marshal.new()
var hud := Hud.new()
var ledger := Ledger.new()
var crossing := Crossing.new()
var portrait := Camera3D.new()
var touch: CanvasLayer
var music := AudioStreamPlayer.new()
var elapsed := 0.
var delay := 0.
var shot_at := 0.
var shots := 0
var wins := 0
var losses := 0
var result := ""
var won_round := false
var best := INF
var start_pending := false
var wait_for_release := false
var round_number := 1
var drift := 0.
var selected := 0
var rival: Dictionary = RIVALS[0]
var round_shots := 0
var attempts := 0
var fouls := 0
var first_shot := 0
var round_time := 0
var history: Array[int] = []
var personal_best := false
var medals := 0
var clock := 0.
var next_feint := INF
var speed_scale := 1.
var menu_light := OmniLight3D.new()
var lens := ShaderMaterial.new()
var menu_clock := 0.
var ambience := AudioStreamPlayer.new()
var weather_loops: Dictionary = {}
var lock_timer := 0.
var capture_failed := false
var new_record := false
var bell := AudioStreamPlayer.new()
var bell_clip := AudioStreamWAV.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_controls()
	var stage := Node3D.new()
	stage.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(stage)
	stage.add_child(crossing)
	player.active = false
	player.process_priority = -1
	player.position = Vector3(0,0,5)
	stage.add_child(player)
	gun.active = false
	gun.pistol_only = true
	stage.add_child(gun)
	gun.setup(player,player.camera)
	gun.set_holstered(true)
	gun.pistol_fired.connect(_fired)
	stage.add_child(marshal)
	marshal.defeated.connect(_hit)
	player.died.connect(_lost)
	stage.add_child(portrait)
	portrait.fov = 35.
	portrait.current = true
	menu_light.position = Vector3(-1.3,2.45,-2.4)
	menu_light.light_color = Color("ffe4ca")
	menu_light.light_energy = 3.4
	menu_light.omni_range = 4.6
	stage.add_child(menu_light)
	_prepare_chime()
	stage.add_child(bell)
	stage.add_child(music)
	stage.add_child(ambience)
	ambience.bus = &"SFX"
	music.bus = &"Music"
	music.finished.connect(music.play)
	if Touch.detect() or "--touch" in OS.get_cmdline_user_args():
		touch = Touch.new()
		touch.pistol_only = true
		add_child(touch)
		touch.setup(player,_pause,Callable(),gun)
		gun.touch_input = true
	ledger.can_save = DisplayServer.get_name()!="headless" and not "--no-save" in OS.get_cmdline_user_args()
	ledger.settings.quality = 0 if touch else 1
	ledger.load_profile()
	_apply_options()
	var vignette := ColorRect.new()
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens.shader = preload("res://shaders/duel_lens.gdshader")
	vignette.material = lens
	add_child(vignette)
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.game = self
	add_child(hud)
	_cast(ledger.unlocked())
	_show_menu("home")
	process_physics_priority = 1
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.crackshotStage?.('ready')")

func _controls() -> void:
	var keys := {&"move_forward":[KEY_W,KEY_UP], &"move_back":[KEY_S,KEY_DOWN],
		&"move_left":[KEY_A,KEY_LEFT], &"move_right":[KEY_D,KEY_RIGHT],
		&"jump":[KEY_SPACE], &"crouch":[KEY_C,KEY_CTRL], &"sprint":[KEY_SHIFT],
		&"dash":[KEY_Q], &"reload":[KEY_R], &"inspect":[KEY_I]}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in keys[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action,event)
	for action in [&"fire",&"aim"]:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT if action==&"fire" else MOUSE_BUTTON_RIGHT
		InputMap.action_add_event(action,click)

func _apply_options() -> void:
	var options := ledger.settings
	player.camera_motion = options.motion==0
	player.look_sensitivity = .00205*[.5,.75,1.,1.25,1.5,2.][options.sensitivity]
	crossing.apply(selected,options.quality,options.motion==1)
	for bus in ["Music","SFX"]:
		var level := int(options.music if bus=="Music" else options.effects)
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus),linear_to_db(maxf(.0001,level*.25)))

func _cast(index: int) -> void:
	selected = index
	rival = RIVALS[index]
	marshal.dress(rival)
	crossing.apply(index,ledger.settings.quality,ledger.settings.motion==1)
	if DisplayServer.get_name()!="headless":
		_weather(index==3)
	if music.stream!=SCORE[index]:
		music.stream = SCORE[index]
		if DisplayServer.get_name()!="headless":
			music.play()

func _process(delta: float) -> void:
	var impact := 0.
	if phase==Phase.RESULT and not won_round and not ledger.settings.motion:
		impact = 1.-smoothstep(0.,.6,elapsed)
	lens.set_shader_parameter("sting",impact)
	lens.set_shader_parameter("darken",.51 if portrait.current else .28+impact*.44)
	if portrait.current:
		menu_clock += delta
		var sway := 0. if ledger.settings.motion else sin(menu_clock*.41)*.055
		var wide := clampf(get_viewport().get_visible_rect().size.aspect()/1.778,.78,1.34)
		portrait.position = Vector3(-.78+sway,1.34,-2.37)
		if get_viewport().get_visible_rect().size.aspect()<1.:
			portrait.look_at(Vector3(.04,1.16,-4.))
		else:
			portrait.look_at(Vector3(-.49*wide,1.29,-4.))
		portrait.h_offset = -.04
	if start_pending and not touch:
		lock_timer += delta
		if lock_timer>2.5 and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
			start_pending = false
			capture_failed = true
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		if screen=="":
			_pause()
		elif screen not in ["home","pause"]:
			_action("back")
		return
	if screen=="" or start_pending:
		return
	if event is InputEventKey and event.pressed:
		if event.keycode in [KEY_DOWN,KEY_S,KEY_UP,KEY_W,KEY_TAB]:
			hud.move_cursor(-1 if event.keycode in [KEY_UP,KEY_W] else 1)
		elif event.keycode in [KEY_LEFT,KEY_RIGHT]:
			_action(hud.current_action(),-1 if event.keycode==KEY_LEFT else 1,true)
		elif event.is_action_pressed("ui_accept"):
			_action(hud.current_action())
	elif event is InputEventMouseMotion:
		hud.hover(event.position)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		if touch and event.device==InputEvent.DEVICE_ID_EMULATION:
			return
		_pointer_action(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		_pointer_action(event.position)

func _pointer_action(point: Vector2) -> void:
	var id: String = hud.action_at(point)
	_action(id,hud.hover_dir)

func _page(name_: String) -> void:
	screen = name_
	hud.reset_cursor()
	capture_failed = false

func _action(action: String, step := 1, adjust_only := false) -> void:
	if action=="":
		return
	if action.begins_with("set_"):
		var key := action.trim_prefix("set_")
		var options := ledger.settings
		options[key] = posmod(options[key]+step,Ledger.OPTIONS[key].size())
		_apply_options()
		ledger.save()
	elif action=="rival":
		_cast(posmod(selected+step,RIVALS.size()))
	elif adjust_only:
		return
	elif action.begins_with("stage_"):
		var index := int(action.trim_prefix("stage_"))
		if index<=ledger.unlocked():
			_cast(index)
			mode = Mode.TRAIL
			_page("brief")
	else:
		match action:
			"continue":
				_cast(ledger.unlocked())
				mode = Mode.TRAIL
				_begin()
			"trail","how","records","options":
				_page(action)
			"quick":
				mode = Mode.QUICK
				_page("brief")
			"drill","streak":
				mode = Mode.DRILL if action=="drill" else Mode.STREAK
				_cast(0)
				_page("brief")
			"play","resume":
				_begin()
			"next":
				_cast(selected+1)
				_begin()
			"back":
				if get_tree().paused:
					_page("pause")
				elif screen=="brief" and mode==Mode.TRAIL:
					_page("trail")
				else:
					_home()
			"home":
				_home()
			"restart":
				get_tree().paused = false
				if mode==Mode.STREAK:
					_cast(0)
				_begin()
	gun.play_menu_tone()

func _home() -> void:
	get_tree().paused = false
	phase = Phase.TITLE
	_cast(ledger.unlocked())
	_show_menu("home")

func _show_menu(name_: String) -> void:
	start_pending = false
	player.active = false
	gun.active = false
	gun.set_holstered(true)
	portrait.current = true
	menu_light.show()
	marshal.reset(0.)
	marshal.rotation.y -= .28
	music.volume_db = -13.
	if touch:
		touch.set_mode(false,false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_page(name_)

func _begin() -> void:
	capture_failed = false
	lock_timer = 0.
	start_pending = true
	if not touch:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		_pause()

func _pause() -> void:
	if phase in [Phase.TITLE,Phase.MATCH] or get_tree().paused:
		return
	get_tree().paused = true
	start_pending = false
	gun.input_suspended = true
	player.clear_pending_mouse_look()
	if touch:
		touch.set_mode(false,false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_page("pause")

func _start() -> void:
	start_pending = false
	wait_for_release = true
	gun.input_suspended = true
	_page("")
	if get_tree().paused:
		get_tree().paused = false
	else:
		wins = 0
		losses = 0
		best = INF
		attempts = 0
		fouls = 0
		new_record = false
		history.clear()
		medals = 0
		player.camera.current = true
		menu_light.hide()
		music.volume_db = -25.
		_round()
	if touch:
		touch.set_mode(true,false)

func _round() -> void:
	phase = Phase.WAIT
	round_number = wins+losses+1
	elapsed = 0.
	shots = 0
	round_shots = 0
	first_shot = 0
	personal_best = false
	speed_scale = 1.
	clock = 2.5 if mode==Mode.DRILL else 10.
	if mode==Mode.STREAK:
		_cast(wins%RIVALS.size())
	delay = randf_range(1.25,3.3) if mode!=Mode.DRILL else randf_range(.85,2.45)
	drift = [-1.,1.].pick_random()
	player.reset_player(Vector3(0,0,5))
	player.set_physics_process(false)
	gun.active = false
	gun.aiming = false
	gun.reset_arsenal()
	gun.set_holstered(true)
	marshal.reset(randf_range(-1.55,1.55),rival.range)
	gun.play_menu_tone()

func _draw_signal() -> void:
	phase = Phase.LIVE
	elapsed = 0.
	player.set_physics_process(true)
	gun.active = true
	gun.set_holstered(false)
	if DisplayServer.get_name()!="headless":
		bell.play()
	marshal.draw_pistol()
	var bonus := .26 if touch else 0.
	var difficulty := float([.29,0.,-.105][ledger.settings.difficulty])
	var pressure := minf(wins*.016,.27) if mode==Mode.STREAK else wins*.033
	shot_at = maxf(.36,rival.shot+randf_range(-.057,.078)+difficulty-pressure)+bonus
	if mode==Mode.DRILL:
		shot_at = INF
	next_feint = .39 if selected==1 else randf_range(.54,1.1)

func _physics_process(delta: float) -> void:
	if start_pending:
		if touch or Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			_start()
		return
	if get_tree().paused or phase in [Phase.TITLE,Phase.MATCH]:
		return
	if not touch and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		_pause()
		return
	if wait_for_release and not Input.is_action_pressed("fire"):
		wait_for_release = false
		gun.input_suspended = false
	elapsed += delta
	match phase:
		Phase.WAIT:
			if not wait_for_release and Input.is_action_just_pressed("fire"):
				fouls += 1
				_finish(false,"TOO SOON")
			elif elapsed>=delay:
				_draw_signal()
		Phase.LIVE:
			gun.aiming = Input.is_action_pressed("aim") and not player.is_sprinting
			player.aim_fov = 57. if gun.aiming else 0.
			_duel(delta)
		Phase.RESULT:
			if elapsed>.25 and not gun.holstered:
				player.active = false
				gun.set_holstered(true)
			if elapsed>=(1.42 if mode in [Mode.DRILL,Mode.STREAK] else 2.05):
				if match_done():
					phase = Phase.MATCH
					_show_menu("match")
				else:
					_round()

func match_done() -> bool:
	if mode==Mode.DRILL:
		return history.size()>=5
	if mode==Mode.STREAK:
		return losses>0
	return maxi(wins,losses)>=POINTS

func _duel(delta: float) -> void:
	if elapsed>next_feint and selected in [1,4]:
		drift = -drift
		next_feint = elapsed+randf_range(.34,.86)
	if elapsed>rival.wait and (mode!=Mode.DRILL or round_number>=3):
		marshal.sidestep(drift*delta*rival.step*speed_scale)
		if absf(marshal.position.x)>3.8:
			drift = -signf(marshal.position.x)
	if elapsed>=shot_at-.17 and not marshal.target.is_finite():
		marshal.target = marshal.sight_point(player)+Vector3(player.velocity.x,0,player.velocity.z)*rival.lead
	marshal.track(player)
	if elapsed>=shot_at:
		shots += 1
		marshal.fire(player)
		var gap: float = rival.gap
		if selected==2 and shots%2==0:
			gap = .93
		if selected==4:
			speed_scale = randf_range(.68,1.35)
		shot_at = elapsed+(1.7 if shots%6==0 else gap)
		drift = -drift
	if elapsed>=clock:
		_finish(false,"TIME EXPIRED")

func _fired() -> void:
	if phase!=Phase.LIVE:
		return
	round_shots += 1
	attempts += 1
	if round_shots==1:
		first_shot = roundi((elapsed+get_physics_process_delta_time())*1000.)

func _hit() -> void:
	elapsed += get_physics_process_delta_time()
	best = minf(best,elapsed)
	_finish(true,"CLEAN HIT" if round_shots==1 else "FOLLOW-UP")

func _lost() -> void:
	gun.play_player_wound(true)
	_finish(false,"OUTDRAWN")

func _finish(won: bool, reason: String) -> void:
	if phase not in [Phase.WAIT,Phase.LIVE]:
		return
	round_time = roundi(elapsed*1000.) if phase==Phase.LIVE else 0
	if won:
		wins += 1
	else:
		losses += 1
	history.append(round_time if won else 0)
	won_round = won
	result = reason
	phase = Phase.RESULT
	elapsed = 0.
	player.set_physics_process(false)
	player.clear_pending_mouse_look()
	player.active = false
	gun.active = false
	if not won:
		gun.set_holstered(true)
		gun._play_sound(&"overheat",.77,-12.)
	else:
		gun._play_sound(&"lift_arrived",1.35,-12.)
	_record()

func _record() -> void:
	var stats := ledger.stats
	if mode!=Mode.DRILL:
		stats.shots += round_shots
		stats.hits += int(won_round)
		stats.fouls += int(result=="TOO SOON")
		if won_round:
			personal_best = ledger.improve("fastest",round_time)
	if mode==Mode.STREAK and wins>stats.streak:
		stats.streak = wins
		new_record = true
	if match_done():
		if mode==Mode.DRILL and wins==5:
			new_record = ledger.improve("drill",average_hit())
		if mode in [Mode.TRAIL,Mode.QUICK]:
			stats.played += 1
			stats.wins += int(wins==POINTS)
		if mode==Mode.TRAIL and wins==POINTS:
			medals = 1+int(losses==0)+int(best_ms()<=rival.goal)
			ledger.stars[selected] = maxi(medals,ledger.stars[selected])
			if ledger.splits[selected]==0 or best_ms()<ledger.splits[selected]:
				ledger.splits[selected] = best_ms()
	ledger.save()

func best_ms() -> int:
	return roundi(best*1000) if is_finite(best) else 0

func average_hit() -> int:
	return roundi(float(history.reduce(func(a,b): return a+b,0))/maxi(1,wins))


# The bright attack of the draw bell is deliberately distinct from gunfire.
func _prepare_chime() -> void:
	const RATE := 24000
	var samples := PackedByteArray()
	samples.resize(RATE*2)
	for i in RATE:
		var t := float(i)/RATE
		var beat := TAU*731.*t
		var bell_wave := .51*sin(beat)+.26*sin(beat*2.037)+.14*sin(beat*3.16)
		var envelope := minf(1.,t*970.)*exp(-5.8*t)
		samples.encode_s16(i*2,roundi(bell_wave*envelope*32767.))
	bell_clip.format = AudioStreamWAV.FORMAT_16_BITS
	bell_clip.mix_rate = RATE
	bell_clip.data = samples
	bell.bus = &"SFX"
	bell.stream = bell_clip
	bell.volume_db = -6.

# Seamless local noise beds. The gust filter runs once per weather type.
func _weather(wet: bool) -> void:
	if not weather_loops.has(wet):
		var stream := AudioStreamWAV.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 476
		const RATE := 16000
		const COUNT := RATE*6
		var data := PackedByteArray()
		data.resize(COUNT*2)
		var low := 0.
		var high := 0.
		for i in COUNT:
			var noise := rng.randf_range(-1.,1.)
			low = lerpf(low,noise,.064)
			high = lerpf(high,noise,.018)
			var wind := (low-high)*2.48
			var t := TAU*i/COUNT
			var gust := .51+.22*sin(t)+.14*cos(t*3.)+.06*sin(t*8.)
			var sample := wind*gust
			if wet:
				sample = .54*sample + .39*noise
			data.encode_s16(i*2,roundi(clampf(sample,-1.,1.)*32767.))
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = RATE
		stream.data = data
		stream.loop_end = COUNT
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		weather_loops[wet] = stream
	if ambience.stream!=weather_loops[wet]:
		ambience.stream = weather_loops[wet]
		ambience.volume_db = -25. if wet else -24.
		ambience.play()
