extends AudioStreamPlayer
## Complete radio catalogue lives in the exported game pack. Nothing is
## loaded at startup; at most one compressed music resource is held at a time.

signal station_changed

const Catalogue := preload("res://scripts/field_radio_catalog.gd")
const Levels := preload("res://scripts/field_radio_levels.gd")
const SALUTE_CUES := preload("res://scripts/sentry_radio_cues.gd")
const FESTIVAL_CUE_VISIBLE := .44
const STATION_DB := -6.0
const DEATH_FADE_SECONDS := 0.8
const SPEAKER_BUS := &"FieldRadioSpeaker"
const SPEAKER_LOW_HZ := 140.0
const SPEAKER_HIGH_HZ := 6800.0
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
var _track_trim_db := 0.0
var _load_ticket := 0
var _crackle: AudioStreamPlayer
var _transport_cue: AudioStreamPlayer
var _cue_count := 0
var _death_fade_left := 0.0
var _cue_waves: Array[AudioStreamWAV] = []
var _festival_track := -1
var _festival_last_time := -1.0
var _festival_since := -1.0
# The desktop player can load the one requested recording in the resource
# worker. Browser exports remain single-threaded.
var _force_async_transport_for_test := false
var _worker_path := ""
var _worker_ticket := -1
var _worker_index := -1
var _crackle_bake: CrackleBake
var _crackle_wave: AudioStreamWAV
const CRACKLE_SLICE := 4096

class CrackleBake:
	var rng := RandomNumberGenerator.new()
	var samples: int
	var rate: int
	var bytes := PackedByteArray()
	var cursor := 0
	var mark: int
	var envelope := 0.0
	var prior := 0.0

	func _init(p_rate: int,p_samples: int) -> void:
		rate=p_rate
		samples=p_samples
		rng.seed=50981
		bytes.resize(samples*2)
		mark=floori(rate/5.0)

	func step(count: int) -> bool:
		var end:=mini(samples,cursor+count)
		for i in range(cursor,end):
			if i==mark:
				envelope=rng.randf_range(.10,.27)
				mark+=rng.randi_range(floori(rate/6.0),rate)
			var next:=rng.randf_range(-1.0,1.0)
			var edge:=clampf((next-prior)*.7,-1.0,1.0)
			prior=next
			envelope*=.979
			var end_fade:=minf(1.0,float(mini(i,samples-i-1))/(rate*.035))
			bytes.encode_s16(2*i,roundi(32767.0*edge*(.005+envelope)*end_fade))
		cursor=end
		return cursor==samples

	func stream() -> AudioStreamWAV:
		var wav:=AudioStreamWAV.new()
		wav.format=AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate=rate
		wav.data=bytes
		wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
		wav.loop_end=samples
		return wav

func _ready() -> void:
	_station_rng.randomize()
	_install_speaker_bus()
	bus = SPEAKER_BUS
	volume_db = STATION_DB
	playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	finished.connect(_next_track)
	if _uses_resource_worker():
		_crackle_bake=CrackleBake.new(CRACKLE_RATE,CRACKLE_RATE*CRACKLE_SECONDS)
	_refresh_process()

func _uses_resource_worker() -> bool:
	return _force_async_transport_for_test or (OS.has_feature("windows") and DisplayServer.get_name()!="headless")

func _refresh_process() -> void:
	set_process(_death_fade_left>0.0 or not _worker_path.is_empty() or _crackle_bake!=null)

func _exit_tree() -> void:
	if not _worker_path.is_empty():
		# A scene reload may delete the receiver during a read. Hand off
		# the disposal to the tree instead of blocking shutdown on the disk.
		_discard_recording(get_tree(),_worker_path)
		_worker_path=""

static func _discard_recording(tree: SceneTree,path: String) -> void:
	var status:=ResourceLoader.load_threaded_get_status(path)
	while status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
		status=ResourceLoader.load_threaded_get_status(path)
	if status in [ResourceLoader.THREAD_LOAD_LOADED,ResourceLoader.THREAD_LOAD_FAILED]:
		ResourceLoader.load_threaded_get(path)

func _install_speaker_bus() -> void:
	if AudioServer.get_bus_index(SPEAKER_BUS)>=0:
		return
	var index := AudioServer.get_bus_count()
	AudioServer.add_bus()
	AudioServer.set_bus_name(index,SPEAKER_BUS)
	AudioServer.set_bus_send(index,&"Music")
	# Keep a recognizable receiver tone without the harsh telephone-band
	# loss of bass and treble on full-length music recordings.
	var rumble_cut := AudioEffectHighPassFilter.new()
	rumble_cut.cutoff_hz = SPEAKER_LOW_HZ
	rumble_cut.resonance = .35
	AudioServer.add_bus_effect(index,rumble_cut)
	var speaker_rolloff := AudioEffectLowPassFilter.new()
	speaker_rolloff.cutoff_hz = SPEAKER_HIGH_HZ
	speaker_rolloff.resonance = .42
	AudioServer.add_bus_effect(index,speaker_rolloff)
	var presence := AudioEffectEQ6.new()
	presence.set_band_gain_db(3,1.0) # Gentle presence, with more mixer headroom.
	AudioServer.add_bus_effect(index,presence)

