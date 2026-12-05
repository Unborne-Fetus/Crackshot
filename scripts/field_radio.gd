extends AudioStreamPlayer
## Vector Velocity's exact masters, fetched one at a time only while the player
## has explicitly tuned this radio. Never access local saves or record anything.

signal station_changed

const Catalogue := preload("res://scripts/field_radio_catalog.gd")
const STATION_DB := -25.0
const REQUEST_TIMEOUT := 35.0
var tuned := false
var loading := false
var unavailable := false
var track_index := 0
var _suspended := false
var _request: HTTPRequest
var _ready_stream: AudioStreamMP3
var _request_epoch := 0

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
		_download_track()
	else:
		station_changed.emit()

func set_suspended(value: bool) -> void:
	if value == _suspended:
		return
	_suspended = value
	if not tuned:
		return
	if stream_paused or playing:
		stream_paused = value
	elif not value:
		_continue_station()

func clear_station() -> void:
	_stop_station()
	track_index = 0
	_suspended = false

func status_text() -> String:
	if unavailable:
		return "RADIO OFFLINE / TAP TO RETRY"
	if loading:
		return "LOADING VECTOR VELOCITY RADIO..."
	if tuned and (playing or _ready_stream!=null):
		var song: Array = Catalogue.TRACKS[track_index]
		return "%s / %s" % [song[0],song[1]]
	return ""

func _stop_station() -> void:
	tuned = false
	loading = false
	unavailable = false
	_abandon_request()
	stop()
	stream = null
	_ready_stream = null
	station_changed.emit()

func _abandon_request() -> void:
	_request_epoch += 1
	if is_instance_valid(_request):
		_request.cancel_request()
		_request.queue_free()
		_request = null

func _continue_station() -> void:
	if _suspended or not tuned:
		return
	if _ready_stream!=null:
		stream = _ready_stream
		_ready_stream = null
		stream_paused = false
		play()
		station_changed.emit()
	elif not loading:
		_download_track()

func _next_track() -> void:
	if not tuned:
		return
	track_index = (track_index + 1) % Catalogue.TRACKS.size()
	stream = null
	_continue_station()

func _download_track() -> void:
	_abandon_request()
	loading = true
	station_changed.emit()
	_request = HTTPRequest.new()
	_request.accept_gzip = false
	_request.max_redirects = 0
	_request.timeout = REQUEST_TIMEOUT
	_request.body_size_limit = mini(Catalogue.MAX_BYTES,int(Catalogue.TRACKS[track_index][3]))
	add_child(_request)
	_request.request_completed.connect(_on_download.bind(_request_epoch))
	if _request.request(Catalogue.track_url(track_index)) != OK:
		_fail_download()

func _on_download(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray, epoch: int) -> void:
	if epoch!=_request_epoch or not tuned:
		return
	_abandon_request()
	loading = false
	if result!=HTTPRequest.RESULT_SUCCESS or code!=200 or not _matches_track(track_index,body):
		_fail_download()
		return
	_ready_stream = AudioStreamMP3.load_from_buffer(body)
	if _ready_stream==null or _ready_stream.get_length()<=0.0:
		_fail_download()
		return
	_continue_station()
	station_changed.emit()

func _fail_download() -> void:
	_stop_station()
	unavailable = true
	station_changed.emit()

static func _matches_track(index: int, body: PackedByteArray) -> bool:
	var track: Array = Catalogue.TRACKS[index]
	if body.size()!=int(track[3]) or body.size()>Catalogue.MAX_BYTES:
		return false
	var digest := HashingContext.new()
	return digest.start(HashingContext.HASH_SHA256)==OK and digest.update(body)==OK and digest.finish().hex_encode()==str(track[4])
