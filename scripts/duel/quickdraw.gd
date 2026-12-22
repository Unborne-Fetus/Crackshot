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
const Updates := preload("res://scripts/windows_updates.gd")
const POINTS := 3
enum Phase { TITLE, WAIT, LIVE, RESULT, MATCH }
enum Mode { TRAIL, QUICK, DRILL, STREAK, CROSSFIRE, GALLERY }
enum Rule { CLASSIC, ONE_SHOT, ARMORED, RIPOSTE }
const RULE_NAMES := ["CLASSIC","ONE SHOT","ARMORED","RIPOSTE"]
const RULE_TIPS := [
	"First to three. One clean hit wins each round.",
	"One bullet per round. A miss costs you the round.",
	"Only headshots count. Body hits bounce off armor.",
	"Dodge first. You have 420 ms to return fire."
]
var rule := Rule.CLASSIC
var new_badge := false
var closeup := Camera3D.new()
var cinematic := false
var phase := Phase.TITLE
var mode := Mode.TRAIL
var screen := "home"
var posse := preload("res://scripts/duel/posse.gd").new()
var gallery := preload("res://scripts/duel/gallery.gd").new()
var gunsmith := preload("res://scripts/duel/gunsmith.gd").new()
var update_button: Button
var wipe_message := ""
var callout := ""
var callout_until := 0.
var flare := 0.
var mark_time := -1.
var counter_until := -1.
var walk_in := Vector3.ZERO
var opening_origin := Vector3.ZERO
var opening_side := 0.
var opening_time := 0.
var opening_distance := 0.
var opening_fake := false
var bluff_at := INF
var bluff_end := INF
var match_score := 0
var headshots := 0
var counters := 0
var score_gain := 0
var score_chain := 0
var snap_until := 0.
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
	if Updates.handle_startup(get_tree()):
		for node in [player,gun,marshal,hud,crossing,portrait,menu_light,music,ambience,bell,posse,gallery,gunsmith,closeup]:
			node.free()
		process_mode = Node.PROCESS_MODE_DISABLED
		return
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
	stage.add_child(posse)
	stage.add_child(gallery)
	crossing.range_frame(gallery.frame)
	gallery.contact.connect(_plate_hit)
	gallery.completed.connect(_clear_gallery)
	marshal.defeated.connect(_hit)
	marshal.deflected.connect(_armor_hit)
	stage.add_child(closeup)
	closeup.fov = 44.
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
	portrait.add_child(gunsmith)
	gunsmith.setup(gun._models[gun.PISTOL_SLOT],ledger)
	if OS.has_feature("windows") and not OS.has_feature("editor"):
		var updates := Updates.new()
		add_child(updates)
		update_button = Button.new()
		updates.add_child(update_button)
		updates.bind_button(update_button,str(ProjectSettings.get_setting("application/config/version")))
		# The custom-drawn menu mirrors the updater's existing button state.
		update_button.hide()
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
	flare = maxf(0.,flare-delta*8.)
	lens.set_shader_parameter("detail",float(ledger.settings.quality))
	lens.set_shader_parameter("flash",flare if not ledger.settings.motion and screen=="" else 0.)
	lens.set_shader_parameter("sting",impact)
	lens.set_shader_parameter("darken",.51 if portrait.current else .28+impact*.44)
	if cinematic and phase==Phase.RESULT and not get_tree().paused:
		_finish_camera()
	if portrait.current:
		menu_clock += delta
		var sway := 0. if ledger.settings.motion else sin(menu_clock*.41)*.055
		var wide := clampf(get_viewport().get_visible_rect().size.aspect()/1.778,.78,1.34)
		portrait.position = Vector3(-.78+sway,1.34,-2.37)
		if get_viewport().get_visible_rect().size.aspect()<1.:
			portrait.look_at(Vector3(.04,1.16,-4.))
		else:
			portrait.look_at(Vector3(-.49*wide,1.29,-4.))
		portrait.h_offset = 0. if gunsmith.visible else -.04
		if gunsmith.visible:
			portrait.position.y = 3.1
			portrait.rotation.x = -.96
			gunsmith.layout(get_viewport().get_visible_rect().size.aspect(),0. if ledger.settings.motion else menu_clock)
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
	if screen=="gunsmith":
		var local := point/hud.ui_scale-Vector2(hud.x,hud.y)
		var swatch := roundi((local.x-35.)/82.)
		if swatch>=0 and swatch<gunsmith.NAMES.size() and local.distance_to(Vector2(35.+swatch*82.,303.))<31.:
			_action("finish",swatch-gunsmith.index)
			return
	var id: String = hud.action_at(point)
	_action(id,hud.hover_dir)

