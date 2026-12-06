extends "res://tests/meridian_layout_contracts.gd"
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	await _run_mode("training_guides","TRAINING FLOOR GUIDES")
