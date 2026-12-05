extends AudioStreamPlayer
## Complete radio catalogue lives in the exported game pack. Nothing is
## loaded at startup; at most one compressed music resource is held at a time.

signal station_changed

const Catalogue := preload("res://scripts/field_radio_catalog.gd")
const STATION_DB := -25.0
var tuned := false
var loading := false
var unavailable := false
var track_index := 0
var _suspended := false
var _load_ticket := 0

func _ready() -> void:
	bus = &"Master"
	volume_db = STATION_DB
	playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	finished.connect(_next_track)

func toggle_station() -> void:
	if tuned:
		_stop_station()
		return
	tuned = true
	unavailable = false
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
	_stop_station()
	track_index = 0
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

func _stop_station() -> void:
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
	track_index = (track_index + 1) % Catalogue.TRACKS.size()
	stream = null
	if not _suspended:
		_queue_track()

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
		_stop_station()
		unavailable = true
		station_changed.emit()
		return
	loading = false
	stream = recording
	stream_paused = false
	play()
	station_changed.emit()
