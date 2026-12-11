extends SceneTree
const World := preload("res://scripts/open_world.gd")
const Player := preload("res://scripts/player.gd")
const Swim := preload("res://scripts/swim_presentation.gd")
const Audio := preload("res://scripts/field_audio.gd")
const REAL_LAKE := Vector3(1121.43,-10.14,-877.94)
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT SWIM STROKE FOLEY FAIL: ",message)

func _run() -> void:
	for side: float in [-1.0,1.0]:
		var seam_a: Vector3 = Swim.stroke(side,TAU-.001,1.0,1.0).wrist
		var seam_b: Vector3 = Swim.stroke(side,.001,1.0,1.0).wrist
		var catch_at: Vector3 = Swim.stroke(side,PI*.5,1.0,1.0).wrist
		var pull_at: Vector3 = Swim.stroke(side,TAU*.58,1.0,1.0).wrist
		var tuck_at: Vector3 = Swim.stroke(side,TAU*.72,1.0,1.0).wrist
		var idle_at: Vector3 = Swim.stroke(side,PI*.5,0.0,1.0).wrist
		_check(seam_a.distance_to(seam_b)<.003,"authored stroke wraps without a wrist snap")
		_check(catch_at.z<pull_at.z-.18 and pull_at.y<catch_at.y-.16 and tuck_at.y>pull_at.y+.12,
			"the visible glove reaches, pulls down and lifts for recovery")
		_check(idle_at.z>catch_at.z+.15,"idle treading retains the short scull instead of full reaches")
	for action in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var strokes: Array[AudioStreamWAV] = []
	for take in 4:
		var wav := Audio.sample(&"swim_stroke",take)
		_check(wav!=null and wav.get_length()>.30 and wav.get_length()<.35,"bounded original one-shot")
		if wav!=null:
			_check(wav.data!=Audio.sample(&"wade",take).data and wav.loop_mode==AudioStreamWAV.LOOP_DISABLED,
				"hand pull is not the shore footfall looped or reused")
			_check(wav.data.decode_s16(0)==0 and abs(wav.data.decode_s16(wav.data.size()-2))<5,
				"attack and tail end at silence")
			strokes.append(wav)
	_check(strokes.size()==4 and strokes[0].data!=strokes[1].data and strokes[1].data!=strokes[2].data and
		strokes[2].data!=strokes[3].data and strokes[3].data!=strokes[0].data,"four distinct stroke waveforms")
	var world := World.new()
	root.add_child(world)
	world.update_view(REAL_LAKE,false)
	var p := Player.new()
	p.position=REAL_LAKE
	root.add_child(p)
	await _frames(155)
	var count := p._swim_stroke_take
	_check(p.is_swimming and count==0 and not p._swim_audio.playing,"actual deep water treading is quiet")
	Input.action_press(&"move_forward")
	var heard := false
	var next_take := count
	for i in 175:
		await process_frame
		heard = heard or p._swim_audio.playing
		if p._swim_stroke_take>next_take:
			next_take=p._swim_stroke_take
			_check(fposmod(p._swim_art.phase-PI*.5,PI)<.32,"sound starts at the visible hand pull, including phase wrap")
		if p._swim_stroke_take >= count+2 and p._swim_audio.playing:
			break
	Input.action_release(&"move_forward")
	_check(p.is_swimming and p._swim_stroke_take >= count+2 and heard and
		p._swim_audio.stream in strokes and p._swim_audio.bus==&"SFX","actual movement plays alternating hand pulls on the effects bus")
	p.active=false
	_check(not p._swim_audio.playing,"suspending controls stops the current stroke immediately")
	var after := p._swim_stroke_take
	await _frames(18)
	_check(after==p._swim_stroke_take,"suspended swim does not queue strokes")
	p.active=true
	await _frames(90)
	var idle := p._swim_stroke_take
	await _frames(65)
	_check(idle==p._swim_stroke_take and not p._swim_audio.playing,"resumed treading does not fabricate strokes")
	p._swim_audio.play()
	p.relocate_player(Vector3(0,10,0))
	_check(not p._swim_audio.playing,"relocation cancels any current water audio")
	p.queue_free()
	world.queue_free()
	await _frames(2)
	if failures==0:
		print("CRACKSHOT SWIM STROKE FOLEY PASS: real lake, moving strokes, quiet tread, pause/resume and relocation")
	quit(int(failures>0))
