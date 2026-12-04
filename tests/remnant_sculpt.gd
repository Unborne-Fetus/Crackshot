extends SceneTree
const Enemy = preload("res://scripts/enemy.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("CRACKSHOT REMNANT SCULPT FAIL: ",label)

func _make(archetype: int, crowd: bool, x: float) -> Enemy:
	var guard := Enemy.new()
	guard.remnant_archetype = archetype
	guard.exterior_creature = true
	guard.fortress_crowd = crowd
	guard.position.x = x
	root.add_child(guard)
	guard.active = false
	return guard

func _triangles(instance: MeshInstance3D) -> int:
	return instance.mesh.surface_get_array_index_len(0) / 3

func _run() -> void:
	var scout := _make(0,false,-4.0)
	var reach := _make(1,false,0.0)
	var bulwark := _make(2,false,4.0)
	var ranked := _make(2,true,8.0)
	var other_ranked := _make(2,true,12.0)
	var scoutshell := scout._finisher_torso.get_node("ThoraxCarapace") as MeshInstance3D
	var reach_shell := reach._finisher_torso.get_node("ThoraxCarapace") as MeshInstance3D
	var bulwark_shell := bulwark._finisher_torso.get_node("ThoraxCarapace") as MeshInstance3D
	var ranked_shell := ranked._finisher_torso.get_node("ThoraxCarapace") as MeshInstance3D
	var other_ranked_shell := other_ranked._finisher_torso.get_node("ThoraxCarapace") as MeshInstance3D
	_expect(scoutshell.get_aabb().size.x < reach_shell.get_aabb().size.x
		and reach_shell.get_aabb().size.x < bulwark_shell.get_aabb().size.x, "different chest profiles are geometric, not just dye")
	var scout_mask := scout._head.get_node("BuriedMask") as MeshInstance3D
	var bulwark_mask := bulwark._head.get_node("BuriedMask") as MeshInstance3D
	_expect(bulwark_mask.get_aabb().size.y > scout_mask.get_aabb().size.y,
		"heavy silhouette grows its head crown")
	_expect(ranked_shell.mesh == other_ranked_shell.mesh and ranked_shell.material_override != other_ranked_shell.material_override
		and _triangles(ranked_shell) < _triangles(bulwark_shell), "crowd mesh is shared and coarser; damage materials remain per guard")
	for foe: Enemy in [scout,reach,bulwark,ranked,other_ranked]:
		for parent in foe._forearms:
			var reach_mesh := parent.get_node("FoldedReach") as MeshInstance3D
			_expect(reach_mesh.get_aabb().size.y > .26 and reach_mesh.mesh.get_surface_count() == 1, "arm anatomy is one posed draw surface")
		_expect(foe._head.has_node("VeiledEyes") and foe._forearms[1].is_ancestor_of(foe.cannon)
			and foe._charge_light.get_parent() == foe.cannon and foe._knees.is_empty(),
			"mask, lower mantle and held spectral attack retain a common gameplay rig")
		_expect(is_equal_approx(foe.collision.shape.radius,.28) and foe._head_collision.shape.radius < .20,
			"body and head gameplay volumes retain authored fit")
	if failures == 0:
		print("CRACKSHOT REMNANT SCULPT PASS: three role silhouettes, independent pose rig, shared lower-cost crowd art")
	quit(0 if failures == 0 else 1)
