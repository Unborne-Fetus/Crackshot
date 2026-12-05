extends Node
## Subtle original environmental beds, with two persistent voices for
## movement between spaces. Do not start any stream until play is armed.
enum Zone { INTERIOR, DECK, BASIN, INTERIOR_RADIO, DECK_RADIO, BASIN_RADIO }
const RADIO_VARIANT := [Zone.INTERIOR_RADIO,Zone.DECK_RADIO,Zone.BASIN_RADIO]
const RATE := 12000
const LEG := 4.0
const MIX := [-22.0,-21.0,-22.0,-22.0,-21.0,-22.0]
const BAKE_SAMPLES_PER_FRAME := 4096
var _lanes: Array[Dictionary] = []
var _clips: Dictionary = {}
var _bakes: Dictionary[int,BedBake] = {}
var _audible_scene := -1
var _scene := -1
var _wanted := false

func _ready() -> void:
	for _i in 2:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		voice.name = "AmbienceVoice"
		add_child(voice)
		_lanes.append({"voice":voice,"scene":-1,"gain":0.0})
	# Prepare Meridian's spawn bed while the title is visible, without
	# playing it or generating an entire loop on a single frame.
	_queue_bed(Zone.DECK)

func set_scene(scene: int, wanted: bool, suppress_weather := false) -> void:
	scene = clampi(scene,Zone.INTERIOR,Zone.BASIN)
	if suppress_weather:
		scene = RADIO_VARIANT[scene]
	if _scene==scene and _wanted==wanted:
		return
	_scene = scene
	_wanted = wanted
	set_process(true)
	if not wanted:
		return
	if scene>=Zone.INTERIOR_RADIO:
		# Warm the environmental bed in slices before the player turns the
		# station off again. Only fan/engine/cavity remain in the clean bed.
		_queue_bed(scene-Zone.INTERIOR_RADIO)
	for lane: Dictionary in _lanes:
		if int(lane.scene)==scene:
			_start(lane,scene)
			return
	var target: Dictionary = _lanes[0] if float(_lanes[0].gain)<=float(_lanes[1].gain) else _lanes[1]
	target.voice.stop()
	target.gain = 0.0
	target.scene = scene
	_start(target,scene)

func _start(lane: Dictionary,scene: int) -> void:
	var voice: AudioStreamPlayer = lane.voice
	if voice.playing:
		_audible_scene = scene
		return
	if not _clips.has(scene):
		_queue_bed(scene)
		return
	voice.stream = _clips[scene]
	voice.volume_db = -60.0
	voice.play()
	_audible_scene = scene

func _queue_bed(scene: int) -> void:
	if not _clips.has(scene) and not _bakes.has(scene):
		_bakes[scene] = BedBake.new(scene)
	set_process(true)

func _bake_bed_slice() -> void:
	if _bakes.is_empty():
		return
	var scene: int = _scene if _wanted and _bakes.has(_scene) else _bakes.keys()[0]
	var job: BedBake = _bakes[scene]
	if not job.advance(BAKE_SAMPLES_PER_FRAME):
		return
	_clips[scene] = job.clip()
	_bakes.erase(scene)
	if _wanted and scene==_scene:
		for lane: Dictionary in _lanes:
			if int(lane.scene)==scene:
				_start(lane,scene)
				break

func _process(delta: float) -> void:
	_bake_bed_slice()
	var moving := false
	for lane: Dictionary in _lanes:
		var scene: int = lane.scene
		var voice: AudioStreamPlayer = lane.voice
		# Start fading weather even if the newly requested quiet clip is
		# still being baked; a cold zone may take several render slices.
		var fading_weather := _scene>=Zone.INTERIOR_RADIO and scene<Zone.INTERIOR_RADIO
		var target := 1.0 if _wanted and scene>=0 and scene==_audible_scene and not fading_weather else 0.0
		lane.gain = move_toward(float(lane.gain),target,delta*(1.7 if target>0.5 else 2.4))
		if scene>=0:
			var gain: float = lane.gain
			voice.volume_db = float(MIX[scene])+linear_to_db(maxf(.0008,gain))
			if gain<=.0008 and target==0.0 and voice.playing:
				voice.stop()
		moving = moving or absf(float(lane.gain)-target)>.0001
	if not moving and _bakes.is_empty():
		set_process(false)

## Periodic original environmental audio, with a short tail/head overlap
## so the loop seam stays quiet. Synthesis and PCM encoding share a budget.
class BedBake extends RefCounted:
	const COUNT := int(LEG*RATE)
	const OVERLAP := 1680
	var scene: int
	var base_scene: int
	var quiet: bool
	var random := RandomNumberGenerator.new()
	var dry := PackedFloat32Array()
	var data := PackedByteArray()
	var low := 0.0
	var lower := 0.0
	var hiss := 0.0
	var synthesized := 0
	var encoded := 0

	func _init(zone: int) -> void:
		scene = zone
		quiet = scene>=Zone.INTERIOR_RADIO
		base_scene = scene-Zone.INTERIOR_RADIO if quiet else scene
		random.seed = 883+base_scene*1069
		dry.resize(COUNT+OVERLAP)
		data.resize(COUNT*2)

	func advance(budget: int) -> bool:
		var generate := mini(budget,dry.size()-synthesized)
		for i in range(synthesized,synthesized+generate):
			var time := float(i)/RATE
			var raw := random.randf_range(-1.0,1.0)
			low = lerpf(low,raw,.043)
			lower = lerpf(lower,low,.021)
			hiss = lerpf(hiss,raw,.19)
			var air := low*.79+(hiss-low)*.16
			var breath := .58+.28*sin(TAU*.50*time+.29)+.13*cos(TAU*.75*time+1.39)
			match base_scene:
				Zone.INTERIOR:
					var fan := sin(TAU*48.0*time+.21*sin(TAU*.25*time))*.084
					var ducts := sin(TAU*96.0*time)*.031 + sin(TAU*147.0*time)*.012
					dry[i] = fan+ducts if quiet else air*.49+fan+ducts
				Zone.DECK:
					var engine := sin(TAU*38.0*time)*(.064+.026*sin(TAU*.25*time)) + sin(TAU*76.0*time)*.031
					dry[i] = engine if quiet else engine+air*(.79+breath*.48)+lower*.52
				_:
					var cavity := sin(TAU*51.0*time+.8*sin(TAU*.25*time))*.03*breath
					var wind := air*1.20+lower*.83
					dry[i] = cavity if quiet else wind*(.59+breath*.81)+cavity
		synthesized += generate
		var encode := mini(budget-generate,COUNT-encoded)
		for i in range(encoded,encoded+encode):
			var value := dry[i]
			if i<OVERLAP:
				var mix_factor := smoothstep(0.0,float(OVERLAP),float(i))
				value = lerpf(dry[COUNT+i],value,mix_factor)
			data.encode_s16(i*2,roundi(clampf(value,-.8,.8)*32767.0))
		encoded += encode
		return encoded==COUNT

	func clip() -> AudioStreamWAV:
		var track := AudioStreamWAV.new()
		track.format = AudioStreamWAV.FORMAT_16_BITS
		track.mix_rate = RATE
		track.loop_mode = AudioStreamWAV.LOOP_FORWARD
		track.loop_begin = 0
		track.loop_end = COUNT
		track.data = data
		return track

## Offline/reference entry point. Runtime always finishes a loop in slices.
static func render_bed(scene: int) -> AudioStreamWAV:
	var job := BedBake.new(scene)
	job.advance(BedBake.COUNT*2+BedBake.OVERLAP)
	return job.clip()
