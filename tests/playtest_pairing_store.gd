extends SceneTree
const Store = preload("res://scripts/playtest_pairing_store.gd")
const ENDPOINT := "https://test.example/v1/chunks"
const TOKEN := "synthetic-fixture-not-a-real-key-123"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(passed: bool, label: String) -> void:
	if not passed:
		failures += 1
		printerr("PAIRING TEST FAIL: ",label)

func _run() -> void:
	var payload := JSON.stringify({"version":1,"endpoint":ENDPOINT,"token":TOKEN}).to_utf8_buffer()
	check(Store._decode(payload).get("token")==TOKEN,"valid saved consent payload")
	check(Store._decode("{".to_utf8_buffer()).is_empty(),"invalid payload rejected")
	check(Store._decode(JSON.stringify({"version":1,"endpoint":"http://test.example/v1/chunks","token":TOKEN}).to_utf8_buffer()).is_empty(),
		"incorrect endpoint cannot restore")
	if OS.has_feature("linux"):
		var shell := PackedStringArray(["-c","IFS= read -r x; printf '%s\\n' \"$x\""])
		check(Store._through_pipe("/bin/sh",shell,Marshalls.raw_to_base64(payload))==payload,"pipe transmits bytes without putting pairing in arguments")
	if OS.has_feature("windows"):
		var store := Store.new()
		store.path = "user://test-pairing-"+str(OS.get_process_id())+".dpapi"
		root.add_child(store)
		var path: String = store.path
		store.forget()
		check(not FileAccess.file_exists(path),"fresh install has no auto-resume permission")
		store.remember(ENDPOINT,TOKEN)
		await _settle(store)
		var encrypted := FileAccess.get_file_as_bytes(path)
		check(not encrypted.is_empty() and encrypted!=payload and not encrypted.get_string_from_ascii().contains(TOKEN),
			"Windows credential persisted only as encrypted DPAPI bytes")
		store.queue_free()
		await process_frame
		var reopened := Store.new()
		reopened.path = path
		root.add_child(reopened)
		var saved: Array[String] = []
		reopened.restored.connect(func(endpoint: String,token: String):
			saved.append(endpoint)
			saved.append(token)
		)
		reopened.restore()
		await _settle(reopened)
		check(saved==[ENDPOINT,TOKEN],"same Windows account resumes pairing in fresh settings instance")
		reopened.remember(ENDPOINT,TOKEN)
		check(reopened.forget(),"Stop accepted while protection is in flight")
		await _settle(reopened)
		check(not FileAccess.file_exists(path),"Stop removes durable pairing; stale write cannot revive it")
		saved.clear()
		reopened.restore()
		await _settle(reopened)
		check(saved.is_empty(),"Stop is honored on the following launch")
		reopened.queue_free()
	print("CRACKSHOT PLAYTEST PAIRING PASS" if failures==0 else "CRACKSHOT PLAYTEST PAIRING FAIL")
	quit(int(failures>0))

func _settle(store: Node) -> void:
	for i in ceili(float(Store.DPAPI_DEADLINE_MS+2500)/20.0):
		if store._job==null:
			return
		await create_timer(.02).timeout
	check(false,"secure pairing worker did not complete")
