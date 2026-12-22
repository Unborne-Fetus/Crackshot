extends CharacterBody3D

signal defeated
const Marshal := preload("res://scripts/bronze_marshal.gd")
const Audio := preload("res://scripts/field_audio.gd")
var health := 100.
var body: Node3D
var holster: Node3D
var pistol: Node3D
var flash: OmniLight3D
var target := Vector3.INF
var fall: Tween
var steps := SideStep.new()

# Layer lateral footwork over the imported upper-body aim animation.
class SideStep extends SkeletonModifier3D:
	var phase := 0.
	var stride := 0.

	func _process_modification() -> void:
		if is_zero_approx(stride):
			return
		var rig := get_skeleton()
		for leg in [".L",".R"]:
			var t := phase + (PI if leg==".L" else 0.)
			var lift := maxf(0.,sin(t))
			var sway := .25*cos(t)*stride
			var bend := .41*lift*absf(stride)
			_rotate(rig,"thigh"+leg,sway,bend)
			_rotate(rig,"shin"+leg,0.,-2.*bend)
			_rotate(rig,"foot"+leg,-sway,bend)

	func _rotate(rig: Skeleton3D, bone: String, sway: float, bend: float) -> void:
		var idx := rig.find_bone(bone)
		var pose := rig.get_bone_pose_rotation(idx)
		rig.set_bone_pose_rotation(idx,Quaternion(Vector3.BACK,sway)*Quaternion(Vector3.RIGHT,bend)*pose)

func _ready() -> void:
	collision_layer = 2
	body = Marshal.build(false)
	add_child(body)
	holster = body.find_child("BoldSealRightHip",true,false)
	var hand := BoneAttachment3D.new()
	hand.bone_name = "hand.R"
	var skeleton := body.find_children("*","Skeleton3D",true,false)[0]
	skeleton.add_child(hand)
	skeleton.add_child(steps)
	pistol = preload("res://art/pistol/blondie_navy.glb").instantiate()
	hand.add_child(pistol)
	pistol.scale = Vector3.ONE*1.2
	flash = OmniLight3D.new()
	flash.light_color = Color("ffb85d")
	flash.omni_range = 3.
	flash.light_energy = 0.
	add_child(flash)
	# Head, coat and legs. Leave space between the boots.
	_hitbox(Vector3(0,1.57,0),Vector3(.36,.39,.39))
	_hitbox(Vector3(0,1.08,0),Vector3(.69,.65,.43))
	for side in [-1,1]:
		_hitbox(Vector3(side*.14,.39,0),Vector3(.22,.78,.36))
	reset(0.)

func _hitbox(at: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	add_child(shape)

func reset(x: float) -> void:
	if fall:
		fall.kill()
	health = 100.
	steps.stride = 0.
	position = Vector3(x,0,-4)
	rotation.y = PI
	body.rotation.x = 0.
	body.position = Vector3.ZERO
	body.play_clip("idle",0.)
	target = Vector3.INF
	holster.set_seated(true)
	pistol.hide()
	flash.light_energy = 0.

func is_active_hostile() -> bool:
	return health>0.

func take_damage(amount: float) -> void:
	health = maxf(0.,health-amount)
	if health>0.:
		return
	fall = create_tween().set_parallel()
	fall.tween_property(body,"rotation:x",1.53,.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(body,"position:y",.21,.48)
	defeated.emit()

func draw_pistol() -> void:
	body.play_clip("aim",.24)
	holster.set_seated(false)
	pistol.show()

func sidestep(distance: float) -> void:
	position.x += distance
	steps.phase = fposmod(steps.phase+absf(distance)*TAU/.85,TAU)
	steps.stride = signf(distance)

func sight_point(player: CharacterBody3D) -> Vector3:
	return player.position+Vector3.UP*(.67 if player.is_crouched else 1.15)

func track(player: CharacterBody3D) -> void:
	var facing := Vector3(player.position.x,0,player.position.z)
	if position.distance_squared_to(facing)>.001:
		look_at(facing)
	var point := target if target.is_finite() else sight_point(player)
	var wrist := pistol.get_parent() as Node3D
	pistol.global_position = wrist.global_position + Vector3.UP*.06
	pistol.look_at(point)

func fire(player: CharacterBody3D) -> void:
	var origin := pistol.to_global(Vector3(0,.025,-.456))
	flash.global_position = origin
	flash.light_energy = 6.
	create_tween().tween_property(flash,"light_energy",0.,.11)
	Audio.spatial(self,&"pistol",origin,1.,48.)
	var ray := PhysicsRayQueryParameters3D.create(origin,origin+origin.direction_to(target)*50.,1,[get_rid()])
	ray.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.get("collider")==player:
		player.take_damage_from(1000.,origin)
	elif not hit.is_empty():
		Audio.spatial(self,&"hit_grit",hit.position,-8.,30.)
	target = Vector3.INF
