extends SceneTree
## Mix only the production bike voices while driving normal field controls.
## Default: deterministic voice state. For optional mixer samples, use
## --headless --audio-driver Dummy --max-fps 60 and append -- --capture-pcm.
const Game := preload("res://scripts/main.gd")
const Save := preload("res://scripts/campaign_save.gd")
const Sound := preload("res://scripts/motorcycle_audio.gd")
const CHECKPOINT := Vector3(859.39,8.67,-6187.29)
var failures := 0

class LocalGame extends Game:
	func _install_playtest_stream() -> void:
		pass

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		failures+=1
		printerr("MOTORCYCLE MODAL AUDIO FAIL: ",label)

func key(game: Game, code: Key, unhandled:=false) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=true
	if unhandled:
		game._unhandled_input(event)
	else:
		game._input(event)

func gear(game: Game) -> void:
	var use := InputEventAction.new()
	use.action = &"reward_use"
	use.pressed = true
	game._input(use)

func capture_rms(witness: AudioEffectCapture, seconds:float) -> Vector2:
	witness.clear_buffer()
	await create_timer(seconds,true,false,true).timeout
	# Dummy may only deliver one mixer block on a busy host. Do
	# not confuse an empty buffer with silence.
	var deadline := Time.get_ticks_msec()+500
	while witness.get_frames_available()<512 and Time.get_ticks_msec()<deadline:
		await process_frame
	var count:=witness.get_frames_available()
	var pcm:=witness.get_buffer(count) if count>0 else PackedVector2Array()
	var energy:=0.0
	for frame: Vector2 in pcm:
		energy+=frame.length_squared()*.5
	return Vector2(float(count),sqrt(energy/float(maxi(1,count))))

func _run() -> void:
	var pcm_capture := OS.get_cmdline_user_args().has("--capture-pcm")
	var fixture := "user://bike_modal_audio_"+str(Time.get_ticks_usec())
	var game := LocalGame.new()
	game._world_layout_override = 1
	game.campaign_save_path=fixture
	game.reward_save_path=fixture+".rewards"
	game.audio_settings_path=fixture+".audio"
	game.graphics_settings_path=fixture+".graphics"
	var reward:=ConfigFile.new()
	reward.set_value("meta","layout",Game.REWARD_LAYOUT)
	reward.set_value("unlock","motorcycle",true)
	reward.set_value("loadout","reward","motorcycle")
	check(Save.write(fixture,{"position":CHECKPOINT}),"isolated checkpoint exists")
	check(reward.save(game.reward_save_path)==OK,"isolated earned bike")
	root.add_child(game)
	var bus := -1
	var witness: AudioEffectCapture
	var bike := game.bike_view
	if pcm_capture:
		bus = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(bus,&"MotorcycleModalWitness")
		witness=AudioEffectCapture.new()
		witness.buffer_length=.3
		AudioServer.add_bus_effect(bus,witness)
		for voice: AudioStreamPlayer3D in [bike._idle,bike._drive,bike._show_growl,bike._transition,bike._impacts]:
			voice.bus=&"MotorcycleModalWitness"
	game._title_screen.buttons["PlayCampaign"].pressed.emit()
	game._apply_capture_state(1.0,true)
	check(game.player.global_position.distance_to(CHECKPOINT)<.1 and game.playing,"true Continue entered field")
	for tick in 10:
		await physics_frame
	gear(game)
	await process_frame
	check(game.player.motorcycle_active,"actual gear action equips bike")
	for frame in 4:
		await process_frame
	check(bike._idle.playing and bike._drive.playing,"live bike starts both engine voices")
	check(bike._idle.get_parent()==bike._assembly and bike._drive.global_position.distance_to(bike._assembly.to_global(Vector3(.10,.56,.18)))<.01
		and bike._show_growl.position.distance_to(bike._impacts.position)>1.0,
		"live engine, exhaust resonance and front impact use distinct chassis anchors")
	var before := Vector2.ZERO
	if pcm_capture:
		await create_timer(.85,true,false,true).timeout
		before=await capture_rms(witness,.1)
		check(before.x>300 and before.y>.001,"engine produces captured samples while mounted")
	game._playtest.set_enabled(true)
	key(game,KEY_N)
	check(game._playtest_marker_pressed>=0,"actual N press started mark")
	if pcm_capture:
		await create_timer(float(game.MARKER_HOLD_MS)*.001+.13,true,false,true).timeout
	else:
		game._tick_playtest_marker_hold(game._playtest_marker_pressed+game.MARKER_HOLD_MS)
	check(game._playtest_marker_editor.visible and game.player.motorcycle_active and not game.player.active,"held N opened report without dismounting")
	check(not bike._idle.playing and not bike._drive.playing and not bike._transition.playing,
		"report editor silences the engine and leaves it mounted")
	if pcm_capture:
		await create_timer(.085,true,false,true).timeout
		var during:=await capture_rms(witness,.1)
		print("BIKE REPORT PCM ",before," -> ",during," idle=",bike._idle.playing," drive=",bike._drive.playing)
		check(during.x>300 and during.y<.0001,"report editor mixer has no remaining bike signal")
	key(game,KEY_ESCAPE)
	for frame in 3:
		await process_frame
	check(bike._idle.playing and game.player.active and not game._playtest_marker_editor.visible,"cancel restores live engine, no report sent")
	if pcm_capture:
		var resumed:=await capture_rms(witness,.14)
		check(resumed.x>300 and resumed.y>.001,"live audio returns after editor cancel")
	game._playtest.set_enabled(false)
	gear(game)
	for frame in 5:
		if not bike._mounted:
			break
		await process_frame
	check(not game.player.motorcycle_active and bike._transition.stream==Sound.clip(&"stop") and bike._transition.playing,"normal dismount still emits cutoff cue before pause")
	key(game,KEY_ESCAPE,true)
	check(not bike._transition.playing and not game.playing,"actual Pause cuts the dismounted stop cue")
	if pcm_capture:
		await create_timer(.085,true,false,true).timeout
		var paused:=await capture_rms(witness,.12)
		print("BIKE PAUSE PCM ",paused," transition=",bike._transition.playing)
		check(paused.x>300 and paused.y<.0001,"paused mixer has no remaining bike signal")
	game.free()
	if bus>=0:
		AudioServer.remove_bus(bus)
	Save.clear([fixture,fixture+".rewards",fixture+".audio",fixture+".graphics"])
	if failures==0:
		print("CRACKSHOT MOTORCYCLE MODAL AUDIO PASS")
	quit(int(failures>0))
