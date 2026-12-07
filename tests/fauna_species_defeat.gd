extends SceneTree
const Fauna := preload("res://scripts/basin_fauna_actor.gd")
var failures := 0

class PreviousFauna extends "res://scripts/basin_fauna_actor.gd":
	func _animate_species_defeat() -> void:
		_defeat_tween.tween_property(_rig,"rotation:z",1.31,.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_defeat_tween.tween_property(_rig,"position:y",-.19,.42)

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT FAUNA DEFEAT FAIL: ",label)

func _run() -> void:
	for which in [Fauna.CINDER_KESTREL,Fauna.RUST_DREDGER]:
		var before := PreviousFauna.new()
		var after := Fauna.new()
		for unit in [before,after]:
			unit.configure(which,Vector3.ZERO,null)
			root.add_child(unit)
			unit._update_rig(.016,.0)
			var defeated_at: Vector3 = unit.position
			unit.take_damage(unit.max_health+1.0)
			unit._defeat_tween.pause()
			_check(not unit.enabled and unit.collision_layer==0 and unit.collision_mask==0 and unit.position==defeated_at,
				"downed actor and collision stop immediately, not after the visual")
			unit._defeat_tween.custom_step(.42)
			_check(unit.visible,"same 0.42 s settle before corpse hold")
		_check(before._rig.rotation.z>1.24 and after._rig.rotation.z<.48,
			"no universal sideways flop on the previewed species")
		if which==Fauna.CINDER_KESTREL:
			_check(after._limbs[0].rotation.y>1.2 and after._limbs[1].rotation.y< -1.2
				and absf(before._limbs[1].rotation.y)<.15,
				"two opposing wings fold after the bird settles, unlike the fixed prior wings")
		else:
			_check(not after._skeleton.get_bone_pose_rotation(0).is_equal_approx(before._skeleton.get_bone_pose_rotation(0))
				and after._rig.position.y<-.20,"Dredger front legs now visibly fold under the sinking shell")
		for unit in [before,after]:
			unit._defeat_tween.custom_step(.76)
			_check(unit.visible,"same post-settle visibility duration")
			unit._defeat_tween.custom_step(.06)
			_check(not unit.visible,"same terminal hide after defeat")
			unit.free()
	if failures==0:
		print("CRACKSHOT FAUNA DEFEAT PASS: real Kestrel wing fold and Dredger leg collapse replace fixed flops, unchanged collision and lifespan")
	quit(1 if failures else 0)