func _page(name_: String) -> void:
	screen = name_
	hud.reset_cursor()
	capture_failed = false

func update_label() -> String:
	if is_instance_valid(update_button):
		return update_button.text
	return "REFRESH WEB BUILD" if OS.has_feature("web") else ""

func _action(action: String, step := 1, adjust_only := false) -> void:
	if action=="":
		return
	if action.begins_with("set_"):
		var key := action.trim_prefix("set_")
		var options := ledger.settings
		options[key] = posmod(options[key]+step,Ledger.OPTIONS[key].size())
		_apply_options()
		ledger.save()
	elif action=="rule":
		rule = posmod(rule+step,RULE_NAMES.size()) as Rule
		marshal.armored = playing_rule(Rule.ARMORED)
	elif action=="finish":
		gunsmith.browse(step)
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
			"gunsmith":
				menu_light.hide()
				marshal.hide()
				gunsmith.open()
				_page("gunsmith")
			"equip":
				gunsmith.equip()
			"update":
				if get_tree().paused or screen not in ["home","options"]:
					return
				if is_instance_valid(update_button) and not update_button.disabled:
					update_button.pressed.emit()
				elif OS.has_feature("web"):
					JavaScriptBridge.eval("window.crackshotRefreshBuild?.()")
			"wipe_save":
				if screen=="options":
					wipe_message = ""
					_page("confirm_wipe")
			"confirm_wipe":
				if screen!="confirm_wipe":
					return
				if ledger.wipe_progress():
					gunsmith.reset_finish()
					wipe_message = "Campaign save cleared."
					_home()
				else:
					wipe_message = "Could not clear the local save."
			"crossfire","gallery":
				mode = Mode.CROSSFIRE if action=="crossfire" else Mode.GALLERY
				_cast(0 if mode==Mode.CROSSFIRE else 1)
				_page("brief")
			"trail","how","records","options":
				_page(action)
			"quick":
				rule = Rule.CLASSIC
				mode = Mode.QUICK
				_page("brief")
			"drill","streak":
				mode = Mode.DRILL if action=="drill" else Mode.STREAK
				_cast(0)
				_page("brief")
			"play","resume":
				_begin()
			"next_challenge":
				_cast((selected+1)%RIVALS.size())
				_begin()
			"next":
				_cast(selected+1)
				_begin()
			"back":
				if screen=="confirm_wipe":
					wipe_message = ""
					_page("options")
				elif get_tree().paused:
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
	cinematic = false
	gunsmith.hide()
	posse.hide_encounter()
	gallery.deactivate()
	_player_control(true)
	marshal.dress(rival)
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
	wipe_message = ""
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

func _player_control(enabled: bool) -> void:
	player.directional_input_suspended = not enabled
	player.set_physics_process(enabled)

func _start() -> void:
	start_pending = false
	wait_for_release = true
	gun.input_suspended = true
	_page("")
	if get_tree().paused:
		get_tree().paused = false
	else:
		wins = 0
		match_score = 0
		new_badge = false
		headshots = 0
		counters = 0
		score_chain = 0
		posse.hide_encounter()
		gallery.deactivate()
		if mode==Mode.CROSSFIRE:
			posse.begin(self)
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

func playing_rule(which: Rule) -> bool:
	return mode==Mode.QUICK and rule==which

