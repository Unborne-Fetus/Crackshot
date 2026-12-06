extends "res://tests/meridian_render_contracts.gd"
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	await _mode("finish","res://build/meridian-steel-finishes/","MERIDIAN FINISH VARIATIONS")
