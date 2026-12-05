extends SceneTree

const Stream = preload("res://scripts/playtest_stream.gd")
const View = preload("res://scripts/playtest_queue_view.gd")
const ENDPOINT := "https://fixture.example/v1/chunks"
const TOKEN := "local-fixture-key-0123456789012"
const A := "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
const B := "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
const C := "cccccccccccccccccccccccccccccccc"
var failures := 0

class FakeTransport extends Stream:
	var attempts: Array[String] = []
	func _request_payload(_headers: PackedStringArray,payload: PackedByteArray) -> Error:
		attempts.append(JSON.parse_string(payload.get_string_from_utf8()).id)
		return OK

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("QUEUE PREVIEW FAIL: ",message)

func fixture(s: Stream,scope: String,id: String, frames: Array, note: String = "Lighting on the east wall") -> String:
	var name := "chunk-%s-%s.json" % [scope,id]
	var path := s.spool_directory.path_join(name)
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify({"format":"crackshot-playtest-stream-v1","id":id,
		"duration_ms":1234,"frames":frames,"important_notes":[{"description":note}]}))
	file.close()
	return name

func _run() -> void:
	var s := FakeTransport.new()
	s.spool_directory = "user://queue-preview-%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(s.spool_directory)
	root.add_child(s)
	s.set_process(false)
	s.configure(true,ENDPOINT,TOKEN)
	var image := Image.create_empty(96,54,false,Image.FORMAT_RGB8)
	image.fill(Color.CHOCOLATE)
	var jpg := image.save_jpg_to_buffer(.6)
	var fake := jpg.duplicate()
	for i in range(2,fake.size()-9):
		if fake[i]==0xff and fake[i+1] in [0xc0,0xc1,0xc2]:
			fake[i+5] = 255
			break
	check(Stream._preview_jpeg_size_ok(jpg) and not Stream._preview_jpeg_size_ok(fake),"reject oversize jpeg before decoding")
	var frames: Array = []
	for entry in [jpg,fake,jpg]:
		frames.append({"mime":"image/jpeg","encoding":"base64","data":Marshalls.raw_to_base64(entry),"seconds_relative_to_end":-.7})
	var long_note := "museum ".repeat(998)+"east wall"
	var target := fixture(s,s._scope,A,frames,long_note)
	var other := fixture(s,"0000000000000000",B,[])
	var local := fixture(s,"local",C,[])
	check(s.preview_queue()==[target] and s.preview_report(other).is_empty() and s.preview_report("../"+target).is_empty(),
		"preview captures only current inbox and rejects traversal")
	var preview: Dictionary = s.preview_report(target)
	check(preview.get("frames",[]).size()==2 and preview.get("notes",[])==[long_note],"shows original stills and complete 1000-word notes")
	var gui := View.new()
	root.add_child(gui)
	gui.setup(s)
	gui.open()
	check(gui._notes.text==long_note,"queue viewer displays the complete saved description without truncation")
	var retry := gui.find_child("RetrySelectedClip",true,false) as Button
	var drain := gui.find_child("DrainPlaytestBacklog",true,false) as Button
	check(gui.find_child("ExportQueuedRecovery",true,false)!=null,"explicit local recovery archive available")
	check(drain!=null and not drain.disabled,"queue has an explicit drain-only mode")
	drain.pressed.emit()
	check(s.is_draining() and s.attempts.is_empty(),"drain toggle pauses recording without sending outside normal scheduling")
	drain.pressed.emit()
	check(not s.is_draining(),"resume is explicit")
	var next := gui.find_child("NextImage",true,false) as Button
	var view := gui.find_child("QueuedFrame",true,false) as TextureRect
	check(gui.visible and not retry.disabled and not next.disabled and view.texture!=null and s.attempts.is_empty(),
		"opening shows a real local still without contacting transport")
	next.pressed.emit()
	check(next.disabled and gui._frame==1,"frame pager reaches the next captured still")
	s._delivery_wait = Stream.DeliveryWait.SERVER_BUSY
	s._retry_after = Time.get_ticks_msec()+20000
	check(s.retry_report(target).contains("cooldown") and s.attempts.is_empty(),"respects inbox backoff")
	s._delivery_wait = Stream.DeliveryWait.CONNECTION
	retry.pressed.emit()
	check(s.attempts==[A] and s._inflight_path.get_file()==target and gui._notice.text.begins_with("Retry started"),
		"button retries only the chosen paired clip through the standard sender")
	retry.pressed.emit()
	check(s.attempts==[A] and s.retry_report(other).contains("no active"),"manual retry never duplicates or crosses scopes")
	s._finish_request(HTTPRequest.RESULT_CANT_CONNECT,0,PackedStringArray(),PackedByteArray())
	check(FileAccess.file_exists(s.spool_directory.path_join(target)) and s.preview_report(target).get("frames",[]).size()==2,
		"failed retry retains clip and its preview")
	s.configure(false,"","")
	gui.refresh()
	check(s.preview_queue()==[local] and retry.disabled and s.preview_report(target).is_empty(),
		"local-only preview is read-only and never restarts stopped reporting")
	for f in [target,other,local]:
		var path := s.spool_directory.path_join(f)
		check(FileAccess.file_exists(path),"feature never deletes an unconfirmed fixture")
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(s.spool_directory)
	gui.queue_free()
	s.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT QUEUE PREVIEW PASS")
	quit(failures)
