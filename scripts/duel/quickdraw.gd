extends Node3D

const Player := preload("res://scripts/player.gd")
const Arsenal := preload("res://scripts/arsenal.gd")
const Touch := preload("res://scripts/mobile_touch.gd")
const Marshal := preload("res://scripts/duel/marshal.gd")
const Crossing := preload("res://scripts/duel/crossing.gd")
const Hud := preload("res://scripts/duel/hud.gd")
const POINTS := 3
enum Phase { TITLE, WAIT, LIVE, RESULT, MATCH }
var phase := Phase.TITLE
var player := Player.new()
var gun := Arsenal.new()
var marshal := Marshal.new()
var hud := Hud.new()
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

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_controls()
	var stage := Node3D.new()
	stage.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(stage)
	stage.add_child(Crossing.new())
	player.active = false
	player.process_priority = -1
	player.position = Vector3(0,0,5)
	stage.add_child(player)
	gun.active = false
	gun.pistol_only = true
	stage.add_child(gun)
	gun.setup(player,player.camera)
	gun.set_holstered(true)
	stage.add_child(marshal)
	marshal.defeated.connect(_hit)
	player.died.connect(_lost)
	portrait.position = Vector3(-.85,1.23,-1.54)
	portrait.fov = 40.
	stage.add_child(portrait)
	portrait.look_at(Vector3(-.82,1.14,-4))
	portrait.current = true
	stage.add_child(music)
	music.stream = preload("res://audio/frontier_score/a_match_in_the_canyon.ogg")
	music.volume_db = -15.
	music.finished.connect(music.play)
	if DisplayServer.get_name()!="headless":
		music.play()
	if Touch.detect() or "--touch" in OS.get_cmdline_user_args():
		touch = Touch.new()
		touch.pistol_only = true
		add_child(touch)
		touch.setup(player,_pause,Callable(),gun)
		gun.touch_input = true
	hud.game = self
	add_child(hud)
	# Judge a shot after the player's input and pistol cooldown tick.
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

func _input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("ui_cancel") and phase in [Phase.WAIT,Phase.LIVE,Phase.RESULT]:
		if not get_tree().paused:
			_pause()
		return
	if not (phase in [Phase.TITLE,Phase.MATCH] or get_tree().paused):
		return
	if event.is_action_pressed("fire") or event.is_action_pressed("ui_accept") or (event is InputEventScreenTouch and event.pressed):
		if not touch:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		start_pending = true
		get_viewport().set_input_as_handled()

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

func _start() -> void:
	start_pending = false
	wait_for_release = true
	gun.input_suspended = true
	if get_tree().paused:
		get_tree().paused = false
	else:
		wins = 0
		losses = 0
		best = INF
		player.camera.current = true
		music.volume_db = -28.
		_round()
	if touch:
		touch.set_mode(true,false)

func _round() -> void:
	phase = Phase.WAIT
	round_number = wins+losses+1
	elapsed = 0.
	shots = 0
	delay = randf_range(1.45,3.85)
	drift = [-1.,1.].pick_random()
	player.reset_player(Vector3(0,0,5))
	player.active = true
	player.set_physics_process(false)
	player.camera.fov = player.base_fov
	gun.active = false
	gun.aiming = false
	gun.reset_arsenal()
	gun.set_holstered(true)
	marshal.reset(randf_range(-1.55,1.55))
	gun.play_menu_tone()

func _draw_signal() -> void:
	phase = Phase.LIVE
	elapsed = 0.
	player.set_physics_process(true)
	gun.active = true
	gun.set_holstered(false)
	gun._play_sound(&"critical",1.17,-6.)
	marshal.draw_pistol()
	shot_at = randf_range(.84,1.06)-wins*.11+(.29 if touch else 0.)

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
	if wait_for_release:
		if not Input.is_action_pressed("fire"):
			wait_for_release = false
			gun.input_suspended = false
	elapsed += delta
	match phase:
		Phase.WAIT:
			if not wait_for_release and Input.is_action_just_pressed("fire"):
				_finish(false,"TOO SOON")
			elif elapsed>=delay:
				_draw_signal()
		Phase.LIVE:
			gun.aiming = Input.is_action_pressed("aim") and not player.is_sprinting
			player.aim_fov = 57. if gun.aiming else 0.
			_duel(delta)
		Phase.RESULT:
			if elapsed>=2.1:
				if maxi(wins,losses)==POINTS:
					phase = Phase.MATCH
					portrait.current = true
					marshal.reset(0.)
					music.volume_db = -15.
					if touch:
						touch.set_mode(false,false)
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				else:
					_round()

func _duel(delta: float) -> void:
	if elapsed>.23:
		marshal.sidestep(drift*delta*(1.2+wins*.45))
		if absf(marshal.position.x)>3.8:
			drift = -signf(marshal.position.x)
	marshal.track(player)
	# Commit to the sight picture shortly before firing. A sidestep can dodge it.
	if elapsed>=shot_at-.17 and not marshal.target.is_finite():
		marshal.target = marshal.sight_point(player)
	if elapsed>=shot_at:
		shots += 1
		marshal.fire(player)
		shot_at = elapsed+(1.7 if shots%6==0 else .68)
		drift = -drift
	if elapsed>=10.:
		_finish(false,"TIME EXPIRED")

func _hit() -> void:
	elapsed += get_physics_process_delta_time()
	best = minf(best,elapsed)
	_finish(true,"CLEAN HIT")

func _lost() -> void:
	gun.play_player_wound(true)
	_finish(false,"OUTDRAWN")

func _finish(won: bool, reason: String) -> void:
	if phase not in [Phase.WAIT,Phase.LIVE]:
		return
	if won:
		wins += 1
	else:
		losses += 1
	won_round = won
	result = reason
	if phase==Phase.LIVE:
		result += "   /   %d ms" % roundi(elapsed*1000)
	phase = Phase.RESULT
	elapsed = 0.
	player.active = false
	gun.active = false
	gun.set_holstered(true)
