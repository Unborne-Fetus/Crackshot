extends Node
## Subtle original environmental beds, with two persistent voices for
## movement between spaces. Do not start any stream until play is armed.
enum Zone { INTERIOR, DECK, BASIN }
const RATE := 12000
const LEG := 4.0
const MIX := [-22.0,-21.0,-22.0]
var _lanes: Array[Dictionary] = []
var _clips: Dictionary = {}
var _scene := -1
var _wanted := false

func _ready() -> void:
	for _i in 2:
		var voice := AudioStreamPlayer.new()
		voice.name = "AmbienceVoice"
		add_child(voice)
		_lanes.append({"voice":voice,"scene":-1,"gain":0.0})
	set_process(false)

func set_scene(scene: int, wanted: bool) -> void:
	scene = clampi(scene,Zone.INTERIOR,Zone.BASIN)
	if _scene==scene and _wanted==wanted:
		return
	_scene = scene
	_wanted = wanted
	set_process(true)
	if not wanted:
		return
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
		return
	if not _clips.has(scene):
		_clips[scene] = render_bed(scene)
	voice.stream = _clips[scene]
	voice.volume_db = -60.0
	voice.play()

func _process(delta: float) -> void:
	var moving := false
	for lane: Dictionary in _lanes:
		var scene: int = lane.scene
		var voice: AudioStreamPlayer = lane.voice
		var target := 1.0 if _wanted and scene==_scene else 0.0
		lane.gain = move_toward(float(lane.gain),target,delta*(1.7 if target>0.5 else 2.4))
		if scene>=0:
			var gain: float = lane.gain
			voice.volume_db = float(MIX[scene])+linear_to_db(maxf(.0008,gain))
			if gain<=.0008 and target==0.0 and voice.playing:
				voice.stop()
		moving = moving or absf(float(lane.gain)-target)>.0001
	if not moving:
		set_process(false)

## A generated periodic bed, not a copyrighted recording. The filtered
## noise is prewarmed and short tail/head overlap keeps the seam quiet.
static func render_bed(scene: int) -> AudioStreamWAV:
	var random := RandomNumberGenerator.new()
	random.seed = 883+scene*1069
	var count := int(LEG*RATE)
	var overlap := 1680
	var dry := PackedFloat32Array()
	dry.resize(count+overlap)
	var low := 0.0
	var lower := 0.0
	var hiss := 0.0
	for i in count+overlap:
		var time := float(i)/RATE
		var raw := random.randf_range(-1.0,1.0)
		low = lerpf(low,raw,.043)
		lower = lerpf(lower,low,.021)
		hiss = lerpf(hiss,raw,.19)
		var air := low*.79+(hiss-low)*.16
		var breath := .58+.28*sin(TAU*.50*time+.29)+.13*cos(TAU*.75*time+1.39)
		match scene:
			Zone.INTERIOR:
				var fan := sin(TAU*48.0*time+.21*sin(TAU*.25*time))*.084
				var ducts := sin(TAU*96.0*time)*.031 + sin(TAU*147.0*time)*.012
				dry[i] = air*.49+fan+ducts
			Zone.DECK:
				var engine := sin(TAU*38.0*time)*(.064+.026*sin(TAU*.25*time)) + sin(TAU*76.0*time)*.031
				dry[i] = engine + air*(.79+breath*.48) + lower*.52
			_:
				var cavity := sin(TAU*51.0*time+.8*sin(TAU*.25*time))*.03*breath
				dry[i] = (air*1.20+lower*.83)*(.59+breath*.81)+cavity
	var data := PackedByteArray()
	data.resize(count*2)
	for i in count:
		var value := dry[i]
		if i<overlap:
			var mix_factor := smoothstep(0.0,float(overlap),float(i))
			value = lerpf(dry[count+i],value,mix_factor)
		data.encode_s16(i*2,roundi(clampf(value,-.8,.8)*32767.0))
	var track := AudioStreamWAV.new()
	track.format = AudioStreamWAV.FORMAT_16_BITS
	track.mix_rate = RATE
	track.loop_mode = AudioStreamWAV.LOOP_FORWARD
	track.loop_begin = 0
	track.loop_end = count
	track.data = data
	return track
