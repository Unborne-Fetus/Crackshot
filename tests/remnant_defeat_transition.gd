extends SceneTree

const Enemy := preload("res://scripts/enemy.gd")
const Commander := preload("res://scripts/commander.gd")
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
	await _test_cooled_shells()
	if failures==0:
		print("CRACKSHOT REMNANT DEFEAT PASS: first-frame joint delta %.3f to %.3f, ember scale %.3f to %.3f, same defeat timing" %
			[old_jump,new_jump,old_ember,new_ember])
	quit(1 if failures else 0)

func _test_cooled_shells() -> void:
	var tile := Node3D.new()
	root.add_child(tile)
	var floor := StaticBody3D.new()
	var box := CollisionShape3D.new()
	var size := BoxShape3D.new()
	size.size = Vector3(80,.2,80)
	box.shape = size
	box.position.y = -.1
	floor.add_child(box)
	tile.add_child(floor)
	await physics_frame
	await physics_frame
	var units: Array[CharacterBody3D] = []
	for k in Enemy.COOLED_SHELL_CAP+2:
		var unit := Enemy.new()
		unit.exterior_creature = true
		unit.remnant_archetype = k%Enemy.RemnantSculpt.FORM_COUNT
		unit.position.x = float(k)*2.0
		unit.fortress_crowd = k%2==0
		tile.add_child(unit)
		unit.set_physics_process(false)
		unit.take_damage(unit.max_health+1.0)
		unit._advance_shot_death(unit._shot_death_duration)
		units.append(unit)
		_check(not unit.visible and not unit.can_lock(),"ordinary and garrison Remnant hides on the original terminal frame")
	_check(get_nodes_in_group(Enemy.COOLED_SHELL_GROUP).size()==Enemy.COOLED_SHELL_CAP,
		"bounded number of decorations; oldest shells are removed immediately")
	var first: MeshInstance3D = units.front()._cooled_shell
	_check(is_instance_valid(first) and not first.visible and not first.is_in_group(Enemy.COOLED_SHELL_GROUP),
		"oldest decoration is evicted even before deferred free")
	var recent: CharacterBody3D = units.back()
	var shell: MeshInstance3D = recent._cooled_shell
	_check(is_instance_valid(shell) and shell.visible and shell.get_parent()==tile and shell.get_child_count()==0
		and shell.mesh.get_surface_count()==1 and shell.global_position.y<.9,
		"exact existing carapace is a single low mesh, with no collision or processing child")
	var min_y := INF
	for point: Vector3 in shell.mesh.get_faces():
		min_y = minf(min_y,shell.to_global(point).y)
	_check(absf(min_y-.008)<.002,"actual carapace surface seats onto the ground without hover or clipping")
	var unstreamed: CharacterBody3D = units[-2]
	unstreamed.free()
	_check(get_nodes_in_group(Enemy.COOLED_SHELL_GROUP).size()==Enemy.COOLED_SHELL_CAP-1,
		"streaming a guard out removes its decoration")
	recent.reset_enemy()
	_check(not is_instance_valid(recent._cooled_shell) and recent.enabled and recent.visible,
		"reset removes the shell before respawning original actor")
	recent.take_damage(recent.max_health+1.0)
	recent._advance_shot_death(recent._shot_death_duration)
	var timed: MeshInstance3D = recent._cooled_shell
	var now := 0.0
	while now<Enemy.COOLED_SHELL_SECONDS-2.25:
		await process_frame
		now += get_root().get_process_delta_time()
	var full_size := is_instance_valid(timed) and timed.visible and timed.global_basis.get_scale().is_equal_approx(Vector3.ONE)
	_check(full_size,"cooled shell holds its full shape for past the old 45-second window")
	while now<Enemy.COOLED_SHELL_SECONDS-1.0:
		await process_frame
		now += get_root().get_process_delta_time()
	if is_instance_valid(timed):
		var resting_lowest := INF
		for point: Vector3 in timed.mesh.get_faces():
			resting_lowest = minf(resting_lowest,timed.to_global(point).y)
		var size_y := timed.global_basis.get_scale().y
		_check(size_y>.05 and size_y<.99 and absf(resting_lowest-.008)<.003,
			"the last beat retracts the visual smoothly while keeping ground contact")
	else:
		_check(false,"cooled shell is still visible late in its retraction")
	while now<Enemy.COOLED_SHELL_SECONDS+.35:
		await process_frame
		now += get_root().get_process_delta_time()
	_check(not is_instance_valid(timed) and not recent.visible and not recent.enabled,
		"cooled shell expires without reviving or exposing collision")
	for unit in [Enemy.new(),Commander.new()]:
		tile.add_child(unit)
		unit.take_damage(unit.max_health+1.0)
		unit._advance_shot_death(unit._shot_death_duration)
		_check(not is_instance_valid(unit._cooled_shell),"training and boss aftermath visuals are unchanged")
	tile.free()
	await process_frame
	_check(get_nodes_in_group(Enemy.COOLED_SHELL_GROUP).is_empty(),"scene exit leaves no detached shells")
