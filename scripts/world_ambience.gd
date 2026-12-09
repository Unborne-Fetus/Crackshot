extends Node
## Subtle original environmental beds, with two persistent voices for
## movement between spaces. Do not start any stream until play is armed.
enum Zone { INTERIOR, DECK, BASIN, INTERIOR_RADIO, DECK_RADIO, BASIN_RADIO }
const RADIO_VARIANT := [Zone.INTERIOR_RADIO,Zone.DECK_RADIO,Zone.BASIN_RADIO]
const JUKEBOX_TRACKS := ["INTERIOR AMBIENCE","ATRIUM AMBIENCE","BASIN AMBIENCE","INTERIOR / QUIET","ATRIUM / QUIET","BASIN / QUIET","WESTERN BACKGROUND SCORE"]
const RATE := 12000
const LEG := 4.0
const BASIN_LEG := 12.0
const BASIN_WIND_PATH := "res://audio/ambience/basin_wind.res"
const BASIN_WIND: AudioStreamWAV = preload("res://audio/ambience/basin_wind.res")
const MIX := [-20.0,-23.0,-23.0,-22.0,-21.0,-22.0]
const SCORE_VOLUME_DB := -6.0
# Reduce surf-like noise and gusts without weakening the ship's engine bed.
const OUTDOOR_WEATHER_MIX := .22
const SCORE_RATE := 12000
const SCORE_SECONDS := 32
const SCORE_SAMPLES := SCORE_RATE*SCORE_SECONDS
const SCORE_MELODY := [57,64,67,69,0,67,64,62,55,62,65,67,0,65,62,60,53,60,64,65,0,64,60,57,55,62,64,60,0,57,55,0,
	64,69,72,71,0,67,64,69,67,62,65,69,0,65,62,67,60,64,65,72,69,0,65,64,62,59,64,67,0,64,57,0]
const SCORE_BASS := [45,45,43,43,41,41,43,40,45,45,43,43,41,41,43,40]
var _score: AudioStreamPlayer
var _score_pcm := PackedByteArray()
var _score_cursor := 0
var _score_gain := 0.0
var _score_held := false
const BAKE_SAMPLES_PER_FRAME := 4096
var _lanes: Array[Dictionary] = []
var _clips: Dictionary = {}
var _bakes: Dictionary[int,BedBake] = {}
var _basin_clip_frames := 0
var _audible_scene := -1
var _scene := -1
var _wanted := false
var _manual_selection := -1
var _manual_dirty := false
var _playback_suspended := false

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
	_score = AudioStreamPlayer.new()
	_score.name = "WesternBackgroundScore"
	_score.bus = &"Music"
	_score.volume_db = -60.0
	add_child(_score)
	_score_pcm.resize(SCORE_SAMPLES*2)

func set_playback_suspended(value: bool) -> void:
	if value==_playback_suspended:
		return
	_playback_suspended=value
	for lane: Dictionary in _lanes:
		var voice: AudioStreamPlayer = lane.voice
		voice.stream_paused=value
	_score.stream_paused=value or _score_held
	if not value:
		set_process(true)

func set_manual_selection(selection: int) -> void:
	var next := clampi(selection,-1,JUKEBOX_TRACKS.size()-1)
	if next!=_manual_selection:
		_manual_selection=next
		_manual_dirty=true
		set_process(true)

func set_scene(scene: int, wanted: bool, suppress_weather := false, covered_bore := false) -> void:
	scene = clampi(scene,Zone.INTERIOR,Zone.BASIN)
	if suppress_weather:
		scene = RADIO_VARIANT[scene]
	elif _manual_selection>=0 and _manual_selection<Zone.BASIN_RADIO+1:
		scene = _manual_selection
	elif covered_bore and scene==Zone.BASIN:
		scene = Zone.BASIN_RADIO
	if _scene==scene and _wanted==wanted and not _manual_dirty:
		return
	_manual_dirty=false
	_scene = scene
	_wanted = wanted
	set_process(true)
	if not wanted or _manual_selection==6:
		return
	if scene>=Zone.INTERIOR_RADIO:
		# Warm the environmental bed in slices before the player turns the
		# station off again. Only fan/engine/cavity remain in the clean bed.
		_queue_bed(scene-Zone.INTERIOR_RADIO)
	_try_start_requested_bed()