func is_audible() -> bool:
	return tuned and playing and not stream_paused and not _suspended and not manually_paused

# Both display rigs follow one authored cue sheet from the existing
# recordings and the same receiver playhead. Audio and transport are unchanged.
func festival_accent_age() -> float:
	if not is_audible():
		_festival_track=-1
		return -1.0
	var at := maxf(0.0,get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency())
	return _sample_festival_cue(track_index,at)

func _sample_festival_cue(track: int,at: float) -> float:
	if track<0 or track>=SALUTE_CUES.TABLE.size() or not is_finite(at):
		return -1.0
	if track!=_festival_track or at<_festival_last_time-.05 or at>_festival_last_time+.5:
		_festival_track=track
		_festival_last_time=at
		_festival_since=at
		return -1.0
	_festival_last_time=at
	var cues: Array = SALUTE_CUES.TABLE[track]
	var index := cues.bsearch(floori(at*1000.0),false)-1
	if index<0:
		return -1.0
	var cue := float(cues[index])*.001
	if cue<_festival_since:
		return -1.0
	var age := at-cue
	return age if age>=0.0 and age<FESTIVAL_CUE_VISIBLE else -1.0

func kickstart_playing() -> bool:
	return is_audible() and track_index>=0 and track_index<Catalogue.TRACKS.size() \
		and Catalogue.TRACKS[track_index][2]=="kickstartmyheart.mp3"

func kickstart_show_requested() -> bool:
	# Match the party freeze contract without changing the audible bike boost.
	return tuned and not manually_paused and (playing or stream_paused) and track_index>=0 and track_index<Catalogue.TRACKS.size() \
		and Catalogue.TRACKS[track_index][2]=="kickstartmyheart.mp3"

func rainbow_requested() -> bool:
	# Game/menu suspension freezes the effect rather than removing it.
	# Deliberate radio pause, skip and station off still end the party.
	return tuned and not manually_paused and (playing or stream_paused) and track_index>=0 and track_index<Catalogue.TRACKS.size() \
		and Catalogue.TRACKS[track_index][0]=="YMCA"

func storm_requested() -> bool:
	return is_audible() and track_index>=0 and track_index<Catalogue.TRACKS.size() and Catalogue.TRACKS[track_index][0]=="Thunderstruck"

func rain_requested() -> bool:
	# Both the portable station and the jukebox use this same track state.
	return is_audible() and track_index>=0 and track_index<Catalogue.TRACKS.size() and Catalogue.TRACKS[track_index][0]=="It's Raining Men"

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

func restart_track() -> bool:
	if not can_skip():
		return false
	if loading:
		return true # Already starting the selected recording from zero.
	if stream==null or not playing:
		return false
	play(0.0)
	_sync_crackle()
	station_changed.emit()
	return true

func select_track(index: int) -> bool:
	# Deliberate jukebox choice uses the same lazy, single-stream transport.
	if index<0 or index>=Catalogue.TRACKS.size():
		return false
	if _death_fade_left>0.0:
		stop_station()
	if tuned and track_index==index and (playing or stream_paused or loading or manually_paused):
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
	if _death_fade_left>0.0:
		stop_station()
	if tuned:
		manually_paused = not manually_paused
		_sync_transport()
		if not _suspended:
			_play_transport_cue(manually_paused)
		return
	tuned = true
	manually_paused = false
	unavailable = false
	_advance_shuffle()
	_sync_transport()

func _play_transport_cue(paused: bool) -> void:
	if not is_instance_valid(_transport_cue):
		_transport_cue=AudioStreamPlayer.new()
		_transport_cue.name="TransportCue"
		_transport_cue.bus=SPEAKER_BUS
		_transport_cue.volume_db=-18.0
		_transport_cue.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
		add_child(_transport_cue)
		_cue_waves=[_make_transport_cue(true),_make_transport_cue(false)]
	_transport_cue.stop()
	_transport_cue.stream=_cue_waves[0 if paused else 1]
	_transport_cue.play()
	_cue_count+=1

static func _make_transport_cue(paused: bool) -> AudioStreamWAV:
	# Short, distinct original receiver chimes; no recording or music loaded.
	var samples := roundi(CRACKLE_RATE*.12)
	var bytes := PackedByteArray()
	bytes.resize(samples*2)
	for i in samples:
		var t := float(i)/CRACKLE_RATE
		var envelope := smoothstep(0.0,.008,t)*(1.0-smoothstep(.055,.12,t))
		var hz := (740.0 if paused else 410.0) if t<.045 else (410.0 if paused else 740.0)
		var note_time := t if t<.045 else t-.045
		var attack := smoothstep(0.0,.004,note_time)
		var edge := 1.0-smoothstep(.037,.045,note_time) if t<.045 else 1.0
		var tone := sin(TAU*hz*note_time)+.12*sin(TAU*hz*2.0*note_time)
		bytes.encode_s16(i*2,roundi(32767.0*tone*.38*envelope*attack*edge))
	var wav := AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate=CRACKLE_RATE
	wav.data=bytes
	return wav

