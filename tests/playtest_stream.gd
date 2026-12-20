extends SceneTree
const Stream = preload("res://scripts/playtest_stream.gd")
const Player = preload("res://scripts/player.gd")
const Game = preload("res://scripts/main.gd")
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

func verify_description_limits() -> void:
	var recorder := Stream.new()
	var boundary := "guard ".repeat(999)+"guard"
	check(recorder.description_error(boundary).is_empty(),"online descriptions accept exactly 1,000 words")
	check(not recorder.description_error(boundary+" guard").is_empty(),"online descriptions reject 1,001 words")
	check(not recorder.description_error("é".repeat((Stream.DESCRIPTION_BYTES >> 1)+1)).is_empty(),"online descriptions enforce the UTF-8 byte ceiling")
	recorder.enabled = true
	recorder._finish_limits(HTTPRequest.RESULT_SUCCESS,200,[],'{"description_words":2,"description_bytes":16384}'.to_utf8_buffer())
	check(recorder.description_error("guard moving").is_empty() and not recorder.description_error("guard moving left").is_empty(),
		"the paired inbox can change the client word limit")
	recorder.free()

func verify_title_queue() -> void:
	var stream := StubTransport.new()
	stream.version = "0.561.0"
	stream.spool_directory = "user://test-title-queue-%d"%Time.get_ticks_usec()
	check(not stream.can_send_title_report() and not stream.queue_title_report("Unpaired draft").is_empty(),
		"the title writer does not send without an existing pairing")
	check(stream.configure(true,ENDPOINT,TOKEN),"title queue uses the normal scoped pairing")
	check(not stream.queue_title_report("  ").is_empty(),"blank title drafts do not enqueue")
	var description := "Report from title.\nInput focus is missing."
	var fixture := Image.create_empty(640,360,false,Image.FORMAT_RGB8)
	fixture.fill(Color.CORAL)
	var jpeg := preload("res://scripts/playtest_report.gd").encode_title_screenshot(fixture)
	check(stream.queue_title_report(description,jpeg).is_empty(),"the written report queues without gameplay")
	var names := stream._queued()
	check(names.size()==1 and stream._start<0 and stream._frames.is_empty(),"only one chunk is queued and no recorder starts")
	if names.size()==1:
		var path: String = stream.spool_directory.path_join(names[0])
		var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		check(doc is Dictionary and not doc.has("source") and not doc.has("frame")
			and doc.version==stream.version and doc.important_notes[0].description==description
			and doc.timeline[0].zone=="Title Screen" and doc.timeline[0].contacts.is_empty(),
			"title report uses only inbox fields, with no parked campaign telemetry")
		var preview := stream.preview_report(names[0])
		check(preview.notes==[description] and preview.frames.size()==1 and preview.frames[0].pixels==jpeg,
			"the queued description and screenshot are readable in the existing viewer")
		stream._upload(names[0])
		check(stream.request_payload==FileAccess.get_file_as_string(path).to_utf8_buffer(),
			"new title reports are sent byte-for-byte")
		stream._forget_request()
		DirAccess.remove_absolute(path)
		# Reproduce a historical HTTP 400 report, including its exact wire-only error.
		var legacy := {"id":doc.id,"format":doc.format,"source":"title_screen","duration_ms":0,
			"version":"0.556.0","platform":"Windows","note":description,"units":doc.units,
			"timeline":[{"zone":"Title Screen","seconds_before_end":0}],"important":[0],
			"important_notes":doc.important_notes,"frames":[]}
		_clear_fixture_file(stream.spool_directory,names[0],JSON.stringify(legacy))
		var original_hash := FileAccess.get_sha256(path)
		stream._upload(names[0])
		var outgoing: Variant = JSON.parse_string(stream.request_payload.get_string_from_utf8())
		var sent_hash := stream._inflight_digest
		check(outgoing is Dictionary and outgoing.id==doc.id and outgoing.version=="0.556.0"
			and not outgoing.has("source") and outgoing.important_notes==doc.important_notes
			and sent_hash!=original_hash and stream._inflight_file_digest==original_hash
			and stream.request_headers.has("X-Playtest-SHA256: "+sent_hash),
			"old title reports are repaired in memory without altering scope, ID, build or text")
		stream._finish_request(HTTPRequest.RESULT_SUCCESS,201,[],
			JSON.stringify({"id":doc.id,"sha256":original_hash}).to_utf8_buffer())
		check(FileAccess.get_sha256(path)==original_hash,"old digest cannot remove the locally preserved file")
		stream._upload(names[0])
		_clear_fixture_file(stream.spool_directory,names[0],JSON.stringify(legacy)+" ")
		stream._finish_request(HTTPRequest.RESULT_SUCCESS,201,[],
			JSON.stringify({"id":doc.id,"sha256":sent_hash}).to_utf8_buffer())
		check(FileAccess.file_exists(path) and stream._confirmed_local.is_empty(),
			"a matching receipt cannot remove a changed local file")
		stream._upload(names[0])
		stream._finish_request(HTTPRequest.RESULT_SUCCESS,201,[],
			JSON.stringify({"id":doc.id,"sha256":sent_hash}).to_utf8_buffer())
		check(not FileAccess.file_exists(path),"verified acknowledgement removes the matching legacy original")
	DirAccess.remove_absolute(stream.spool_directory)
	stream.free()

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