func _try_start_requested_bed() -> void:
	if not _wanted or _manual_selection==6:
		return
	for lane: Dictionary in _lanes:
		if int(lane.scene)==_scene and lane.voice.playing:
			_audible_scene=_scene
			return
	if not _clips.has(_scene):
		_queue_bed(_scene)
		return
	# A third zone can arrive while both mixer slots are still audible.
	# Let the in-progress fade release its outgoing voice instead of
	# cutting a half-volume clip (or the current scene) mid-sample.
	for lane: Dictionary in _lanes:
		if not lane.voice.playing:
			lane.gain=0.0
			lane.scene=_scene
			_start(lane,_scene)
			return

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
	voice.stream_paused=_playback_suspended
	_audible_scene = scene

func _queue_bed(scene: int) -> void:
	if scene==Zone.BASIN:
		# Preserve the existing bed through the first transition frame.
		# Then use the packaged PCM rather than synthesizing in play.
		if not _clips.has(scene) and _basin_clip_frames==0:
			_basin_clip_frames = 2
	elif not _clips.has(scene) and not _bakes.has(scene):
		_bakes[scene] = BedBake.new(scene)
	set_process(true)

func _bake_bed_slice() -> void:
	if _basin_clip_frames>0:
		_basin_clip_frames -= 1
		if _basin_clip_frames==0:
			_clips[Zone.BASIN] = BASIN_WIND
	if _bakes.is_empty():
		return
	var scene: int = _scene if _wanted and _bakes.has(_scene) else _bakes.keys()[0]
	var job: BedBake = _bakes[scene]
	if not job.advance(BAKE_SAMPLES_PER_FRAME):
		return
	_clips[scene] = job.clip()
	_bakes.erase(scene)

func _process(delta: float) -> void:
	# Keep the exact mix, stream and playhead through a report overlay.
	if _playback_suspended:
		return
	var bed_work := not _bakes.is_empty()
	_bake_bed_slice()
	_try_start_requested_bed()
	var moving := false
	# Match both ramps for an ordinary room/deck/basin crossfade. A
	# radio interrupt still clears the old weather bed at the faster rate.
	var overlap: bool = _wanted and _manual_selection!=6 and _scene<Zone.INTERIOR_RADIO \
		and _lanes[0].voice.playing and _lanes[1].voice.playing
	for lane: Dictionary in _lanes:
		var scene: int = lane.scene
		var voice: AudioStreamPlayer = lane.voice
		# Start fading weather even if the newly requested quiet clip is
		# still being baked; a cold zone may take several render slices.
		var fading_weather := _scene>=Zone.INTERIOR_RADIO and scene<Zone.INTERIOR_RADIO
		var target := 1.0 if _wanted and _manual_selection!=6 and scene>=0 and scene==_audible_scene and not fading_weather else 0.0
		lane.gain = move_toward(float(lane.gain),target,delta*(1.7 if target>.5 or overlap else 2.4))
		if scene>=0:
			var gain: float = lane.gain
			# Keep equal power near the midpoint instead of dipping 3 dB
			# when crossing a volume boundary. There is no compressor on
			# the Music or SFX bus, and steady-state gains are unchanged.
			var shaped := sin(gain*PI*.5)
			voice.volume_db = float(MIX[scene])+linear_to_db(maxf(.0008,shaped))
			if gain<=.0008 and target==0.0 and voice.playing:
				voice.stop()
		moving = moving or absf(float(lane.gain)-target)>.0001
	var score_wanted := _wanted and _manual_selection==6
	var held := not _wanted and _manual_selection==6 and (_score.playing or _score.stream_paused)
	if held!=_score_held:
		_score_held=held
		if (_score.playing or _score.stream_paused) and (held or score_wanted):
			_score.stream_paused=held
		elif _score.playing or _score.stream_paused:
			_score.stop()
			_score.stream_paused=false
			_score_gain=0.0
	# Share the ambience bake budget: don't compete with a cold zone.
	if not bed_work and _bakes.is_empty() and _score.stream == null:
		_bake_score_slice()
	if score_wanted and _score.stream != null and not _score.playing:
		_score.play()
		_score.stream_paused=_playback_suspended
	if not _score_held:
		_score_gain = move_toward(_score_gain,1.0 if score_wanted and _score.playing else 0.0,delta*(.8 if score_wanted else 2.4))
		_score.volume_db = SCORE_VOLUME_DB + linear_to_db(maxf(.0008,_score_gain))
		if not score_wanted and _score_gain <= .0008 and _score.playing:
			_score.stop()
	# A cold outdoor loop or a third zone waiting for a voice may be the
	# only remaining work. The next tick can use the voice released above.
	var waiting_for_bed := _wanted and _manual_selection!=6 and _audible_scene!=_scene
	if not moving and not waiting_for_bed and _basin_clip_frames==0 and _bakes.is_empty() and _score.stream != null \
		and (not _score.playing or _score_held or (score_wanted and is_equal_approx(_score_gain,1.0))):
		set_process(false)