func set_suspended(value: bool) -> void:
	if value == _suspended:
		return
	_suspended = value
	if value and is_instance_valid(_transport_cue):
		_transport_cue.stop()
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

func clear_station_with_fade() -> void:
	if _death_fade_left>0.0:
		return
	if not is_audible():
		clear_station()
		return
	# Invalidate transport immediately while the current stream fades out.
	# It cannot advance to another track or enable any radio-controlled effect.
	_load_ticket+=1
	tuned=false
	manually_paused=false
	loading=false
	unavailable=false
	track_index=-1
	_track_bag.clear()
	_suspended=false
	if is_instance_valid(_transport_cue):
		_transport_cue.stop()
	_death_fade_left=DEATH_FADE_SECONDS
	set_process(true)
	station_changed.emit()

func _process(delta: float) -> void:
	if not _worker_path.is_empty():
		_poll_recording()
	if _crackle_bake!=null and _crackle_bake.step(CRACKLE_SLICE):
		_crackle_wave=_crackle_bake.stream()
		_crackle_bake=null
		_sync_crackle()
	_refresh_process()
	if _death_fade_left<=0.0:
		return
	_death_fade_left=maxf(0.0,_death_fade_left-maxf(0.0,delta))
	if _death_fade_left<=0.0 or not playing:
		stop_station()
		return
	var gain_db:=linear_to_db(maxf(.0001,smoothstep(0.0,1.0,_death_fade_left/DEATH_FADE_SECONDS)))
	volume_db=STATION_DB+_track_trim_db+gain_db
	if is_instance_valid(_crackle):
		_crackle.volume_db=CRACKLE_DB+_track_trim_db+gain_db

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
	_death_fade_left=0.0
	_track_trim_db=0.0
	_refresh_process()
	volume_db=STATION_DB
	if is_instance_valid(_crackle):
		_crackle.volume_db=CRACKLE_DB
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
	if is_instance_valid(_transport_cue):
		_transport_cue.stop()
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
	if _uses_resource_worker():
		# Keep only one worker request in flight. A newly selected station
		# supersedes old intent without blocking or leaking the old request.
		if not _worker_path.is_empty():
			if _worker_path==path:
				_worker_ticket=ticket
			return
		if ResourceLoader.exists(path,"AudioStreamOggVorbis") and ResourceLoader.load_threaded_request(
				path,"AudioStreamOggVorbis",false,ResourceLoader.CACHE_MODE_IGNORE)==OK:
			_worker_path=path
			_worker_ticket=ticket
			_worker_index=index
			_refresh_process()
		else:
			_commit_recording(ticket,index,null)
		return
	var recording: AudioStreamOggVorbis
	if ResourceLoader.exists(path,"AudioStreamOggVorbis"):
		recording = ResourceLoader.load(path,"AudioStreamOggVorbis",ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamOggVorbis
	_commit_recording(ticket,index,recording)

func _poll_recording() -> void:
	var status:=ResourceLoader.load_threaded_get_status(_worker_path)
	if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	var ticket:=_worker_ticket
	var index:=_worker_index
	# get consumes the loader token. Never invoke it while still loading.
	var recording: AudioStreamOggVorbis
	if status in [ResourceLoader.THREAD_LOAD_LOADED,ResourceLoader.THREAD_LOAD_FAILED]:
		recording=ResourceLoader.load_threaded_get(_worker_path) as AudioStreamOggVorbis
	_worker_path=""
	_worker_ticket=-1
	_worker_index=-1
	_commit_recording(ticket,index,recording)
	if loading and _worker_path.is_empty():
		_load_packaged_track(_load_ticket,track_index)

func _commit_recording(ticket: int,index: int,recording: AudioStreamOggVorbis) -> void:
	if ticket!=_load_ticket or not tuned or _suspended or manually_paused or index!=track_index:
		return
	if recording==null or recording.get_length()<60.0:
		stop_station()
		unavailable = true
		station_changed.emit()
		return
	loading = false
	_track_trim_db=Levels.playback_trim_db(index)
	volume_db=STATION_DB+_track_trim_db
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
		# Receiver bed is optional during the first fractions of a second.
		# Never delay the music or its show cue while the bed is prepared.
		if _uses_resource_worker() and _crackle_wave==null:
			return
		_crackle = AudioStreamPlayer.new()
		_crackle.name = "SpeakerCrackle"
		_crackle.bus = SPEAKER_BUS
		_crackle.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		_crackle.stream = _crackle_wave if _crackle_wave!=null else _make_crackle()
		add_child(_crackle)
	_crackle.volume_db=CRACKLE_DB+_track_trim_db
	_crackle.stream_paused = false
	if not _crackle.playing:
		_crackle.play()

static func _make_crackle() -> AudioStreamWAV:
	# Identical receiver noise for single-threaded browser exports.
	var bake:=CrackleBake.new(CRACKLE_RATE,CRACKLE_RATE*CRACKLE_SECONDS)
	bake.step(bake.samples)
	return bake.stream()