class StubTransport extends Stream:
	var request_ids: Array[String] = []
	var request_payload: PackedByteArray
	var request_headers: PackedStringArray
	var request_target := ""
	var limits_target := ""
	var limits_headers: PackedStringArray
	func _request_limits(url: String, headers: PackedStringArray) -> Error:
		limits_target = url
		limits_headers = headers
		return OK
	func _request_payload(headers: PackedStringArray, payload: PackedByteArray) -> Error:
		request_payload = payload
		request_headers = headers
		request_target = _endpoint
		request_ids.append(JSON.parse_string(payload.get_string_from_utf8()).id)
		return OK

func _clear_fixture_file(dir: String, name: String, contents: String) -> String:
	var path := dir.path_join(name)
	var writer := FileAccess.open(path,FileAccess.WRITE)
	writer.store_string(contents)
	writer.close()
	return path

func verify_project_desk_transport() -> void:
	var stream := StubTransport.new()
	stream.spool_directory = "user://test-project-desk-%d"%Time.get_ticks_usec()
	root.add_child(stream)
	stream.set_process(false)
	stream.refresh_limits()
	check(stream.limits_target.is_empty(), "unpaired setup makes no call to Project Desk")
	check(stream.configure(true,Game.PLAYTEST_UPLOAD,TOKEN), "new Project Desk upload destination is valid")
	stream.refresh_limits()
	check(stream.limits_target==Game.PLAYTEST_UPLOAD.trim_suffix("/v1/chunks")+"/v1/limits"
		and stream.limits_headers==PackedStringArray(["Authorization: Bearer "+TOKEN]),
		"paired limits request uses only the sibling API and scoped bearer")
	check(stream.queue_title_report("Synthetic isolated receipt").is_empty(), "mock reporter queues one upload")
	var names := stream._queued()
	check(names.size()==1, "only the fixture is queued for the new endpoint")
	if names.size()==1:
		var path := stream.spool_directory.path_join(names[0])
		var digest := FileAccess.get_sha256(path)
		stream._upload(names[0])
		check(stream.request_target==Game.PLAYTEST_UPLOAD and stream.request_headers.has("Authorization: Bearer "+TOKEN)
			and stream.request_headers.has("X-Playtest-SHA256: "+digest) and stream.request_ids.size()==1,
			"the new upload target receives the unchanged scoped POST and body digest")
		if stream.request_ids.size()==1:
			receipt(stream,path,stream.request_ids[0],digest,true,401,digest)
			check(FileAccess.file_exists(path) and stream.status_text().contains("Check the saved pairing"),
				"an invalid Project Desk token preserves the clip and asks to check pairing")
			stream._upload(names[0])
			receipt(stream,path,stream.request_ids[0],digest,true,201,digest)
			check(not FileAccess.file_exists(path), "a matching durable Project Desk receipt clears only that clip")
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(stream.spool_directory)
	stream.queue_free()

