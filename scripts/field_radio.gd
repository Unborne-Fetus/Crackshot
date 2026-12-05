extends AudioStreamPlayer
## Complete radio catalogue lives in the exported game pack. Nothing is
## loaded at startup; at most one compressed music resource is held at a time.

signal station_changed

const Catalogue := preload("res://scripts/field_radio_catalog.gd")
const STATION_DB := -6.0
const SPEAKER_BUS := &"FieldRadioSpeaker"
const SPEAKER_LOW_HZ := 270.0
const SPEAKER_HIGH_HZ := 3850.0
# Kept quiet and routed through the same speaker/Master path as the music.
const CRACKLE_DB := -27.0
const CRACKLE_RATE := 16000
const CRACKLE_SECONDS := 7
var tuned := false
var manually_paused := false
var loading := false
var unavailable := false
var track_index := -1
var _track_bag: Array[int] = []
var _station_rng := RandomNumberGenerator.new()
var _suspended := false
var _load_ticket := 0
var _crackle: AudioStreamPlayer

func _ready() -> void:
	_station_rng.randomize()
	_install_speaker_bus()
	bus = SPEAKER_BUS
	volume_db = STATION_DB
	playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	finished.connect(_next_track)

func _install_speaker_bus() -> void:
	if AudioServer.get_bus_index(SPEAKER_BUS)>=0:
		return
	var index := AudioServer.get_bus_count()
	AudioServer.add_bus()
	AudioServer.set_bus_name(index,SPEAKER_BUS)
	AudioServer.set_bus_send(index,&"Music")
	# Narrow the speaker band and emphasize the vocal range without adding
	# noise or compression artifacts to quieter recordings.
	var rumble_cut := AudioEffectHighPassFilter.new()
	rumble_cut.cutoff_hz = SPEAKER_LOW_HZ
	rumble_cut.resonance = .35
	AudioServer.add_bus_effect(index,rumble_cut)
	var speaker_rolloff := AudioEffectLowPassFilter.new()
	speaker_rolloff.cutoff_hz = SPEAKER_HIGH_HZ
	speaker_rolloff.resonance = .42
	AudioServer.add_bus_effect(index,speaker_rolloff)
	var presence := AudioEffectEQ6.new()
	presence.set_band_gain_db(3,2.5) # 1.2 kHz, below the sibilance range.
	AudioServer.add_bus_effect(index,presence)

func is_audible() -> bool:
	return tuned and playing and not stream_paused and not _suspended and not manually_paused

func can_skip() -> bool:
	return tuned and not _suspended and not manually_paused

func suppresses_ambient_weather() -> bool:
	# Keep the bed quiet during the one-frame handoff between recordings.
	return can_skip()

func skip_track() -> bool:
	if not can_skip():
		return false
	_next_track()
	return true

func select_track(index: int) -> bool:
	# Deliberate jukebox choice uses the same lazy, single-stream transport.
	if index<0 or index>=Catalogue.TRACKS.size():
		return false
	if tuned and track_index==index and (playing or loading or manually_paused):
		manually_paused=false
		_sync_transport()
		return true
	_load_ticket+=1
	loading=false
	stop()
	stream_paused=false
	stream=null
	track_index=index
	_track_bag.erase(index)
	tuned=true
	manually_paused=false
	unavailable=false
	_sync_crackle()
	_sync_transport()
	return true

func toggle_station() -> void:
	if tuned:
		manually_paused = not manually_paused
		_sync_transport()
		return
	tuned = true
	manually_paused = false
	unavailable = false
	_advance_shuffle()
	_sync_transport()

func set_suspended(value: bool) -> void:
	if value == _suspended:
		return
	_suspended = value
	if tuned:
		_sync_transport()

func _sync_transport() -> void:
	var held := _suspended or manually_paused
	if held and loading:
		# Invalidates a pending deferred load but keeps the selected song.
		_load_ticket += 1
		loading = false
	if playing or stream_paused:
		stream_paused = held
	elif not held and not loading:
		_queue_track()
		return
	_sync_crackle()
	station_changed.emit()

func clear_station() -> void:
	stop_station()
	track_index = -1
	_track_bag.clear()
	_suspended = false

