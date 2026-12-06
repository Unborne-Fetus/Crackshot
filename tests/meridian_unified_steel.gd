extends "res://tests/meridian_render_contracts.gd"
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	await _mode("unified","res://build/meridian-unified-steel/","MERIDIAN UNIFIED STEEL")