func _bake_score_slice() -> void:
	# Original acoustic-inspired arrangement. Procedural timbres, not
	# recorded instruments or a reproduction of an existing soundtrack.
	var end := mini(SCORE_SAMPLES,_score_cursor+BAKE_SAMPLES_PER_FRAME)
	for i in range(_score_cursor,end):
		var t := float(i)/SCORE_RATE
		var beat := mini(SCORE_MELODY.size()-1,int(t*2.0))
		var note: int = SCORE_MELODY[beat]
		var age := fmod(t,.5)
		var value := 0.0
		if note>0:
			value += _pluck(note,age)*.30
		# Let phrase-end notes breathe; a delayed breathy whistle doubles
		# selected original notes in the second phrase rather than every beat.
		if beat>=32 and beat%8 in [0,1,4,5] and note>0:
			value += _breathy_whistle(note+12,age)*.12
		var bass: int = SCORE_BASS[mini(SCORE_BASS.size()-1,int(t/2.0))]
		value += _pluck(bass,fmod(t,2.0))*.26
		value += _pluck(bass+7,fmod(t+1.0,2.0))*.09
		# Alternating picked strings and a sparse, soft wooden pulse.
		var offbeat := fmod(t+.25,.5)
		value += _pluck(bass+12+(7 if beat%4==2 else 0),offbeat)*(.07 if beat%2==0 else .035)
		# No fixed half-second brush transient over the musical notes.
		var tap_age := fmod(t,2.0)
		value += (sin(TAU*142.0*tap_age)+.31*sin(TAU*217.0*tap_age))*exp(-tap_age*30.0)*smoothstep(0.0,.004,tap_age)*.025
		var seam := smoothstep(0.0,.04,t)*(1.0-smoothstep(float(SCORE_SECONDS)-.3,float(SCORE_SECONDS),t))
		_score_pcm.encode_s16(i*2,roundi(clampf(value*seam,-.8,.8)*32767.0))
	_score_cursor = end
	if _score_cursor==SCORE_SAMPLES:
		var clip := AudioStreamWAV.new()
		clip.format = AudioStreamWAV.FORMAT_16_BITS
		clip.mix_rate = SCORE_RATE
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = SCORE_SAMPLES
		clip.data = _score_pcm
		_score.stream = clip
		_score_pcm.clear()

static func _pluck(note: int, age: float) -> float:
	var hz := 440.0*pow(2.0,(float(note)-69.0)/12.0)
	var phase := TAU*hz*age
	# Simulate the unevenly damped partials and a short wooden soundboard
	# resonance of a picked string rather than a pure sustained sine lead.
	var string := sin(phase)+.46*sin(phase*2.001)*exp(-age*6.0)+.27*sin(phase*3.006)*exp(-age*9.0)+.16*sin(phase*4.015)*exp(-age*17.0)
	var board := .12*sin(TAU*173.0*age)*exp(-age*22.0)
	return (string*exp(-age*4.8)+board)*smoothstep(0.0,.005,age)

static func _breathy_whistle(note: int,age: float) -> float:
	var hz := 440.0*pow(2.0,(float(note)-69.0)/12.0)
	var phase := TAU*hz*age+.20*sin(TAU*5.1*age)
	var envelope := smoothstep(0.0,.067,age)*(1.0-smoothstep(.32,.5,age))
	return (sin(phase)+.07*sin(phase*2.0)+.025*sin(TAU*1877.0*age)*sin(TAU*769.0*age))*envelope