func verify_explicit_queue_clear(base: String) -> void:
	var recorder := StubTransport.new()
	recorder.spool_directory = base+"-safe-clear"
	var spool := recorder.spool_directory
	root.add_child(recorder)
	recorder.set_process(false)
	check(recorder.configure(true,ENDPOINT,TOKEN),"clearing fixture configures the isolated inbox")
	DirAccess.make_dir_recursive_absolute(spool)
	var scope := recorder._scope
	var pre := "chunk-"+scope+"-"
	var incoming := "0".repeat(32)
	var current_name := pre+incoming+".json"
	var sending := _clear_fixture_file(spool,current_name,JSON.stringify({
		"id":incoming,"format":"crackshot-playtest-stream-v1",
	}))
	var rejected_name := pre+"1".repeat(32)+".json"
	var rejected := _clear_fixture_file(spool,rejected_name,"damaged but owned leftover")
	var other := _clear_fixture_file(spool,"chunk-"+"a".repeat(16)+"-"+"2".repeat(32)+".json","different pairing")
	var local := _clear_fixture_file(spool,"chunk-local-"+"3".repeat(32)+".json","local-only")
	var unrelated := _clear_fixture_file(spool,"campaign.cfg","never delete")
	var pending := _clear_fixture_file(spool,pre+"4".repeat(32)+".json.pending","not a queued file")
	recorder._upload(current_name)
	check(recorder._inflight_path==sending and recorder.request_ids==[incoming],"actual request started on isolated transport")
	recorder._held_name = pre+"5".repeat(32)+".json"
	recorder._held = "sealed clip retained until queue has room".to_utf8_buffer()
	recorder._set_queue_block(Stream.QueueBlock.FILE_LIMIT)
	var preview := recorder.begin_queue_clear()
	check(preview=={"count":2,"other":2,"sending":1,"paired":true},"preview scopes on-disk, held, in-flight, and other inboxes accurately")
	check(FileAccess.file_exists(rejected) and not recorder._held.is_empty(),"preview never removes reports")
	recorder.cancel_queue_clear()
	check(not recorder.confirm_queue_clear().valid and FileAccess.file_exists(rejected),"cancelling invalidates destructive confirmation")

	preview = recorder.begin_queue_clear()
	var late := _clear_fixture_file(spool,pre+"6".repeat(32)+".json","queued after confirmation opened")
	var digest := FileAccess.get_sha256(sending)
	receipt(recorder,sending,incoming,digest,true,400,digest)
	recorder._process(0)
	check(recorder.request_ids==[incoming] and recorder._inflight_path.is_empty(),"no new requests while the confirmation is open")
	var result := recorder.confirm_queue_clear()
	check(result=={"removed":2,"kept":0,"valid":true} and not FileAccess.file_exists(rejected)
		and recorder._held.is_empty() and not recorder._blocked,"only the two confirmed copies are removed")
	check(recorder.enabled and recorder._endpoint==ENDPOINT and recorder.current_pairing_token(ENDPOINT)==TOKEN
		and FileAccess.file_exists(sending) and FileAccess.file_exists(other) and FileAccess.file_exists(local)
		and FileAccess.file_exists(late) and FileAccess.get_file_as_string(unrelated)=="never delete"
		and FileAccess.file_exists(pending),"clear preserves pairing, opt-in, an excluded failed upload, fresh reports, other queues and unrelated files")
	recorder._finish_request(HTTPRequest.RESULT_SUCCESS,201,PackedStringArray(),
		JSON.stringify({"id":incoming,"sha256":digest}).to_utf8_buffer())
	check(FileAccess.file_exists(sending),"a late receipt after settlement does not clear an excluded request")
	check(recorder.begin_queue_clear().count==2 and recorder.configure(true,OTHER,TOKEN)
		and not recorder.confirm_queue_clear().valid,"changing the active inbox invalidates confirmation")
	check(recorder.configure(true,"",""),"local-only mode remains selectable")
	preview = recorder.begin_queue_clear()
	check(preview.count==1 and preview.other==3 and not preview.paired,"local-only consent targets no paired queue")
	check(recorder.confirm_queue_clear().removed==1 and not FileAccess.file_exists(local) and FileAccess.file_exists(other),
		"local-only confirmation deletes only local-only reports")
	check(recorder.configure(false,"","") and recorder.begin_queue_clear().is_empty(),
		"no guessed queue while reporting is disabled")

	if OS.get_name()=="Linux":
		check(recorder.configure(true,ENDPOINT,TOKEN),"restore isolated fixture pairing for symlink case")
		check(recorder.begin_queue_clear().count==2,"two scoped copies before link swap")
		var dir := DirAccess.open(spool)
		check(dir.remove(late.get_file())==OK and dir.create_link(unrelated.get_file(),late.get_file())==OK,
			"simulate replacement of an approved file by a link")
		result = recorder.confirm_queue_clear()
		check(result.removed==1 and result.kept==1 and dir.is_link(late.get_file())
			and FileAccess.get_file_as_string(unrelated)=="never delete","a linked replacement and its destination both survive the clear")
	for n in DirAccess.get_files_at(spool):
		DirAccess.remove_absolute(spool.path_join(n))
	DirAccess.remove_absolute(spool)

