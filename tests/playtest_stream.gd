extends SceneTree
const Stream = preload("res://scripts/playtest_stream.gd")
const Player = preload("res://scripts/player.gd")
const ENDPOINT := "https://testing.example/api/v1/chunks"
const OTHER := "https://other.example/v1/chunks"
const TOKEN := "test-only-upload-aaaaaaaaaaaaaaaa"
var errors := 0

func _initialize() -> void:
	call_deferred(&"_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		printerr("PLAYTEST STREAM FAIL: ",label)

func verify_marker_frames(recorder: Stream, rider: Player) -> void:
	recorder.tick(rider,"world",0,60,null)
	for ms: int in [1000,5000,10000,15000,20000,25000]:
		var frame := Image.create_empty(640,480,false,Image.FORMAT_RGB8)
		frame.fill(Color.CORAL)
		recorder.store_image(frame,ms)
	var seen: Array[int] = []
	for ms: int in [25900,26800,27700,28600]:
		check(recorder.mark_important(rider,"world",ms,60),"bookmark adds an exact sample")
		var frame := Image.create_empty(640,480,false,Image.FORMAT_RGB8)
		frame.fill(Color.DARK_CYAN)
		if ms==28600:
			var noise := PackedByteArray()
			noise.resize(640*480*3)
			var rng := RandomNumberGenerator.new()
			rng.seed = 97001
			for i in noise.size():
				noise[i] = rng.randi() & 255
			frame = Image.create_from_data(640,480,false,Image.FORMAT_RGB8,noise)
		recorder.store_image(frame,ms,true)
	for f: Dictionary in recorder._frames:
		if f.marked:
			seen.append(int(f.ms))
	check(seen==[26800,27700,28600] and recorder._frames.size()==Stream.MAX_FRAMES,
		"last three bookmarked images replace nearby regular samples; three regular images remain")
	# End the chunk BETWEEN motion samples, not on a recorded marker.
	recorder.tick(rider,"world",28637,60,null)
	recorder.inactive()
	var files := recorder._queued()
	check(files.size()==1,"bookmark capture retains the existing chunk count")
	if files.is_empty():
		return
	var path := recorder.spool_directory.path_join(files[0])
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var aligned := 0
	for f: Dictionary in doc.frames:
		check(not f.has("marked"),"bookmark selection does not change the upload schema")
		for offset: float in doc.important:
			if is_equal_approx(-float(f.seconds_relative_to_end),offset):
				aligned+=1
	check(doc.important.size()==4 and aligned==3 and is_equal_approx(float(doc.important[-1]),.037)
		and FileAccess.open(path,FileAccess.READ).get_length()<Stream.MAX_CHUNK_BYTES,
		"exact frame timestamps match the bookmarks, all text marks persist, and upload limits stay unchanged")
	var last := Image.new()
	var bytes := Marshalls.base64_to_raw(doc.frames[-1].data)
	check(bytes.size()<=Stream.MAX_FRAME_BYTES and last.load_jpg_from_buffer(bytes)==OK
		and last.get_width()>0 and last.get_width()<=480,"a noisy exact marker still produces a bounded image")
	DirAccess.remove_absolute(path)


func _run() -> void:
	for action: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var recorder := Stream.new()
	recorder.spool_directory = "user://test-stream-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	recorder.version = "0.99.0"
	root.add_child(recorder)
	recorder.set_process(false) # Never transmit from this fixture.
	var rider := Player.new()
	root.add_child(rider)
	recorder.tick(rider,"test",0,60,null)
	check(recorder._queued(true).is_empty() and not recorder.mark_important(rider,"test",0,60),"disabled never captures, marks or writes")
	check(not recorder.configure(true,"http://testing.example/v1/chunks",TOKEN),"unsecured destinations disallowed")
	check(not recorder.configure(true,"https://test@example.com/v1/chunks",TOKEN),"URL credential injection rejected")
	check(not recorder.configure(true,ENDPOINT,TOKEN+"\r\nX: a"),"token header injection rejected")
	check(recorder.configure(true,ENDPOINT,TOKEN),"example configuration is structurally accepted")
	var marker_recorder := Stream.new()
	marker_recorder.spool_directory = recorder.spool_directory+"-marks"
	root.add_child(marker_recorder)
	marker_recorder.set_process(false)
	check(marker_recorder.configure(true,"",""),"mark fixture uses a local-only opt-in spool")
	verify_marker_frames(marker_recorder,rider)
	DirAccess.remove_absolute(marker_recorder.spool_directory)
	marker_recorder.queue_free()
	for i in range(301):
		recorder.tick(rider,"world",i*100,60,null)
		if i in [45,120]:
			check(recorder.mark_important(rider,"world",i*100+20,60),"mark forces a full, exact-position sample")
			check(not recorder.mark_important(rider,"world",i*100+50,60),"repeated key presses are debounced")
		if i==299:
			check(recorder.mark_important(rider,"world",29950,60),"mark immediately before chunk boundary")
			recorder.hold_marker_draft(true)
		if i in [45,120,220]:
			var picture := Image.create_empty(640,480,false,Image.FORMAT_RGB8)
			picture.fill(Color.CORAL)
			recorder.store_image(picture,i*100)
	check(recorder._queued().is_empty(),"a pending description keeps a boundary-crossing report open")
	check(recorder.describe_important(29950,"Boundary marker"),"description attaches to the old chunk")
	recorder.hold_marker_draft(false)
	recorder.inactive()
	var queue := recorder._queued()
	check(queue.size()==1,"30 second trace is sealed to one file after the draft closes")
	if queue.size()!=1:
		quit(1)
		return
	var name := queue[0]
	var path := recorder.spool_directory.path_join(name)
	var raw := FileAccess.get_file_as_string(path)
	var digest := FileAccess.get_sha256(path)
	var parsed: Dictionary = JSON.parse_string(raw)
	check(parsed.format=="crackshot-playtest-stream-v1" and parsed.duration_ms==30000 and parsed.timeline.size()>100,"bounded chunk schema includes real player trace")
	check(parsed.frames.size()==3 and not raw.contains(TOKEN) and not raw.contains(ENDPOINT),"timestamped game frames, no endpoint creds")
	var points: Array = parsed.get("important",[])
	check((points.size()==3 and float(points[0])>float(points[1]) and parsed.timeline.any(func(sample: Dictionary): return is_equal_approx(sample.seconds_before_end,float(points[0]))) and parsed.timeline.any(func(sample: Dictionary): return is_equal_approx(sample.seconds_before_end,float(points[1])))),
		 "spool preserves distinct marked samples alongside the full report")
	var marker_notes: Array = parsed.get("important_notes",[])
	check(marker_notes.size()==1 and marker_notes[0].description=="Boundary marker" and is_equal_approx(marker_notes[0].seconds_before_end,points[-1]),
		"saved description remains attached to its exact sample after crossing the chunk boundary")
	var thumb := Image.new()
	check(thumb.load_jpg_from_buffer(Marshalls.base64_to_raw(parsed.frames[0].data))==OK and thumb.get_width()==480,"bounded JPEG frame decodes")
	receipt(recorder,path,parsed.id,digest,true,406,digest)
	check(FileAccess.file_exists(path),"HTTP failure retains unsent file")
	receipt(recorder,path,parsed.id,digest,true,202,digest)
	check(FileAccess.file_exists(path),"asynchronous acceptance is not a durable receipt")
	receipt(recorder,path,parsed.id,digest,true,201,"0".repeat(64))
	check(FileAccess.file_exists(path),"mismatched digest retains unsent file")
	receipt(recorder,path,parsed.id,digest,false,201,digest)
	check(FileAccess.file_exists(path),"transport failure retains unsent file")
	check(recorder.configure(true,OTHER,TOKEN) and recorder._queued().is_empty() and recorder._queued(true).size()==1,"changing endpoint cannot forward a prior recipient's report")
	receipt(recorder,path,parsed.id,digest,true,201,digest)
	check(FileAccess.file_exists(path),"a prior receiver receipt cannot delete a differently selected queue")
	check(recorder.configure(true,ENDPOINT,TOKEN+"-different") and recorder._queued().is_empty(),"a different pairing at the same URL cannot forward another pairing's chunks")
	check(recorder.configure(true,ENDPOINT,TOKEN),"original endpoint can resume")
	var unrelated := recorder.spool_directory.path_join("personal-save.json")
	var notes := FileAccess.open(unrelated,FileAccess.WRITE)
	notes.store_string("safe")
	notes.close()
	receipt(recorder,path,parsed.id,digest,true,201,digest)
	check(not FileAccess.file_exists(path) and FileAccess.file_exists(unrelated),"confirmed receipt removes exactly the matching chunk")
	for i in Stream.MAX_SPOOL_FILES:
		recorder.tick(rider,"world",32000+i*1000,60,null)
		recorder.inactive()
	check(recorder._queued().size()==Stream.MAX_SPOOL_FILES,"queue reaches a bounded file count")
	recorder.tick(rider,"world",70000,60,null)
	check(recorder._blocked and recorder._queued().size()==Stream.MAX_SPOOL_FILES,"full queue pauses and preserves unsent data")
	check(recorder.configure(false,"","") and not recorder.enabled and recorder._queued(true).size()==Stream.MAX_SPOOL_FILES,"consent withdrawal always disables recorder without dropping unsent chunks")
	for chunk in recorder._queued(true):
		DirAccess.remove_absolute(recorder.spool_directory.path_join(chunk))
	DirAccess.remove_absolute(unrelated)
	DirAccess.remove_absolute(recorder.spool_directory)
	if errors==0:
		print("CRACKSHOT PLAYTEST STREAM PASS: explicit consent, chunking, frame bounds, destination affinity, backpressure and verified acknowledgement")
	quit(0 if errors==0 else 1)

func receipt(recorder, path: String, id: String, digest: String, transport: bool, code: int, response_hash: String) -> void:
	recorder._inflight_path = path
	recorder._inflight_id = id
	recorder._inflight_digest = digest
	recorder._finish_request(HTTPRequest.RESULT_SUCCESS if transport else HTTPRequest.RESULT_CANT_CONNECT,
		code,PackedStringArray(),JSON.stringify({"id":id,"sha256":response_hash}).to_utf8_buffer())