## Periodic original environmental audio, with a short tail/head overlap
## so the loop seam stays quiet. Synthesis and PCM encoding share a budget.
class BedBake extends RefCounted:
	const OVERLAP := 1680
	var count: int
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
		# Only the open Basin needs long-scale wind variation. Keep the
		# short interior, deck and radio-safe PCM allocations unchanged.
		count = int((BASIN_LEG if scene==Zone.BASIN else LEG)*RATE)
		dry.resize(count+OVERLAP)
		data.resize(count*2)

	func advance(budget: int) -> bool:
		var generate := mini(budget,dry.size()-synthesized)
		for i in range(synthesized,synthesized+generate):
			var time := float(i)/RATE
			# Radio-safe fan, engine and cavity have no noise states. A
			# cold zone only calculates the effects it will actually hear.
			if quiet:
				match base_scene:
					Zone.INTERIOR:
						var fan := sin(TAU*48.0*time+.21*sin(TAU*.25*time))*.084
						var ducts := sin(TAU*96.0*time)*.031 + sin(TAU*147.0*time)*.012
						dry[i] = fan+ducts
					Zone.DECK:
						dry[i] = sin(TAU*38.0*time)*(.064+.026*sin(TAU*.25*time)) + sin(TAU*76.0*time)*.031
					_:
						dry[i] = sin(TAU*51.0*time+.8*sin(TAU*.25*time))*.03*_breath(time)
				continue
			var raw := random.randf_range(-1.0,1.0)
			low = lerpf(low,raw,.043)
			hiss = lerpf(hiss,raw,.19)
			var air := low*.79+(hiss-low)*.16
			if base_scene==Zone.BASIN:
				lower = lerpf(lower,low,.021)
				# Slow fronts and fine, diffuse grit on different envelopes;
				# no repeated synthetic chirp, flutter or deck-like creak.
				var phase := TAU*time/BASIN_LEG
				var swell := .82+.14*sin(phase-.7)+.10*cos(2.0*phase+1.3)+.055*sin(3.0*phase-.25)
				var grit := .12+.036*sin(2.0*phase-.6)+.021*cos(5.0*phase+.25)
				var wash := (air*.86+lower*.48)*swell + (hiss-low)*grit
				var cavity := sin(TAU*51.0*time+.31*sin(phase+.5))*.026*(.5+.38*swell)
				dry[i] = wash*OUTDOOR_WEATHER_MIX+cavity
				continue
			var creak := sin(TAU*(103.0*time+1.8*sin(TAU*.25*time)))*pow(maxf(0.0,sin(TAU*.25*time+.4)),12.0)*.035
			if base_scene == Zone.INTERIOR:
				var fan := sin(TAU*48.0*time+.21*sin(TAU*.25*time))*.084
				var ducts := sin(TAU*96.0*time)*.031 + sin(TAU*147.0*time)*.012
				var chime := sin(TAU*541.0*time)*pow(maxf(0.0,sin(TAU*.25*time-1.1)),28.0)*.014
				dry[i] = air*.57+fan+ducts+creak*.65+chime*.55
				continue
			lower = lerpf(lower,low,.021)
			var breath := _breath(time)
			var distant := sin(TAU*(780.0*time+19.0*sin(TAU*.75*time)))*pow(maxf(0.0,sin(TAU*.50*time-.8)),22.0)*.028
			# Keep the breeze diffuse; the old .8s high-frequency gust was
			# an identical brushing beat across the whole deck and Basin.
			var grit := (hiss-low)*.034*pow(maxf(0.0,breath-.22),1.5)
			var gust := (hiss-low)*pow(maxf(0.0,cos(TAU*.25*time-1.8)),4.0)*.12
			var engine := sin(TAU*38.0*time)*(.064+.026*sin(TAU*.25*time)) + sin(TAU*76.0*time)*.031
			var chime := sin(TAU*541.0*time)*pow(maxf(0.0,sin(TAU*.25*time-1.1)),28.0)*.014
			dry[i] = engine+(air*(.90+breath*.55)+lower*.32+gust*.45)*OUTDOOR_WEATHER_MIX+creak+grit+distant*.45+chime
		synthesized += generate
		var encode := mini(budget-generate,count-encoded)
		for i in range(encoded,encoded+encode):
			var value := dry[i]
			if i<OVERLAP:
				var mix_factor := smoothstep(0.0,float(OVERLAP),float(i))
				value = lerpf(dry[count+i],value,mix_factor)
			data.encode_s16(i*2,roundi(clampf(value,-.8,.8)*32767.0))
		encoded += encode
		return encoded==count

	static func _breath(time: float) -> float:
		return .58+.28*sin(TAU*.50*time+.29)+.13*cos(TAU*.75*time+1.39)

	func clip() -> AudioStreamWAV:
		var track := AudioStreamWAV.new()
		track.format = AudioStreamWAV.FORMAT_16_BITS
		track.mix_rate = RATE
		track.loop_mode = AudioStreamWAV.LOOP_FORWARD
		track.loop_begin = 0
		track.loop_end = count
		track.data = data
		return track

## Offline/reference entry point. Runtime always finishes a loop in slices.
static func render_bed(scene: int) -> AudioStreamWAV:
	var job := BedBake.new(scene)
	job.advance(job.count*2+BedBake.OVERLAP)
	return job.clip()