func verify_canceled_marker_preserves_neighbors(base: String,rider: Player) -> void:
	var recorder := StubTransport.new()
	recorder.spool_directory = base+"-marker-cancel"
	root.add_child(recorder)
	recorder.set_process(false)
	check(recorder.configure(true,ENDPOINT,TOKEN),"isolate pending bookmark receipt test")
	var image := Image.create_empty(80,60,false,Image.FORMAT_RGB8)
	image.fill(Color.CHOCOLATE)
	recorder.tick(rider,"world",1000,60,null)
	recorder.inactive()
	var earlier_name: String = recorder._queued()[0]
	var earlier_path := recorder.spool_directory.path_join(earlier_name)
	var digest := FileAccess.get_sha256(earlier_path)
	recorder._upload(earlier_name)
	check(recorder._inflight_path==earlier_path,"earlier sealed report has an independent in-flight receipt")
	recorder.tick(rider,"world",3000,60,null)
	for i in Stream.Reporter.MAX_IMPORTANT:
		var ms := 3500+i*500
		check(recorder.mark_important(rider,"world",ms,60),"fill the accepted bookmark ring")
		if i<3:
			recorder.store_image(image,ms,true)
	for ms in [10000,10500,11000]:
		recorder.tick(rider,"world",ms,60,null)
		recorder.store_image(image,ms)
	recorder._report.store_image(image,11000)
	var markers: Array[int] = recorder._report._important.duplicate()
	var frames: Array[Dictionary] = recorder._frames.duplicate(true)
	var committed_still: PackedByteArray = recorder._report._view.duplicate()
	var good_samples: int = recorder._report._samples.size()
	var original_start := recorder._start
	check(recorder.begin_important(rider,"world",11550,60),"stage distinct pending marker at both ring limits")
	image.fill(Color.LIME_GREEN)
	recorder.store_image(image,11550,true,true)
	recorder._report.store_image(image,11550,true)
	check(not recorder.cancel_important(11549) and recorder._frames==frames
		and recorder._report._important==markers and recorder._report._samples.size()==good_samples,
		"another timestamp cannot cancel the draft and staging consumes no committed ring slot")
	check(recorder.cancel_important(11550) and not recorder.commit_important(11550)
		and recorder._pending_frame.is_empty() and recorder._report._view==committed_still
		and recorder._frames==frames and recorder._report._important==markers
		and recorder._report._samples.size()==good_samples and recorder._start==original_start,
		"cancel rolls back only the pending sample, mark and still at full capacity")
	recorder.skip_editor_time(5000)
	recorder.tick(rider,"world",16300,60,null)
	check(recorder._report._samples[-1].largest_frame_ms==0,"time composing a canceled note is not gameplay frame latency")
	check(FileAccess.file_exists(earlier_path) and FileAccess.get_sha256(earlier_path)==digest
		and recorder._inflight_path==earlier_path,"cancel leaves a previous queued/in-flight report byte-for-byte intact")
	receipt(recorder,earlier_path,earlier_name.trim_suffix(".json").get_slice("-",2),digest,true,201,digest)
	check(not FileAccess.file_exists(earlier_path),"the genuine receipt still cleans up only its own prior upload")
	recorder.inactive()
	check(recorder._queued().size()==1,"continued gameplay still seals the active chunk normally")
	var next_path := recorder.spool_directory.path_join(recorder._queued()[0])
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(next_path))
	check(saved.important.size()==Stream.Reporter.MAX_IMPORTANT and saved.frames.size()==Stream.MAX_FRAMES
		and not saved.has("important_notes"),"only the previous committed bookmarks and frames appear in the resumed clip")
	DirAccess.remove_absolute(next_path)
	DirAccess.remove_absolute(recorder.spool_directory)

