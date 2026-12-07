extends SceneTree

const Enemy := preload("res://scripts/enemy.gd")
var failures := 0

class PreviousRemnant extends "res://scripts/enemy.gd":
	func _present_remnant_aftermath(_t: float) -> void:
		pass

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT REMNANT DEFEAT FAIL: ",label)

func _prepare(unit: CharacterBody3D) -> void:
	unit.exterior_creature = true
	unit.remnant_archetype = 1
	root.add_child(unit)
	unit._shot_death_count = 4 # Existing Orbit Shedding style, not a new death result.
	unit.warning = .11
	unit._pose_motion(.6)
	unit._arms[1].rotation.x = 1.34
	unit._head.rotation.y = .65
	unit.take_damage(unit.max_health+1.0)
	unit.set_physics_process(false)

func _run() -> void:
	var before := PreviousRemnant.new()
	var after := Enemy.new()
	_prepare(before)
	_prepare(after)
	var old_attack: Vector3 = before._arms[1].rotation
	var old_head: Vector3 = before._head.rotation
	_check(before._shot_death_style==after._shot_death_style and before._shot_death_style==4,
		"same ordinary remnant defeat style before and after")
	for unit in [before,after]:
		unit._advance_shot_death(1.0/60.0)
	var old_jump := old_attack.distance_to(before._arms[1].rotation) + old_head.distance_to(before._head.rotation)
	var new_jump := old_attack.distance_to(after._arms[1].rotation) + old_head.distance_to(after._head.rotation)
	_check(old_jump>.8 and new_jump<.14,"already wound-up head and arm transition continuously on first frame")
	await physics_frame
	await physics_frame
	for unit in [before,after]:
		_check(not unit.enabled and not unit.can_lock() and unit.collision.disabled and unit.visible,
			"immediate defeat and removed collision while visuals remain")
		unit._shot_death_time = unit._shot_death_duration*.80
		unit._advance_shot_death(0.0)
	var old_ember: float = before._wisps[0].global_basis.get_scale().x
	var new_ember: float = after._wisps[0].global_basis.get_scale().x
	_check(new_ember>old_ember*1.7 and new_ember<1.0 and before._visual_root.transform.is_equal_approx(after._visual_root.transform),
		"the existing ash trail remains readable while the shell still dissolves at the same rate")
	for unit in [before,after]:
		unit._advance_shot_death(unit._shot_death_duration)
		_check(not unit.visible and unit._shot_death_time<0.0,"same authored terminal hide frame")
		unit.reset_enemy()
		_check(unit.visible and unit.enabled,"encounter still resets for practice")
		unit.free()
	if failures==0:
		print("CRACKSHOT REMNANT DEFEAT PASS: first-frame joint delta %.3f to %.3f, ember scale %.3f to %.3f, same defeat timing" %
			[old_jump,new_jump,old_ember,new_ember])
	quit(1 if failures else 0)