func _round() -> void:
	cinematic = false
	player.camera.current = true
	phase = Phase.WAIT
	gun.trigger_locked = false
	gun.reload_disabled = false
	round_number = wins+losses+1
	elapsed = 0.
	shots = 0
	round_shots = 0
	first_shot = 0
	personal_best = false
	speed_scale = 1.
	bluff_at = INF
	bluff_end = INF
	callout = ""
	mark_time = -1.
	callout_until = -1.
	counter_until = -1.
	snap_until = -1.
	score_gain = 0
	clock = 2.5 if mode==Mode.DRILL else 10.
	if mode==Mode.STREAK:
		_cast(wins%RIVALS.size())
	delay = randf_range(1.25,3.3) if mode!=Mode.DRILL else randf_range(.85,2.45)
	drift = [-1.,1.].pick_random()
	if ledger.settings.difficulty==2 and mode in [Mode.TRAIL,Mode.QUICK,Mode.STREAK]:
		# On Ace, the rival can change lanes before the bell. The signal and
		# the false-start boundary stay on the exact same physics tick.
		bluff_at = randf_range(.71,delay-.37)
		bluff_end = bluff_at+randf_range(.25,.57)
	player.base_fov = 76. if mode in [Mode.GALLERY, Mode.CROSSFIRE] else 66.
	player.reset_player(Vector3(0,0,5))
	if mode!=Mode.GALLERY:
		# Both mouse and touch use Player.active. Keep the barrel well below
		# boot level until the signal. No warp, aim assist or input delay at DRAW.
		player._apply_look_angles(Vector2(0,.238))
		player.active = false
	player.set_physics_process(false)
	gun.active = false
	gun.aiming = false
	gun.reset_arsenal()
	gun.set_holstered(true)
	marshal.reset(randf_range(-1.78,1.78),rival.range)
	marshal.stand_off()
	walk_in = marshal.position
	if round_number==1 and mode in [Mode.TRAIL,Mode.QUICK,Mode.STREAK]:
		marshal.position += Vector3(-drift*.93,0,-.53)
		marshal.rotation.y = PI+drift*.68
	marshal.armored = playing_rule(Rule.ARMORED)
	if playing_rule(Rule.ONE_SHOT):
		gun.magazines[gun.PISTOL_SLOT] = 1
	match mode:
		Mode.CROSSFIRE:
			clock = 14.
			posse.wave = wins
			_cast(wins)
			posse.line_up(self)
		Mode.GALLERY:
			clock = gallery.LIMIT
			marshal.hide()
			marshal.collision_layer = 0
			gallery.reset()
	gun.play_menu_tone()

func _draw_signal() -> void:
	phase = Phase.LIVE
	elapsed = 0.
	player.active = true
	_player_control(true)
	player.directional_input_suspended = mode==Mode.GALLERY
	gun.active = true
	gun.reload_disabled = playing_rule(Rule.ONE_SHOT)
	gun.trigger_locked = playing_rule(Rule.RIPOSTE)
	gun.set_holstered(false)
	marshal.steps.stride = 0.
	if DisplayServer.get_name()!="headless":
		bell.play()
	if mode==Mode.CROSSFIRE:
		posse.draw()
		return
	if mode==Mode.GALLERY:
		return
	marshal.rotation.y = PI
	marshal.draw_pistol()
	_plan_break()
	var bonus := .34 if touch else 0.
	var difficulty := float([.29,0.,-.105][ledger.settings.difficulty])
	var pressure := minf(wins*.016,.27) if mode==Mode.STREAK else wins*.033
	shot_at = maxf(.45,rival.shot+randf_range(-.057,.078)+difficulty-pressure)+bonus
	if mode==Mode.DRILL:
		shot_at = INF
	next_feint = opening_time+randf_range(.25,.5)

func _plan_break() -> void:
	opening_origin = marshal.position
	opening_side = [-1.,1.].pick_random()
	if absf(opening_origin.x)>1.65:
		opening_side = -signf(opening_origin.x)
	var speed: float = [.76,1.,1.13][ledger.settings.difficulty]
	opening_time = rival.duration*randf_range(.92,1.13)/speed
	opening_distance = rival.break_x*randf_range(.84,1.13)*speed
	opening_fake = selected==4 and randf()<.54
	if mode==Mode.DRILL:
		opening_fake = false
		opening_distance = [0.,.59,.96,1.22,1.48][round_number-1]
	drift = -opening_side if selected in [1,3] else opening_side