func status_text() -> String:
	if unavailable:
		return "RADIO FILE MISSING / REINSTALL OR UPDATE"
	if loading:
		return "LOADING VECTOR VELOCITY RADIO..."
	if tuned and track_index>=0 and (playing or manually_paused):
		var song: Array = Catalogue.TRACKS[track_index]
		return "%s%s / %s" % ["PAUSED  •  " if manually_paused else "",song[0],song[1]]
	return ""

func stop_station() -> void:
	if not tuned and not loading and not unavailable and stream==null:
		return
	_load_ticket += 1
	tuned = false
	manually_paused = false
	loading = false
	unavailable = false
	stop()
	stream_paused = false
	stream = null
	if is_instance_valid(_crackle):
		_crackle.stop()
		_crackle.stream_paused = false
	station_changed.emit()

func _next_track() -> void:
	if not tuned or manually_paused:
		return
	_advance_shuffle()
	stop()
	stream = null
	_sync_crackle()
	if not _suspended:
		_queue_track()

func _advance_shuffle() -> void:
	if _track_bag.is_empty():
		for index in Catalogue.TRACKS.size():
			_track_bag.append(index)
		# Use a private RNG so listening to music never changes game randomness.
		for tail in range(_track_bag.size()-1,0,-1):
			var other := _station_rng.randi_range(0,tail)
			var saved := _track_bag[tail]
			_track_bag[tail] = _track_bag[other]
			_track_bag[other] = saved
		# Protect the cycle boundary without discarding a recording.
		if _track_bag.size()>1 and _track_bag.back()==track_index:
			var tail := _track_bag.size()-1
			var other := _station_rng.randi_range(0,tail-1)
			var saved := _track_bag[tail]
			_track_bag[tail] = _track_bag[other]
			_track_bag[other] = saved
	track_index = _track_bag.pop_back()

func _queue_track() -> void:
	_load_ticket += 1
	loading = true
	station_changed.emit()
	_load_packaged_track.call_deferred(_load_ticket,track_index)

func _load_packaged_track(ticket: int, index: int) -> void:
	if ticket!=_load_ticket or not tuned or _suspended or manually_paused or index!=track_index:
		return
	var path := Catalogue.track_path(index)
	var recording: AudioStreamOggVorbis
	if ResourceLoader.exists(path,"AudioStreamOggVorbis"):
		recording = ResourceLoader.load(path,"AudioStreamOggVorbis",ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamOggVorbis
	if recording==null or recording.get_length()<60.0:
		stop_station()
		unavailable = true
		station_changed.emit()
		return
	loading = false
	stream = recording
	stream_paused = false
	play()
	_sync_crackle()
	station_changed.emit()

func _sync_crackle() -> void:
	if not is_audible():
		if is_instance_valid(_crackle) and _crackle.playing:
			_crackle.stream_paused = true
		return
	if not is_instance_valid(_crackle):
		_crackle = AudioStreamPlayer.new()
		_crackle.name = "SpeakerCrackle"
		_crackle.bus = SPEAKER_BUS
		_crackle.volume_db = CRACKLE_DB
		_crackle.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		_crackle.stream = _make_crackle()
		add_child(_crackle)
	_crackle.stream_paused = false
	if not _crackle.playing:
		_crackle.play()

static func _make_crackle() -> AudioStreamWAV:
	# Tiny irregular receiver clicks over a very quiet high-passed bed.
	# This is a separate local signal; the recordings are not modified.
	var noise_rng := RandomNumberGenerator.new()
	noise_rng.seed = 50981
	var samples := CRACKLE_RATE*CRACKLE_SECONDS
	var bytes := PackedByteArray()
	bytes.resize(samples*2)
	var mark := floori(CRACKLE_RATE/5.0)
	var envelope := 0.0
	var prior := 0.0
	for i in samples:
		if i==mark:
			envelope = noise_rng.randf_range(.10,.27)
			mark += noise_rng.randi_range(floori(CRACKLE_RATE/6.0),CRACKLE_RATE)
		var next := noise_rng.randf_range(-1.0,1.0)
		var edge := clampf((next-prior)*.7,-1.0,1.0)
		prior = next
		# Very short, soft attacks with a seam-free loop.
		envelope *= .979
		var end_fade := minf(1.0,float(mini(i,samples-i-1))/(CRACKLE_RATE*.035))
		bytes.encode_s16(2*i,roundi(32767.0*edge*(.005+envelope)*end_fade))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = CRACKLE_RATE
	wav.data = bytes
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = samples
	return wav
