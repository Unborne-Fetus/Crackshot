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
	var rigid_contacts := 0
	var fallback_contacts := 0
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
					# The imported rigid forearm supersedes the folded fallback rings.
					# Its local Y=1 is the actual distal wrist contact.
					var contact: Vector3
					var rigid: bool = skin._marshal_arms.size()==4 and is_instance_valid(skin._marshal_arms[j*2]) and is_instance_valid(skin._marshal_arms[j*2+1])
					if rigid:
						var upper: MeshInstance3D = skin._marshal_arms[j*2]
						var lower: MeshInstance3D = skin._marshal_arms[j*2+1]
						if not upper.is_visible_in_tree() or not lower.is_visible_in_tree() or upper.to_global(Vector3.UP).distance_to(lower.global_position)>.004:
							printerr("Visible armor sleeve has a disconnected elbow")
							problems+=1
						contact=lower.to_global(Vector3.UP)
						rigid_contacts+=1
					else:
						var ring: Transform3D = skin._skeleton.get_bone_global_pose(skin._arms[j][-1])
						contact=skin.to_global(ring.origin)
						fallback_contacts+=1
					if contact.distance_to(wrist)>.004:
						printerr("Visible sleeve separated from wrist: ",contact.distance_to(wrist))
						problems += 1
				if pitch==0.0 and not gun._suit_last_offset.is_zero_approx():
					printerr("Ordinary aim was shifted")
					problems += 1
	if rigid_contacts+fallback_contacts==0:
		problems+=1
		printerr("No visible sleeve contacts exercised")
	if problems==0:
		print("CRACKSHOT LOOKDOWN PASS: original angles and stance coverage; %d imported and %d fallback wrist contacts"%[rigid_contacts,fallback_contacts])
	quit(1 if problems else 0)