func _footwork(delta: float) -> void:
	# Travel is a function of time, so a slow frame cannot shorten a dodge.
	var t := clampf(elapsed/opening_time,0.,1.)
	if elapsed<=opening_time+delta:
		var progress := smoothstep(0.,1.,t)
		if opening_fake:
			progress = -.21*smoothstep(0.,.29,t)+1.21*smoothstep(.29,1.,t)
		var dest := opening_origin.x+opening_side*opening_distance*progress
		marshal.sidestep(dest-marshal.position.x)
		marshal.position.z = opening_origin.z+float(rival.advance)*progress
		return
	# Let Copper set his feet. Vesper holds a stable sight picture for
	# the second shot. Switch cuts back across the original line.
	var planted := (selected==0 and shots==0) or (selected==2 and (shots%2==1 or shots==0 or shot_at-elapsed<.24))
	if planted or (mode==Mode.DRILL and round_number<3):
		marshal.steps.stride = 0.
		return
	if elapsed>next_feint and selected in [1,4]:
		drift = -drift
		next_feint = elapsed+randf_range(.34,.86)
	var burst := 1.68 if elapsed<snap_until else 1.
	marshal.sidestep(drift*delta*rival.step*speed_scale*burst)
	if absf(marshal.position.x)>3.8:
		drift = -signf(marshal.position.x)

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
			elif round_number==1 and elapsed<=.66 and mode in [Mode.TRAIL,Mode.QUICK,Mode.STREAK]:
				var left := 1.-smoothstep(.0,.61,elapsed)
				marshal.sidestep(walk_in.x-drift*.93*left-marshal.position.x)
				marshal.position.z = walk_in.z-.53*left
				marshal.rotation.y = PI+drift*.68*left
			elif elapsed>=bluff_at and elapsed<bluff_end:
				marshal.sidestep(drift*delta*float(rival.step)*1.35)
			elif elapsed>=bluff_end:
				marshal.steps.stride = 0.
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
	if mode==Mode.CROSSFIRE:
		return posse.cleared or posse.strikes>=3
	if mode==Mode.GALLERY:
		return true
	if mode==Mode.DRILL:
		return history.size()>=5
	if mode==Mode.STREAK:
		return losses>0
	return maxi(wins,losses)>=POINTS

func _duel(delta: float) -> void:
	# Arsenal resolves the shot before this physics step. A hit has already
	# ended the round, so a spent cartridge here can only be a miss.
	if playing_rule(Rule.ONE_SHOT) and round_shots>0:
		_finish(false,"MISSED")
		return
	if mode in [Mode.CROSSFIRE,Mode.GALLERY]:
		if mode==Mode.GALLERY:
			gallery.tick(delta)
			if gun.get_status().magazine==0 and not gun.get_status().reloading:
				gun.reload_weapon()
			if elapsed>=gallery.LIMIT:
				_finish(false,"TIME EXPIRED")
		else:
			posse.tick(self,delta)
			if elapsed>=clock:
				_finish(false,"TIME EXPIRED")
		return
	if playing_rule(Rule.RIPOSTE):
		gun.trigger_locked = elapsed+delta>counter_until
	_footwork(delta)
	if elapsed>=shot_at-.17 and not marshal.target.is_finite():
		marshal.target = marshal.sight_point(player)+Vector3(player.velocity.x,0,player.velocity.z)*rival.lead
	marshal.track(player)
	if elapsed>=shot_at:
		shots += 1
		marshal.fire(player)
		if phase!=Phase.LIVE:
			return
		# A real evade earns a brief reprieve and a counter-shot bonus.
		counter_until = elapsed+.42
		gun.trigger_locked = false
		_note("DODGE   /   COUNTER!",.42)
		gun._play_sound(&"swing",1.34,-15.)
		var gap: float = rival.gap
		if selected==2 and shots%2==0:
			gap = .93
		if selected==4:
			speed_scale = randf_range(.68,1.35)
		shot_at = elapsed+(1.7 if shots%6==0 else gap+.12)
		drift = -drift
	if elapsed>=clock:
		_finish(false,"TIME EXPIRED")

func _fired() -> void:
	if phase!=Phase.LIVE:
		return
	flare = 1.
	round_shots += 1
	attempts += 1
	if mode==Mode.GALLERY:
		gallery.trigger()
	elif mode!=Mode.CROSSFIRE and not playing_rule(Rule.ONE_SHOT):
		_check_miss.call_deferred(round_number,round_shots)
	if round_shots==1:
		first_shot = roundi((elapsed+get_physics_process_delta_time())*1000.)

func _note(text: String, duration: float) -> void:
	callout = text
	callout_until = elapsed+duration

func _check_miss(number: int, bullet: int) -> void:
	if phase!=Phase.LIVE or number!=round_number or round_shots!=bullet:
		return
	if mode==Mode.DRILL or selected==0:
		return
	# A missed shot gives skilled rivals time to break their stride.
	if not marshal.target.is_finite() and selected in [1,3,4]:
		drift = -drift
		snap_until = elapsed+.29
		next_feint = snap_until+.18

