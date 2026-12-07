extends SceneTree
## Cosmetic-only release regression for the shared suit rain response.
const Body := preload("res://scripts/first_person_body.gd")
const Rain := preload("res://tests/body_rain_regression.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT BODY RAIN RELEASE FAIL: ", label)

func _run() -> void:
	var wet := Body.new()
	var dry := Body.new()
	root.add_child(wet)
	root.add_child(dry)
	await process_frame
	_check(not wet._rain_finish.is_empty() and not dry._rain_finish.is_empty(),
		"both independent suit instances expose weather-responsive materials")
	var dry_records: Array = dry._rain_finish.values()
	var wet_records: Array = wet._rain_finish.values()
	for wet_record: Dictionary in wet_records:
		for dry_record: Dictionary in dry_records:
			_check(wet_record.material != dry_record.material,
				"weather overrides are never shared between suit instances")
	for i in 8:
		wet.update_rain_finish(.25, 1.0)
	_check(is_equal_approx(wet._rain_amount, 1.0), "one suit reaches full exposure")
	_check(is_zero_approx(dry._rain_amount), "the second suit remains dry")
	for record: Dictionary in dry_records:
		_check(is_equal_approx(record.material.roughness, record.roughness)
			and is_equal_approx(record.material.metallic_specular, record.specular),
			"wetting a separate suit cannot alter the dry suit finish")
	for i in 40:
		wet.update_rain_finish(.25, 0.0)
	Rain.check_finish(wet, _check)
	_check(is_zero_approx(dry._rain_amount), "dry control remains unchanged after full cycle")
	wet.free()
	dry.free()
	if failures == 0:
		print("CRACKSHOT BODY RAIN RELEASE PASS: independent cosmetic suit finishes, wet and dry cycles, shared source preservation")
	quit(int(failures > 0))
