extends "res://tests/meridian_render_contracts.gd"
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	await _mode("floor","res://build/meridian-floor-lights/","MERIDIAN FLOOR LIGHTS")