func _armor_hit() -> void:
	_note("ARMORED   /   AIM HIGH",.55)

func _plate_hit(value: int, bull: bool) -> void:
	mark_time = elapsed
	if value<0:
		_note("BLUE   −250",.55)
		gun._play_sound(&"overheat",.74,-12.)
	else:
		_note(("BULLSEYE   " if bull else "")+"+%d"%value,.48)
		gun._play_sound(&"seat",.9+gallery.multiplier()*.21,-13.)

func _clear_gallery() -> void:
	gallery.points += floori(maxf(0.,gallery.LIMIT-elapsed)*45.)
	_finish(true,"ALL RACKS CLEAR")

func _hit(victim: CharacterBody3D) -> void:
	if phase!=Phase.LIVE:
		return
	mark_time = elapsed
	var precise: bool = victim.precision
	headshots += int(precise)
	if mode==Mode.CROSSFIRE:
		if not posse.register_hit(elapsed,precise):
			_note("HEADSHOT" if precise else "TARGET DOWN",.39)
			gun._play_sound(&"critical",1.21,-9.)
			return
	elapsed += get_physics_process_delta_time()
	best = minf(best,elapsed)
	if mode==Mode.CROSSFIRE:
		_finish(true,"WAVE CLEAR")
		return
	var counter := elapsed<=counter_until
	counters += int(counter)
	var reason := "CLEAN HIT" if round_shots==1 else "FOLLOW-UP"
	if precise:
		reason = "HEADSHOT"
	if counter:
		reason = "COUNTER"
	score_chain = score_chain+1 if round_shots==1 else 0
	score_gain = 100+int(precise)*75+int(counter)*50+mini(4,score_chain)*25+maxi(0,100-floori(elapsed*100.))
	match_score += score_gain
	_finish(true,reason)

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
		score_chain = 0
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
		if reason=="OUTDRAWN" and mode!=Mode.CROSSFIRE:
			marshal.salute()
		gun.set_holstered(true)
		gun._play_sound(&"overheat",.77,-12.)
	else:
		gun._play_sound(&"lift_arrived",1.35,-12.)
	_record()
	cinematic = won and mode in [Mode.TRAIL,Mode.QUICK] and not ledger.settings.motion and (match_done() or marshal.precision or reason=="COUNTER")
	if cinematic and marshal.fall:
		marshal.fall.set_speed_scale(.46)

func _finish_camera() -> void:
	# Keep the initial recoil in first person, then track the falling rig.
	if ledger.settings.motion:
		cinematic = false
		player.camera.current = true
		return
	if elapsed<.12:
		return
	var travel := smoothstep(.12,1.94,elapsed)
	var side := -1. if marshal.position.x<0. else 1.
	var offset := Vector3(side*(1.09+travel*.64),1.19+travel*.69,-1.65+travel*.54)
	closeup.position = marshal.to_global(offset)
	var subject := marshal.body.to_global(Vector3(0,1.27,0))
	closeup.look_at(subject-Vector3.UP*(.14-.24*travel))
	closeup.current = true

func _record() -> void:
	var stats := ledger.stats
	if mode==Mode.GALLERY:
		if gallery.points>stats.gallery:
			stats.gallery = gallery.points
			new_record = true
		ledger.save()
		return
	if mode==Mode.CROSSFIRE:
		if won_round:
			posse.cleared = wins==5
			posse.bonus += maxi(0,200-floori(round_time*.04))
		else:
			posse.strikes += 1
			# A failed wave cannot be farmed for points.
			posse.bonus = match_score
		match_score = posse.bonus
		if match_score>stats.crossfire:
			stats.crossfire = match_score
			new_record = true
		ledger.save()
		return
	if mode!=Mode.DRILL:
		stats.precision += int(won_round and marshal.precision)
		stats.counters += int(result=="COUNTER")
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
		if mode==Mode.QUICK and rule!=Rule.CLASSIC and wins==POINTS:
			var flag := 1 << (rule-1)
			new_badge = (ledger.challenges[selected] & flag)==0
			ledger.challenges[selected] |= flag
		if mode in [Mode.TRAIL,Mode.QUICK]:
			if mode==Mode.TRAIL or rule==Rule.CLASSIC:
				stats.score = maxi(stats.score,match_score)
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
