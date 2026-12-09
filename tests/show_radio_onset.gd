extends SceneTree
## Real Windows-selected transport path, enabled explicitly for headless QA.
## Timings are witnesses, never hardware-specific pass/fail thresholds.
const GAME := preload("res://main.tscn")
const RADIO := preload("res://scripts/field_radio.gd")
const CATALOGUE := preload("res://scripts/field_radio_catalog.gd")
const SAVE := preload("res://scripts/campaign_save.gd")
const YMCA := 21
const KICKSTART := 14
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	if not ok:
		printerr("SHOW ONSET FAIL: ",what)
		failures+=1

func _await_recording(radio: Node,index: int) -> bool:
	var until:=Time.get_ticks_msec()+5000
	while Time.get_ticks_msec()<until:
		if radio.track_index==index and radio.is_audible() and not radio.loading:
			return true
		await process_frame
	return false

func _run() -> void:
	if not ResourceLoader.exists(CATALOGUE.track_path(YMCA),"AudioStreamOggVorbis") 			or not ResourceLoader.exists(CATALOGUE.track_path(KICKSTART),"AudioStreamOggVorbis"):
		printerr("Stage the two approved show recordings before running this test.")
		quit(1)
		return
	var path:="user://show-onset-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	var game:=GAME.instantiate()
	game.campaign_save_path=path
	game.reward_save_path=path+".rewards"
	game.audio_settings_path=path+".audio"
	game.graphics_settings_path=path+".graphics"
	root.add_child(game)
	game._start()
	for i in 4:
		await process_frame
	var radio: Node=game._utility_radio
	var hub: Node3D=game.arena.open_world.base._new_hub
	radio._force_async_transport_for_test=true
	radio._crackle_bake=RADIO.CrackleBake.new(RADIO.CRACKLE_RATE,RADIO.CRACKLE_RATE*RADIO.CRACKLE_SECONDS)
	radio._refresh_process()
	_check(not radio.playing and radio.stream==null and radio._crackle==null,"idle preparation never starts audio or creates a live voice")
	var modes: Array[int]=[YMCA,KICKSTART]
	for index in modes:
		var file:=CATALOGUE.track_path(index)
		var started:=Time.get_ticks_usec()
		var baseline:=ResourceLoader.load(file,"AudioStreamOggVorbis",ResourceLoader.CACHE_MODE_IGNORE) as AudioStreamOggVorbis
		var sync_usec:=Time.get_ticks_usec()-started
		_check(baseline!=null and baseline.get_length()>180.0,"full-length local song stays in the pack")
		radio.select_track(index)
		started=Time.get_ticks_usec()
		# Invoke the same job submission scheduled by the natural receiver
		# callback, before polling so its main-thread behavior is observable.
		radio._load_packaged_track(radio._load_ticket,index)
		var request_usec:=Time.get_ticks_usec()-started
		_check(radio.loading and radio.stream==null and radio._worker_path==file,"request submits without decoding synchronously")
		_check(await _await_recording(radio,index),"chosen show starts on the real receiver")
		if radio.stream==null or baseline==null:
			continue
		_check(absf(radio.stream.get_length()-baseline.get_length())<.01,"worker returns the same complete recording as synchronous loading")
		await process_frame
		await process_frame
		_check(bool(game.arena._radio_party)==(index==YMCA) and bool(game.arena._radio_kickstart)==(index==KICKSTART)
			and hub._rainbow_active,"real arena starts only the requested show using the audible stream")
		print("SHOW ONSET ",CATALOGUE.TRACKS[index][0],": sync Ogg read ",sync_usec," us; worker submit ",request_usec," us")
	# Validate the exact same optional speaker bed without preloading any song.
	var until:=Time.get_ticks_msec()+3000
	while radio._crackle_wave==null and Time.get_ticks_msec()<until:
		await process_frame
	var begin:=Time.get_ticks_usec()
	var original:=RADIO._make_crackle()
	var synchronous_bake:=Time.get_ticks_usec()-begin
	var bake:=RADIO.CrackleBake.new(RADIO.CRACKLE_RATE,RADIO.CRACKLE_RATE*RADIO.CRACKLE_SECONDS)
	var max_slice:=0
	var count:=0
	while bake.cursor<bake.samples:
		begin=Time.get_ticks_usec()
		bake.step(RADIO.CRACKLE_SLICE)
		max_slice=maxi(max_slice,Time.get_ticks_usec()-begin)
		count+=1
	_check(radio._crackle_wave!=null and radio._crackle_wave.data==original.data and bake.stream().data==original.data
		and count==28 and hash(original.data)==820797239,"all bounded slices retain the exact deterministic waveform")
	print("SHOW ONSET receiver bed: monolithic ",synchronous_bake," us; ",count," slices, max ",max_slice," us")
	# A pause, new song, or close must not create an audible stale show.
	radio.stop_station()
	radio.select_track(YMCA)
	radio._load_packaged_track(radio._load_ticket,YMCA)
	radio.set_suspended(true)
	_check(not radio.loading and not radio.playing,"pause cancels the pending decision immediately")
	await process_frame
	_check(not radio.rainbow_requested(),"discarding a read cannot start the old effect")
	radio.select_track(KICKSTART)
	_check(radio.track_index==KICKSTART and not radio.playing,"selection stays silent while the game is paused")
	radio.set_suspended(false)
	_check(await _await_recording(radio,KICKSTART) and not radio.rainbow_requested(),"the superseded YMCA read cannot win over resumed Kickstart")
	radio.stop_station()
	_check(not radio.is_audible() and radio.stream==null,"stop releases the active recording")
	game.free()
	# Clearing/replacing the scene cannot wait on, or orphan, its load.
	var abandoned:=RADIO.new()
	abandoned._force_async_transport_for_test=true
	root.add_child(abandoned)
	abandoned.select_track(YMCA)
	abandoned._load_packaged_track(abandoned._load_ticket,YMCA)
	var pending:=abandoned._worker_path
	_check(not pending.is_empty(),"scene-reload fixture has a live worker")
	abandoned.free()
	until=Time.get_ticks_msec()+3000
	while ResourceLoader.load_threaded_get_status(pending)!=ResourceLoader.THREAD_LOAD_INVALID_RESOURCE and Time.get_ticks_msec()<until:
		await process_frame
	_check(ResourceLoader.load_threaded_get_status(pending)==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE,
		"scene exit disposes the worker without retaining a recording")
	SAVE.clear([path,path+".rewards",path+".audio",path+".graphics"])
	if failures==0:
		print("CRACKSHOT SHOW ONSET PASS: actual YMCA and Kickstart worker loads, exact bed, and stale-read cancellation")
	quit(int(failures>0))
