extends SceneTree
const Actor = preload("res://scripts/player.gd")
const Gun = preload("res://scripts/arsenal.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var actor := Actor.new()
	actor.position = Vector3(21.93,96.95,-5293.88)
	actor.rotation.y = deg_to_rad(114.5)
	root.add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	var gun := Gun.new()
	root.add_child(gun)
	gun.setup(actor,actor.camera)
	gun.set_process(false)
	gun.set_physics_process(false)
	var skin: Node3D = actor.first_person_rig()
	var problems := 0
	for crouched: bool in [false,true]:
		actor.is_crouched = crouched
		actor._head.position.y = 1.11 if crouched else 1.56
		for slot: int in [3,0,1,2]:
			gun.slot = slot
			gun._show_slot()
			for pitch: float in [-86.0,-75.0,0.0]:
				actor._head.rotation.x = deg_to_rad(pitch)
				actor._reset_view_samples()
				for i in 28:
					actor._update_lower_suit(.016)
					gun._process(.016)
				var rig: Dictionary = gun._viewmodel_rigs[slot]
				var inverse: Transform3D = (skin.global_transform*skin._chest_pose).affine_inverse()
				for j in 2:
					var hand: Node3D = rig.offhand if j==0 else rig.firing
					if not hand.visible:
						continue
					var wrist := hand.to_global(Vector3(0,-.016,.058))
					if pitch<=-75.0 and (inverse*wrist).z>-.175:
						printerr("Wrist inside vest at slot %d, pitch %s, crouching %s: %s"%[slot,pitch,crouched,inverse*wrist])
						problems += 1
					var ring: Transform3D = skin._skeleton.get_bone_global_pose(skin._arms[j][-1])
					if skin.to_global(ring.origin).distance_to(wrist)>.004:
						printerr("Sleeve separated from wrist")
						problems += 1
				if pitch==0.0 and not gun._suit_last_offset.is_zero_approx():
					printerr("Ordinary aim was shifted")
					problems += 1
	if problems==0:
		print("CRACKSHOT LOOKDOWN PASS: exact report position; all weapons at -86/-75/0°, standing and crouching; same skinned wrist endpoints")
	quit(1 if problems else 0)