func verify_local_head_does_not_block(base: String) -> void:
	var recorder := StubTransport.new()
	recorder.spool_directory = base+"-invalid-head"
	root.add_child(recorder)
	recorder.set_process(false)
	check(recorder.configure(true,ENDPOINT,TOKEN), "isolated upload stub accepts pairing")
	DirAccess.make_dir_recursive_absolute(recorder.spool_directory)
	var bad_id := "0".repeat(32)
	var good_id := "1".repeat(32)
	var bad := recorder.spool_directory.path_join("chunk-"+recorder._scope+"-"+bad_id+".json")
	var good := recorder.spool_directory.path_join("chunk-"+recorder._scope+"-"+good_id+".json")
	var f := FileAccess.open(bad,FileAccess.WRITE)
	f.store_string("{}")
	f.close()
	f = FileAccess.open(good,FileAccess.WRITE)
	f.store_string(JSON.stringify({"id":good_id,"format":"crackshot-playtest-stream-v1"}))
	f.close()
	recorder._process(0.0)
	check(recorder.request_ids.is_empty() and recorder._retry_after==0 and recorder.status_text().contains("files kept"),
		"a broken oldest chunk is held locally with a file-specific retry, not a queue-wide wait")
	recorder._next_scan=0
	recorder._next_send=0
	recorder._process(0.0)
	check(recorder.request_ids==[good_id] and recorder._inflight_path==good,
		"the next intact, same-pair report begins sending on the next tick")
	var hash := FileAccess.get_sha256(good)
	receipt(recorder,good,good_id,hash,true,201,hash)
	check(FileAccess.file_exists(bad) and not FileAccess.file_exists(good),
		"good receipt leaves broken report untouched and deletes only the verified file")
	f=FileAccess.open(bad,FileAccess.WRITE)
	f.store_string(JSON.stringify({"id":bad_id,"format":"crackshot-playtest-stream-v1"}))
	f.close()
	recorder._local_retry_at[bad.get_file()]=0
	recorder._next_scan=0
	recorder._next_send=0
	recorder._process(0.0)
	check(recorder.request_ids==[good_id,bad_id], "an intact replacement becomes eligible after its retry")
	recorder.configure(false,"","")
	DirAccess.remove_absolute(bad)
	DirAccess.remove_absolute(recorder.spool_directory)

