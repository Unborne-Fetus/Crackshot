extends AudioStreamPlayer
## Complete radio catalogue lives in the exported game pack. Nothing is
## loaded at startup; at most one compressed music resource is held at a time.

signal station_changed

const Catalogue := preload("res://scripts/field_radio_catalog.gd")
const STATION_DB := -6.0
const SPEAKER_BUS := &"FieldRadioSpeaker"
const SPEAKER_LOW_HZ := 270.0
const SPEAKER_HIGH_HZ := 3850.0
var tuned := false
var loading := false
var unavailable := false
var track_index := -1
var _track_bag: Array[int] = []
var _station_rng := RandomNumberGenerator.new()
var _suspended := false
var _load_ticket := 0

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
	AudioServer.set_bus_send(index,&"Master")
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
	return tuned and playing and not stream_paused and not _suspended

func can_skip() -> bool:
	return tuned and not _suspended

func suppresses_ambient_weather() -> bool:
	# Keep the bed quiet during the one-frame handoff between recordings.
	return can_skip()

func skip_track() -> bool:
	if not can_skip():
		return false
	_next_track()
	return true

func toggle_station() -> void:
	if tuned:
		stop_station()
		return
	tuned = true
	unavailable = false
	_advance_shuffle()
	if not _suspended:
		_queue_track()
	else:
		station_changed.emit()

func set_suspended(value: bool) -> void:
	if value == _suspended:
		return
	_suspended = value
	if not tuned:
		return
	if value and loading:
		_load_ticket += 1
		loading = false
		station_changed.emit()
	if stream_paused or playing:
		stream_paused = value
	elif not value and not loading:
		_queue_track()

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
	if tuned and playing:
		var song: Array = Catalogue.TRACKS[track_index]
		return "%s / %s" % [song[0],song[1]]
	return ""

func stop_station() -> void:
	if not tuned and not loading and not unavailable and stream==null:
		return
	_load_ticket += 1
	tuned = false
	loading = false
	unavailable = false
	stop()
	stream_paused = false
	stream = null
	station_changed.emit()

func _next_track() -> void:
	if not tuned:
		return
	_advance_shuffle()
	stop()
	stream = null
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
	if ticket!=_load_ticket or not tuned or _suspended or index!=track_index:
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
	station_changed.emit()
