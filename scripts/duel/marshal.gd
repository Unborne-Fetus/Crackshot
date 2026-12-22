extends CharacterBody3D

signal defeated
const Marshal := preload("res://scripts/bronze_marshal.gd")
const Audio := preload("res://scripts/field_audio.gd")
var health := 100.
var visor := StandardMaterial3D.new()
var lights: Array[MeshInstance3D] = []
var body: Node3D
var holster: Node3D
var pistol: Node3D
var flash: OmniLight3D
var glint := MeshInstance3D.new()
var warning := StandardMaterial3D.new()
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
	_face(skeleton)
	_ground_shadow()
	pistol = preload("res://art/pistol/blondie_navy.glb").instantiate()
	hand.add_child(pistol)
	pistol.scale = Vector3.ONE*1.2
	flash = OmniLight3D.new()
	flash.light_color = Color("ffb85d")
	flash.omni_range = 3.
	flash.light_energy = 0.
	add_child(flash)
	var light := SphereMesh.new()
	light.radius = .041
	light.height = .082
	glint.mesh = light
	warning.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	warning.albedo_color = Color("fff19b")
	glint.material_override = warning
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pistol.add_child(glint)
	glint.position = Vector3(0,.025,-.46)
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

func reset(x: float, distance := 9.) -> void:
	if fall:
		fall.kill()
	health = 100.
	steps.stride = 0.
	position = Vector3(x,0,5.-distance)
	glint.hide()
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
	glint.visible = target.is_finite()
	var point := target if target.is_finite() else sight_point(player)
	var wrist := pistol.get_parent() as Node3D
	pistol.global_position = wrist.global_position + Vector3.UP*.06
	pistol.look_at(point)

func fire(player: CharacterBody3D) -> void:
	var origin := pistol.to_global(Vector3(0,.025,-.456))
	flash.global_position = origin
	glint.hide()
	flash.light_energy = 8.
	create_tween().tween_property(flash,"light_energy",0.,.11)
	Audio.spatial(self,&"pistol",origin,1.,48.)
	var ray := PhysicsRayQueryParameters3D.create(origin,origin+origin.direction_to(target)*50.,1,[get_rid()])
	ray.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	_trace(origin,hit.get("position",ray.to))
	if hit.get("collider")==player:
		player.take_damage_from(1000.,origin)
	elif not hit.is_empty():
		Audio.spatial(self,&"hit_grit",hit.position,-8.,30.)
	target = Vector3.INF

func _face(skeleton: Skeleton3D) -> void:
	var head := BoneAttachment3D.new()
	head.bone_name = "head"
	skeleton.add_child(head)
	visor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in [-1,1]:
		var slit := MeshInstance3D.new()
		var glass := BoxMesh.new()
		glass.size = Vector3(.084,.019,.016)
		slit.mesh = glass
		slit.position = Vector3(side*.058,.116,-.198)
		slit.rotation.z = side*.064
		slit.material_override = visor
		slit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		head.add_child(slit)
		lights.append(slit)

func _ground_shadow() -> void:
	var shadow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.28,.77)
	shadow.mesh = plane
	shadow.position.y = .008
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/duel_shadow.gdshader")
	shadow.material_override = paint
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)

func dress(rival: Dictionary) -> void:
	visor.albedo_color = Color(rival.eye)
	for slit in lights:
		slit.scale.x = .61 if rival.name=="VESPER" else 1.
		slit.scale.y = 1.63 if rival.name=="SUNDOWN" else 1.
	for item: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		if not item.mesh or item.mesh.get_surface_count()<4:
			continue
		for i in item.mesh.get_surface_count():
			var source := item.mesh.surface_get_material(i)
			if not source:
				continue
			var tag := source.resource_name.trim_prefix("fps_lower_")
			var kind := ["Felt and Woven Wool","Graphite and Enamel","Exposed Alloy","Patinated Bronze","Status Lamps"].find(tag)
			if kind<0:
				continue
			var paint := ShaderMaterial.new()
			paint.shader = preload("res://shaders/duel_marshal.gdshader")
			paint.set_shader_parameter("grit",preload("res://art/wilderness_ground/gravel_relief.png"))
			paint.set_shader_parameter("felt",Color(rival.cloth))
			paint.set_shader_parameter("enamel",Color(rival.armor))
			paint.set_shader_parameter("lamp",Color(rival.eye))
			paint.set_shader_parameter("finish",float(kind))
			item.set_surface_override_material(i,paint)


func _trace(origin: Vector3, end: Vector3) -> void:
	if origin.distance_squared_to(end)<.001:
		return
	var trace := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(.014,.014,origin.distance_to(end))
	trace.mesh = mesh
	trace.material_override = warning
	trace.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trace)
	trace.top_level = true
	trace.global_position = (origin+end)*.5
	trace.look_at(end)
	var tween := trace.create_tween()
	tween.tween_property(trace,"scale",Vector3(.02,.02,1.),.07)
	tween.tween_callback(trace.queue_free)