func verify_server_reject_does_not_block(base: String) -> void:
	var recorder := StubTransport.new()
	recorder.spool_directory = base+"-server-reject"
	root.add_child(recorder)
	recorder.set_process(false)
	check(recorder.configure(true,ENDPOINT,TOKEN), "isolated fixture for server response")
	DirAccess.make_dir_recursive_absolute(recorder.spool_directory)
	var paths: Array[String] = []
	var ids: Array[String] = []
	for i in 5:
		var id := "%032x" % i
		ids.append(id)
		var path := recorder.spool_directory.path_join("chunk-"+recorder._scope+"-"+id+".json")
		paths.append(path)
		var f := FileAccess.open(path,FileAccess.WRITE)
		f.store_string(JSON.stringify({"id":id,"format":"crackshot-playtest-stream-v1"}))
		f.close()
	for i in Stream.REJECT_STREAK_LIMIT:
		recorder._next_scan=0
		recorder._next_send=0
		recorder._process(0.0)
		check(recorder._inflight_path==paths[i],"one rejected server response doesn't poison the next intact queued clip")
		var digest := FileAccess.get_sha256(paths[i])
		receipt(recorder,paths[i],ids[i],digest,true,400,digest)
		check(FileAccess.file_exists(paths[i]) and recorder.status_text().contains("last HTTP 400"),
			"real HTTP 400 is shown as rejection, not missing network, and keeps bytes")
	check(recorder._retry_after>Time.get_ticks_msec(),"too many consecutive rejects impose a bounded pause")
	recorder._next_scan=0
	recorder._next_send=0
	recorder._process(0.0)
	check(recorder.request_ids.size()==Stream.REJECT_STREAK_LIMIT,"rejection burst protection prevents immediate next sends")
	recorder._retry_after=0
	recorder._next_scan=0
	recorder._next_send=0
	recorder._process(0.0)
	check(recorder._inflight_path==paths[-1],"valid same-pair uploads proceed after the burst pause even if older clips wait")
	var digest := FileAccess.get_sha256(paths[-1])
	receipt(recorder,paths[-1],ids[-1],digest,true,201,digest)
	check(not FileAccess.file_exists(paths[-1]) and recorder._queued().size()==4 and recorder._server_reject_streak==0,
		"verified success deletes only accepted data and restores the normal pace")
	check(recorder.status_text().contains("last HTTP 400") and recorder.status_text().contains("4 clips queued for this inbox"),
		"last rejection remains visible after newer accepted uploads; equal counts are not displayed as a capacity")
	for path in paths:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(recorder.spool_directory)

func verify_drain_and_receipt_isolation(base: String,rider: Player) -> void:
	var recorder := StubTransport.new()
	recorder.spool_directory=base+"-drain"
	root.add_child(recorder)
	recorder.set_process(false)
	recorder.configure(true,ENDPOINT,TOKEN)
	recorder.tick(rider,"world",1000,60,null)
	recorder.inactive()
	recorder.tick(rider,"world",2000,60,null)
	recorder.inactive()
	var names := recorder._queued()
	check(names.size()==2,"drain fixture has two clips")
	recorder.set_drain_only(true)
	recorder.tick(rider,"world",3000,60,null)
	check(recorder.is_draining() and recorder._start<0 and recorder._queued().size()==2,"drain pauses new recording without clearing paired clips")
	var first := names[0]
	var second := names[1]
	var first_path := recorder.spool_directory.path_join(first)
	var second_path := recorder.spool_directory.path_join(second)
	recorder._upload(first)
	var id := first.trim_suffix(".json").get_slice("-",2)
	receipt(recorder,first_path,id,FileAccess.get_sha256(first_path),true,202,"0".repeat(64))
	check(FileAccess.file_exists(first_path) and recorder.clip_delivery_status(first).contains("HTTP 202") and recorder._receipt_retry_at.has(first),"unconfirmed clip stays intact and is individually deferred")
	recorder._retry_after=0
	recorder._next_scan=0
	recorder._next_send=0
	recorder._process(0)
	check(recorder._inflight_path==second_path,"next clip can send despite missing receipt for older clip")
	var second_id := second.trim_suffix(".json").get_slice("-",2)
	var digest := FileAccess.get_sha256(second_path)
	recorder._finish_request(HTTPRequest.RESULT_SUCCESS,429,PackedStringArray(["Retry-After: 75"]),PackedByteArray())
	check(recorder._retry_after-Time.get_ticks_msec()>=74000 and FileAccess.file_exists(second_path),"server cooldown honored, clip kept")
	recorder._retry_after=0
	receipt(recorder,second_path,second_id,digest,true,201,digest)
	check(not FileAccess.file_exists(second_path) and FileAccess.file_exists(first_path) and recorder._accepted_this_session==1,"verified receipt clears only the confirmed clip")
	var backup: Dictionary = recorder.export_queued_recovery()
	check(backup.count==1 and backup.skipped==0 and FileAccess.file_exists(first_path),"recovery export preserves the unsent original")
	if backup.count==1:
		var zip := ZIPReader.new()
		check(zip.open(backup.path)==OK,"recovery archive opens")
		var entry := "001-"+id+".json"
		check(zip.read_file(entry)==FileAccess.get_file_as_bytes(first_path),"recovery export contains the exact original bytes")
		check(not zip.read_file("manifest.json").get_string_from_utf8().contains(TOKEN),"manifest contains no pairing secret")
		zip.close()
		DirAccess.remove_absolute(backup.path)
	recorder.set_drain_only(false)
	recorder.tick(rider,"world",4000,60,null)
	check(recorder._start==4000,"explicit resume restarts recording")
	recorder.inactive()
	recorder.configure(false,"","")
	for name in recorder._queued(true):
		DirAccess.remove_absolute(recorder.spool_directory.path_join(name))
	DirAccess.remove_absolute(recorder.spool_directory)
	recorder.free()

