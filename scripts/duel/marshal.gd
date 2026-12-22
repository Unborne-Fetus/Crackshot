extends CharacterBody3D

signal defeated(victim: CharacterBody3D)
signal deflected
var plating: BoneAttachment3D
var armored := false:
	set(enabled):
		armored = enabled
		if enabled and not plating:
			_build_armor()
		if plating:
			plating.visible = enabled
		chest.visible = not enabled
const Impact := preload("res://scripts/duel/impact.gd")
var precision := false
var kick := 0.
const Marshal := preload("res://scripts/bronze_marshal.gd")
const Audio := preload("res://scripts/field_audio.gd")
var health := 100.
var visor := StandardMaterial3D.new()
var hat := BoneAttachment3D.new()
var chest := BoneAttachment3D.new()
var costume := ""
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
	armored = false
	precision = false
	kick = 0.
	collision_layer = 2
	show()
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

func is_sidearm_head_hit(index: int) -> bool:
	precision = index==0
	return precision

func take_damage(amount: float) -> void:
	if armored and not precision:
		var point := to_global(Vector3(0,1.1,-.25))
		Impact.burst(self,point,Color("8ed9ff"),18)
		Audio.spatial(self,&"hit_metal",point,-1.,38.)
		deflected.emit()
		return
	health = maxf(0.,health-amount)
	if health>0.:
		return
	collision_layer = 0
	glint.hide()
	Impact.burst(self,global_position+Vector3.UP*(1.61 if precision else 1.18),visor.albedo_color)
	fall = create_tween().set_parallel()
	fall.tween_property(body,"rotation:x",1.53,.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(body,"position:y",.21,.48)
	defeated.emit(self)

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
	kick = maxf(0.,kick-get_physics_process_delta_time()*6.)
	pistol.rotate_object_local(Vector3.RIGHT,kick*.34)

func fire(player: CharacterBody3D) -> void:
	var origin := pistol.to_global(Vector3(0,.025,-.456))
	flash.global_position = origin
	glint.hide()
	flash.light_energy = 8.
	kick = 1.
	Impact.burst(self,origin,Color("b2a09a"),9,true)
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
		Impact.burst(self,hit.position,Color("efa752"),13)
	target = Vector3.INF

func _face(skeleton: Skeleton3D) -> void:
	hat.bone_name = "head"
	chest.bone_name = "chest"
	skeleton.add_child(hat)
	skeleton.add_child(chest)
	visor.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in [-1,1]:
		var slit := _detail(hat,Vector3(side*.059,.116,-.229),Vector3(.085,.018,.012),visor)
		slit.rotation.z = side*.105
		lights.append(slit)

func _detail(parent: Node3D, at: Vector3, size: Vector3, material: Material, round_part := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	if round_part:
		var disc := CylinderMesh.new()
		disc.radial_segments = 16
		disc.top_radius = size.x*.5
		disc.bottom_radius = size.x*.5
		disc.height = size.z
		part.mesh = disc
		part.rotation.x = PI*.5
	else:
		var box := BoxMesh.new()
		box.size = size
		part.mesh = box
	part.position = at
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _paint(color: Color, metal := .0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = .41 if metal>0. else .78
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = .21
	return mat

# Accessories follow the same animated rig as the poncho and hat.
func _tailor(rival: Dictionary) -> void:
	if costume==rival.name:
		return
	costume = rival.name
	for anchor in [hat,chest]:
		for old in anchor.get_children():
			if not old is MeshInstance3D or old not in lights:
				old.free()
	var gold := _paint(Color("edb55a") if costume!="VESPER" else Color("cadcec"),.54)
	var leather := _paint(Color("462731"))
	var black := _paint(Color("171325"),.29)
	var cloth := _paint(Color(rival.cloth))
	var accent := _paint(Color(rival.eye),.24)
	_detail(hat,Vector3(0,.117,-.205),Vector3(.229,.064,.036),black)
	for side in [-1,1]:
		var brow := _detail(hat,Vector3(side*.062,.145,-.225),Vector3(.109,.009,.014),gold)
		brow.rotation.z = side*.135
		if costume in ["SWITCH","STORM"]:
			_detail(hat,Vector3(side*.059,.116,-.231),Vector3(.1,.1,.025),gold,true)
			_detail(hat,Vector3(side*.059,.116,-.249),Vector3(.084,.084,.014),black,true)
			_detail(hat,Vector3(side*.059,.116,-.258),Vector3(.048,.048,.012),visor,true)
		if costume=="STORM":
			_detail(hat,Vector3(side*.176,.21,0),Vector3(.016,.33,.018),gold).rotation.z = -side*.36
	var center := Vector3(.03,.234,-.169)
	_detail(hat,center,Vector3(.056,.056,.018),gold,true)
	_detail(hat,center+Vector3.FORWARD*.011,Vector3(.039,.039,.012),cloth,true)
	_detail(hat,center+Vector3.FORWARD*.02,Vector3(.017,.017,.008),accent).rotation.z = .785
	if costume in ["SUNDOWN","VESPER"]:
		for i in 3:
			var plume := _detail(hat,Vector3(.17+i*.033,.336,-.034),Vector3(.046,.24-i*.025,.018),accent if i==1 else cloth)
			plume.rotation.z = -.35-i*.18
	# Etched deputy's pin and a cartridge sling.
	var pin := Vector3(.18,.255,-.289)
	_detail(chest,pin,Vector3(.147,.147,.031),leather,true)
	_detail(chest,pin+Vector3.FORWARD*.017,Vector3(.125,.125,.018),gold,true)
	_detail(chest,pin+Vector3.FORWARD*.03,Vector3(.114,.114,.014),black,true)
	for i in 3:
		_detail(chest,pin+Vector3.FORWARD*.041,Vector3(.022,.113,.01),gold).rotation.z = i*PI/3.
	_detail(chest,pin+Vector3.FORWARD*.05,Vector3(.046,.046,.012),accent,true)
	var sling := Node3D.new()
	chest.add_child(sling)
	sling.position = Vector3(-.092,.065,-.277)
	sling.rotation.z = .71
	_detail(sling,Vector3.ZERO,Vector3(.096,.92,.034),leather)
	for side in [-1,1]:
		_detail(sling,Vector3(side*.041,0,-.018),Vector3(.003,.91,.004),gold)
	for i in 6:
		_detail(sling,Vector3(0,i*.066-.137,-.033),Vector3(.11,.044,.042),gold,true).rotation = Vector3(0,PI*.5,0)
		_detail(sling,Vector3(.007,i*.066-.137,-.048),Vector3(.059,.059,.029),leather)

func _build_armor() -> void:
	plating = BoneAttachment3D.new()
	plating.bone_name = "chest"
	chest.get_parent().add_child(plating)
	var steel := ShaderMaterial.new()
	steel.shader = preload("res://shaders/duel_plate.gdshader")
	steel.set_shader_parameter("grit",preload("res://art/wilderness_ground/gravel_relief.png"))
	plating.position.y = .115
	var graphite := _paint(Color("1c273a"),.52)
	var brass := _paint(Color("ebb758"),.64)
	# Paired overlapping plates slope back from the center ridge.
	for side in [-1,1]:
		var panel := Node3D.new()
		plating.add_child(panel)
		panel.rotation.y = side*-.26
		panel.position = Vector3(0,.08,-.35)
		for i in 4:
			var width := .32-.026*i
			var origin := Vector3(side*width*.5,.224-.139*i,.01*i)
			_detail(panel,origin,Vector3(width,.13,.08),steel)
			_detail(panel,origin+Vector3(0,-.047,-.043),Vector3(width,.022,.009),graphite)
			_detail(panel,origin+Vector3(side*(width*.5-.035),.02,-.05),Vector3(.024,.024,.019),brass,true)
		_detail(panel,Vector3(side*.107,.226,-.045),Vector3(.208,.028,.015),graphite)
		_detail(panel,Vector3(side*.107,.226,-.054),Vector3(.18,.01,.007),visor)
	_detail(plating,Vector3(0,.083,-.377),Vector3(.115,.115,.05),graphite,true)
	_detail(plating,Vector3(0,.083,-.41),Vector3(.057,.057,.022),brass).rotation.z = PI*.25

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
	_tailor(rival)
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
