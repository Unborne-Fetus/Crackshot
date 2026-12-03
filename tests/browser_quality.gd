extends SceneTree
const Governor = preload("res://scripts/browser_quality.gd")
var failed := 0

func _initialize() -> void:
	var q := Governor.new()
	_expect(q.scale() == 0.92, "initial conservative full-field scale")
	_expect(q.submit(12) == 0.92 and q.submit(25) == 0.92, "two transient stutters do not change resolution")
	_expect(q.submit(40) == 0.82, "sustained poor FPS safely lowers 3D resolution")
	for i in 30:
		q.submit(28)
	_expect(q.scale() == 0.66, "resolution cannot drop below readable floor")
	for i in 4:
		q.submit(60)
	q.suspend()
	_expect(q.submit(60) == 0.66, "paused samples are discarded")
	for i in 24:
		q.submit(60)
	_expect(q.scale() == 0.92, "steady recovery returns to best world quality")
	if failed == 0:
		print("CRACKSHOT BROWSER QUALITY PASS: sustained-load governor has hysteresis, floor and reset")
	quit(failed)

func _expect(value: bool, message: String) -> void:
	if not value:
		failed = 1
		printerr("CRACKSHOT BROWSER QUALITY FAIL: " + message)