func verify_storage_status(base: String, rider: Player) -> void:
	var status_only := Stream.new()
	status_only.spool_directory = base+"-status"
	root.add_child(status_only)
	status_only.set_process(false)
	check(status_only.configure(true,ENDPOINT,TOKEN),"status fixture can use isolated opt-in settings")
	# The normal 512 KiB bound plus 300-file cap hits the count first.
	# Simulate a damaged older spool with one oversized on-disk chunk to
	# exercise the independent byte budget without weakening either cap.
	DirAccess.make_dir_recursive_absolute(status_only.spool_directory)
	for index in Stream.MAX_SPOOL_FILES-1:
		var name := "chunk-local-%032x.json" % index
		var handle := FileAccess.open(status_only.spool_directory.path_join(name),FileAccess.WRITE)
		handle.seek(Stream.MAX_CHUNK_BYTES-1+int(index==0))
		handle.store_8(0)
		handle.close()
	status_only.tick(rider,"world",200000,60,null)
	var status := status_only.status_text()
	check(status.contains("150 MiB") and status.contains("299 queued") and status.contains("No queued files match"),
		"byte limit is distinct and counts but never forwards local-only chunks")
	for chunk in status_only._queued(true):
		DirAccess.remove_absolute(status_only.spool_directory.path_join(chunk))
	DirAccess.remove_absolute(status_only.spool_directory)
	# An occupied directory path must preserve the in-memory held clip and
	# explain the actual write failure instead of reporting a full queue.
	var obstacle := FileAccess.open(status_only.spool_directory,FileAccess.WRITE)
	obstacle.store_string("disposable fixture")
	obstacle.close()
	status_only.tick(rider,"world",202000,60,null)
	status_only.inactive()
	status = status_only.status_text()
	check(status.contains("local write unavailable") and status.contains("free space") and not status.contains("limit")
		and not status.contains(status_only.spool_directory) and not status_only._held.is_empty(),
		"write failure is actionable, displays no path, and leaves the clip held")
	check(FileAccess.get_file_as_string(status_only.spool_directory)=="disposable fixture",
		"spool failure does not remove the obstructing file")
	DirAccess.remove_absolute(status_only.spool_directory)
	status_only.configure(true,OTHER,TOKEN)
	status_only._process(0.0) # New scope cannot upload the old held clip.
	check(status_only._queued().is_empty() and status_only._queued(true).size()==1,
		"recovery writes the held report to its original scope without upload")
	for chunk in status_only._queued(true):
		DirAccess.remove_absolute(status_only.spool_directory.path_join(chunk))
	DirAccess.remove_absolute(status_only.spool_directory)
	status_only.configure(false,"","")
	status_only.free()

func _run() -> void:
	verify_description_limits()
	verify_title_queue()
	verify_project_desk_transport()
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
	recorder._inflight_path = path
	check(recorder.status_text().contains("Waiting for inbox confirmation") and recorder.status_text().contains("1 clip queued for this inbox"),
		"an in-flight report shows the count and waits for a receipt")
	receipt(recorder,path,parsed.id,digest,true,403,digest)
	check(FileAccess.file_exists(path) and recorder.status_text().contains("Check the saved pairing"),
		"HTTP pairing refusal retains the unsent file and explains what to check")
	receipt(recorder,path,parsed.id,digest,true,406,digest)
	check(FileAccess.file_exists(path),"HTTP failure retains unsent file")
	receipt(recorder,path,parsed.id,digest,true,202,digest)
	check(FileAccess.file_exists(path) and recorder.status_text().contains("Not confirmed yet"),
		"asynchronous acceptance is not a durable receipt; status does not treat it as sent")
	receipt(recorder,path,parsed.id,digest,true,201,"0".repeat(64))
	check(FileAccess.file_exists(path),"mismatched digest retains unsent file")
	receipt(recorder,path,parsed.id,digest,false,201,digest)
	check(FileAccess.file_exists(path) and recorder.status_text().contains("Inbox not reached"),
		"transport failure keeps the file and reports a retry instead of a local write failure")
	check(recorder.configure(true,OTHER,TOKEN) and recorder._queued().is_empty() and recorder._queued(true).size()==1,"changing endpoint cannot forward a prior recipient's report")
	check(recorder.status_text().contains("0 queued for this inbox; 1 for other pairings"),"other-pairing clips are distinguished without implying an inbox limit")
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
	recorder.tick(rider,"world",400000,60,null)
	check(recorder._blocked and recorder._queued().size()==Stream.MAX_SPOOL_FILES,"full queue pauses and preserves unsent data")
	var status := recorder.status_text()
	check(status.contains("300-file limit") and status.contains("300 queued") and status.contains("300 paired")
		and not status.contains(TOKEN) and not status.contains(ENDPOINT) and not status.contains(recorder.spool_directory),
		"file-cap status gives counts and leaves pairing details private")
	var oldest := recorder._oldest(recorder._queued(false,false))
	check(oldest==recorder._queued()[0],"a full unsorted inventory preserves stable oldest-first sending")
	var oldest_path := recorder.spool_directory.path_join(oldest)
	var oldest_id := oldest.trim_suffix(".json").get_slice("-",2)
	var oldest_hash := FileAccess.get_sha256(oldest_path)
	receipt(recorder,oldest_path,oldest_id,oldest_hash,true,201,oldest_hash)
	recorder.tick(rider,"world",401000,60,null)
	check(not recorder._blocked and recorder._start==401000 and recorder._queued().size()==Stream.MAX_SPOOL_FILES-1,
		"a verified paired receipt frees exactly one slot and recording resumes")
	recorder.inactive()
	check(recorder._queued().size()==Stream.MAX_SPOOL_FILES,"the freed slot accepts one new local clip without evicting any other")
	check(recorder.configure(true,OTHER,TOKEN),"switch to a different fixture pairing")
	recorder.tick(rider,"world",402000,60,null)
	check(recorder.status_text().contains("No queued files match") and recorder._queued().is_empty() and recorder._queued(true).size()==Stream.MAX_SPOOL_FILES,
		"other-scope clips count toward capacity but do not become eligible or disappear")
	verify_explicit_queue_clear(recorder.spool_directory)
	verify_canceled_marker_preserves_neighbors(recorder.spool_directory,rider)
	verify_storage_status(recorder.spool_directory,rider)
	verify_local_head_does_not_block(recorder.spool_directory)
	verify_server_reject_does_not_block(recorder.spool_directory)
	verify_drain_and_receipt_isolation(recorder.spool_directory,rider)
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
	recorder._inflight_file_digest = digest
	recorder._finish_request(HTTPRequest.RESULT_SUCCESS if transport else HTTPRequest.RESULT_CANT_CONNECT,
		code,PackedStringArray(),JSON.stringify({"id":id,"sha256":response_hash}).to_utf8_buffer())
