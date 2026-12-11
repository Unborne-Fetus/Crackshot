extends Node3D
## A single skinned first-person suit. Existing gameplay animation curves
## provide anchors; only cosmetic geometry is bound here, never collision.
const SOFT := preload("res://scripts/soft_limb_mesh.gd")
const Marshal := preload("res://scripts/bronze_marshal.gd")
const Contacts := preload("res://scripts/marshal_contact_parts.gd")
const HipProp := preload("res://scripts/player_holster.gd")
var _hip_prop: Node3D
const SkinBuilder := preload("res://scripts/player_skin_builder.gd")
const FabricSource := preload("res://scripts/suit_sleeve.gd")
const FOLDED := Transform3D(Basis(Vector3(.0001,0,0),Vector3(0,.0001,0),Vector3(0,0,.0001)),Vector3(0,-4,0))
const ARM_SECTIONS := 6
const REFLECTION_HEAD_LAYER := 17
var _reflection_head: Node3D
var _reflection_drape: MeshInstance3D

var _skeleton: Skeleton3D
var _rider_mesh: MeshInstance3D
var _builder := SkinBuilder.new()
var _chest := 0
var _joint_sizes: Array[Vector2] = []
var _hips := 0
var _head_bone := 0
var _showcase_head := false
var _limb_roots: Array[Dictionary] = []
var _supplement: Array[Dictionary] = []
var _arms: Array[PackedInt32Array] = []
var _arm_active: Array[bool] = []
var _chest_pose := Transform3D.IDENTITY
var _pelvis_pose := Transform3D.IDENTITY
var _stride_strength := 0.0
var _duck := 0.0
var _slide := 0.0
var _body_active := false
var _run := 0.0
var _air := 0.0
var _pose_grounded := true
var _drop_speed := 0.0
var _impact_strength := 0.0
var _impact_age := .36
var _direction := Vector2.ZERO
var _breath_clock := 0.0
var _skin_bound := false
var _external_active := false
var _marshal: Node3D
var _marshal_torso: MeshInstance3D
var _marshal_arms: Array[MeshInstance3D] = []
var _rain_finish: Dictionary = {}
var _rain_amount := 0.0

func _ready() -> void:
	_skeleton = Skeleton3D.new()
	_skeleton.name = "PlayerSkeleton"
	add_child(_skeleton)
	_add_bone("Root",Transform3D.IDENTITY,-1)
	_rider_mesh = MeshInstance3D.new()
	_rider_mesh.name = "PlayerSkinnedMesh"
	add_child(_rider_mesh)
	_rider_mesh.skeleton = _rider_mesh.get_path_to(_skeleton)
	_rider_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rider_mesh.custom_aabb = AABB(Vector3(-2.8,-1.4,-3.8),Vector3(5.6,4.5,7.5))
	_make_suit()
	_publish_mesh()
	_hip_prop = HipProp.attach(self,Transform3D.IDENTITY)
	_marshal = Marshal.build(true)
	if is_instance_valid(_marshal):
		add_child(_marshal)
		_marshal.position.z = .11
		_install_imported_reflection_parts()
		# The lower-only import omits the chest on some asset revisions.
		# Reuse the authored armor contact mesh as a separate headless torso.
		_marshal_torso=Contacts.create_part("Chest",self)
		for side in ["Left", "Right"]:
			_marshal_arms.append(Contacts.create_part(side+"UpperArm", self))
			_marshal_arms.append(Contacts.create_part(side+"Forearm", self))
	_body_active = true
	for instance: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		if instance!=_rider_mesh:
			_install_rain_finish(instance)
	hide_for_action()

func _add_bone(tag: String, rest: Transform3D,parent: int=0) -> int:
	var index := _skeleton.get_bone_count()
	_skeleton.add_bone(tag)
	if parent>=0:
		_skeleton.set_bone_parent(index,parent)
		_skeleton.set_bone_rest(index,_skeleton.get_bone_global_rest(parent).affine_inverse()*rest)
	else:
		_skeleton.set_bone_rest(index,rest)
	_skeleton.reset_bone_pose(index)
	return index

func _rest(index: int) -> Transform3D:
	return _skeleton.get_bone_global_rest(index)

func _publish_mesh() -> void:
	_rider_mesh.mesh = _builder.finish()
	_rider_mesh.skin = _skeleton.create_skin_from_rest_transforms()
	_install_rain_finish(_rider_mesh,true)

# Only local suit overrides are changed; the imported asset stays dry.
func _rain_material(source: Material) -> Material:
	if not source is StandardMaterial3D:
		return source
	var dry := source as StandardMaterial3D
	if dry.emission_enabled or dry.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
		return source
	var key := dry.get_instance_id()
	if not _rain_finish.has(key):
		var local := dry.duplicate() as StandardMaterial3D
		_rain_finish[key] = {"material":local,"roughness":dry.roughness,"specular":dry.metallic_specular,"source":dry}
		_apply_rain_finish(_rain_finish[key])
	return _rain_finish[key].material

func _install_rain_finish(instance: MeshInstance3D,from_mesh := false) -> void:
	if not is_instance_valid(instance.mesh):
		return
	if instance.material_override!=null:
		instance.material_override=_rain_material(instance.material_override)
		return
	for surface in instance.mesh.get_surface_count():
		var original: Material = instance.mesh.surface_get_material(surface) if from_mesh else instance.get_active_material(surface)
		var local := _rain_material(original)
		if local!=original:
			instance.set_surface_override_material(surface,local)

func _apply_rain_finish(record: Dictionary) -> void:
	var material: StandardMaterial3D = record.material
	var roughness: float = record.roughness
	material.roughness=lerpf(roughness,minf(roughness,.27),_rain_amount*.75)
	material.metallic_specular=lerpf(record.specular,maxf(record.specular,.60),_rain_amount*.70)

func update_rain_finish(delta: float, exposure: float) -> void:
	if not is_finite(delta) or delta<=0.0 or not is_finite(exposure):
		return
	var target := clampf(exposure,0.0,1.0)
	var next := move_toward(_rain_amount,target,minf(delta,.25)*(.5 if target>_rain_amount else .11))
	if is_equal_approx(next,_rain_amount):
		return
	_rain_amount=next
	for record: Dictionary in _rain_finish.values():
		_apply_rain_finish(record)

func _put(bone: int, at: Transform3D) -> void:
	_skeleton.set_bone_global_pose_override(bone,at,1.0,true)

func _make_suit() -> void:
	var textile := _mat(Contacts.GRAPHITE,.24,.65)
	if FabricSource.textile==null:
		FabricSource.textile = FabricSource._weave()
	textile.albedo_texture = FabricSource.textile
	var rubber := _mat(Color("#222b2d"),.01,.91)
	var armor := _mat(Contacts.GRAPHITE,.53,.51)
	var band := _mat(Contacts.BRONZE,.69,.43)
	_hips = _add_bone("Pelvis",Transform3D(Basis.IDENTITY,Vector3(0,.925,.143)))
	_chest = _add_bone("Chest",Transform3D(Basis.IDENTITY,Vector3(0,.997,.175)),_hips)
	# One garment section across the waist, rib cage and shoulders. Overlapping
	# hip weights keep the fabric seam from opening as the player crouches.
	var jacket := SOFT.sweep([
		[Vector3(0,-.166,-.015),.182,.098],
		[Vector3(0,-.119,-.011),.224,.122],
		[Vector3(0,-.051,-.006),.228,.128],
		[Vector3(0,.021,0),.212,.122],
		[Vector3(0,.076,.006),.225,.118],
		[Vector3(0,.146,.027),.228,.102],
		[Vector3(0,.180,.032),.198,.087],
		[Vector3(0,.207,.036),.108,.063]
	],16)
	_builder.add(jacket,textile,_rest(_chest),_hips,_chest,Vector3.UP,-.12,.12)
	var belt := SOFT.sweep([
		[Vector3(0,-.031,.001),.222,.122],[Vector3(0,-.018,.003),.231,.130],
		[Vector3(0,.011,.010),.230,.126],[Vector3(0,.024,.012),.220,.118]
	],16)
	_builder.add(belt,armor,_rest(_hips),_hips)
	var yoke := SOFT.sweep([
		[Vector3(0,.045,-.102),.101,.020],
		[Vector3(0,.070,-.106),.153,.016],
		[Vector3(0,.122,-.087),.157,.016],
		[Vector3(0,.148,-.075),.148,.018]
	],14)
	_builder.add(yoke,armor,_rest(_chest),_chest)
	_build_helmet(textile,armor)

	for side: int in [-1,1]:
		var prefix := "Left" if side<0 else "Right"
		var hip := Vector3(side*.111,.882,.158)
		var heel := Vector3(side*.145,.012,-.151+side*.018)
		var ankle := heel+Vector3.UP*.076
		var knee := hip.lerp(heel+Vector3.UP*.08,.50)+Vector3(side*.027,.016,-.045)
		var upper := _add_bone(prefix+"Thigh",_frame(hip,knee),_hips)
		var lower := _add_bone(prefix+"Shin",_frame(knee,ankle),upper)
		var foot := _add_bone(prefix+"Foot",Transform3D(Basis.IDENTITY,heel),lower)
		var kneecap := _add_bone(prefix+"KneeTrim",Transform3D(Basis.IDENTITY,knee),lower)
		var joint_local := knee-hip
		var ankle_local := ankle-hip
		var limb := SOFT.sweep([
			[Vector3(0,.074,.025),.094,.081],
			[Vector3(0,-.01,.002),.105,.082],
			[joint_local*.47,.095,.079],
			[joint_local*.84,.079,.071],
			[joint_local,.075,.070],
			[joint_local.lerp(ankle_local,.28),.070,.062],
			[joint_local.lerp(ankle_local,.68),.058,.055],
			[ankle_local+Vector3.DOWN*.031,.052,.051]
		],14)
		_builder.add(limb,textile,Transform3D(Basis.IDENTITY,hip),upper,lower,Vector3.DOWN,.30,.55)
		var boot := SOFT.sweep([
			[Vector3(0,.030,-.161),.057,.019],[Vector3(0,.033,-.111),.077,.028],
			[Vector3(0,.052,-.034),.078,.048],[Vector3(0,.070,.044),.071,.062]
		],12)
		_builder.add(boot,rubber,_rest(foot),foot)
		var sole := BoxMesh.new()
		sole.size = Vector3(.122,.019,.183)
		_builder.add(sole,armor,_rest(foot)*Transform3D(Basis.IDENTITY,Vector3(0,.012,-.063)),foot)
		var shield := SOFT.sweep([
			[Vector3(0,-.074,-.045),.044,.025],[Vector3(0,-.035,-.067),.070,.037],
			[Vector3(0,.028,-.068),.075,.034],[Vector3(0,.063,-.051),.048,.020]
		],10)
		_builder.add(shield,armor,_rest(kneecap),kneecap)
		var strap := BoxMesh.new()
		strap.size = Vector3(.10,.017,.019)
		_builder.add(strap,band,_rest(kneecap)*Transform3D(Basis.IDENTITY,Vector3(0,-.009,-.106)),kneecap)
		_limb_roots.append({"t":upper,"s":lower,"f":foot,"k":kneecap,"side":side})
		_joint_sizes.append(Vector2(hip.distance_to(knee),knee.distance_to(ankle)))
		_make_arm(prefix,side,textile)

func _build_helmet(textile: Material, shell: Material) -> void:
	_head_bone = _add_bone("Head",Transform3D(Basis.IDENTITY,Vector3(0,1.36,.203)),_chest)
	var neck := SOFT.sweep([
		[Vector3(0,-.18,.009),.126,.080],[Vector3(0,-.122,.007),.102,.073],
		[Vector3(0,-.044,.001),.074,.058],[Vector3(0,.016,0),.071,.054]
	],16)
	_builder.add(neck,textile,_rest(_head_bone),_head_bone)
	var helmet := SOFT.sweep([
		[Vector3(0,-.047,.001),.076,.064],[Vector3(0,-.012,0),.092,.086],
		[Vector3(0,.061,0),.115,.101],[Vector3(0,.130,.009),.115,.096],
		[Vector3(0,.177,.015),.090,.081],[Vector3(0,.198,.020),.058,.059]
	],18)
	_builder.add(helmet,shell,_rest(_head_bone),_head_bone)
	var visor := SOFT.sweep([
		[Vector3(0,.046,-.074),.037,.017],[Vector3(0,.063,-.087),.096,.029],
		[Vector3(0,.113,-.090),.099,.030],[Vector3(0,.136,-.075),.072,.022]
	],18)
	var visor_finish := _mat(Color("#283632"),.38,.28)
	_builder.add(visor,visor_finish,_rest(_head_bone),_head_bone)
	# Reuse the authored helmet meshes, but keep this separate visual on a
	# reflection-only layer. The first-person skinned head remains folded.
	_reflection_head=Node3D.new()
	_reflection_head.name="ReflectionHelmet"
	add_child(_reflection_head)
	for spec: Array in [[neck,textile],[helmet,shell],[visor,visor_finish]]:
		var piece := MeshInstance3D.new()
		piece.mesh=spec[0]
		piece.material_override=spec[1]
		piece.layers=1<<(REFLECTION_HEAD_LAYER-1)
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_reflection_head.add_child(piece)
	_reflection_head.hide()
	_put(_head_bone,FOLDED)

func _install_imported_reflection_parts() -> void:
	var imported_head := Marshal.reflection_part("head")
	if imported_head!=null:
		for child in _reflection_head.get_children():
			child.free()
		var piece := MeshInstance3D.new()
		piece.name="MarshalHeadReflection"
		piece.mesh=imported_head
		piece.layers=1<<(REFLECTION_HEAD_LAYER-1)
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_reflection_head.add_child(piece)
	var drape := Marshal.reflection_part("drape")
	if drape!=null:
		_reflection_drape=MeshInstance3D.new()
		_reflection_drape.name="MarshalDrapeReflection"
		_reflection_drape.mesh=drape
		_reflection_drape.layers=1<<(REFLECTION_HEAD_LAYER-1)
		_reflection_drape.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_reflection_drape)
		_reflection_drape.hide()

func set_model_preview(enabled: bool) -> void:
	# Orthographic model/animation previews can show the helmet. In normal
	# first person its bone is culled to keep self-geometry off the camera.
	_showcase_head = enabled
	if is_instance_valid(_reflection_head):
		_reflection_head.visible=_body_active and not enabled
	if is_instance_valid(_reflection_drape):
		_reflection_drape.visible=_body_active and not enabled
	if enabled:
		for part in _marshal_arms:
			if is_instance_valid(part):
				part.hide()
	if not enabled:
		_put(_head_bone,FOLDED)


func _make_arm(prefix: String, side: int, textile: Material) -> void:
	# Six independently weighted cross-sections keep the arm surface joined
	# through its bends and provide retarget points for the curved sleeves.
	var ids := PackedInt32Array()
	var start := Vector3(side*.166,1.175,.188)
	for i in ARM_SECTIONS:
		var at := start+Vector3.FORWARD*(float(i)/(ARM_SECTIONS-1)*.54)
		var frame := Basis(Vector3.RIGHT,Vector3.UP,Vector3.BACK)
		ids.append(_add_bone(prefix+"Arm_%02d"%i,Transform3D(frame,at),_chest if i==0 else ids[i-1]))
	_arms.append(ids)
	_arm_active.append(true)
	var rows := []
	for i in range((ARM_SECTIONS-1)*3+1):
		var progress := float(i)/float((ARM_SECTIONS-1)*3)
		var halfwidth := lerpf(.062 if side<0 else .071,.027,progress*progress)
		rows.append([start+Vector3.FORWARD*(progress*.54),halfwidth,halfwidth*.83])
	# A continuous tube with blended vertices between adjacent anchors;
	# there are no rigid sleeve segments or hard segment normals.
	var sleeve := SOFT.sweep(rows,14,true)
	_builder.add(sleeve,textile,Transform3D.IDENTITY,ids[0],-1,Vector3.FORWARD,-start.z,.54-start.z,ids)

	_hide_arm(_arms.size()-1)

func bind_performance_sources(roots: Array[Node3D], excluded: Array[Node3D]) -> void:
	if _skin_bound:
		return
	_skin_bound = true
	for item: Node3D in roots:
		if is_instance_valid(item):
			_register_geometry(item,excluded)
	_publish_mesh()
	_builder = null

func _register_geometry(node: Node, excluded: Array[Node3D]) -> void:
	if excluded.has(node):
		return
	if node is MeshInstance3D:
		var shape := node as MeshInstance3D
		if is_instance_valid(shape.mesh):
			var bone := _add_bone("PoseDetail%03d"%_supplement.size(),Transform3D.IDENTITY)
			_builder.add(shape.mesh,shape.material_override,Transform3D.IDENTITY,bone)
			_supplement.append({"node":shape,"bone":bone,"shown":false})
			shape.layers = 0
			_put(bone,FOLDED)
	for child in node.get_children():
		_register_geometry(child,excluded)

func sync_performance_sources() -> void:
	var undo_world := global_transform.affine_inverse()
	_external_active = false
	for record: Dictionary in _supplement:
		var node: MeshInstance3D = record.node
		var showing := is_instance_valid(node) and node.is_visible_in_tree()
		if showing:
			_external_active = true
			_put(record.bone,undo_world*node.global_transform)
		elif record.shown:
			_put(record.bone,FOLDED)
		record.shown = showing
	_rider_mesh.visible = _body_active or _external_active

func held_gear_clearance(camera: Camera3D, samples: PackedVector3Array) -> Vector3:
	# When looking down, screen-down rotates into the actor's chest.
	# Keep the complete grip ahead of the sarape's folded leading edge.
	var glance := smoothstep(.27,.68,camera.global_basis.z.y)
	if not _body_active or glance<=0.0:
		return Vector3.ZERO
	var chest_world := global_transform*_chest_pose
	var chest_local := chest_world.affine_inverse()
	var displacement := 0.0
	for sample: Vector3 in samples:
		displacement = maxf(displacement,(chest_local*sample).z+.35)
	return -chest_world.basis.z*(displacement*glance)

func set_arm_performance(index: int, camera: Camera3D, points: PackedVector3Array) -> void:
	if points.size()!=4:
		_hide_arm(index)
		return
	_arm_active[index] = true
	var into := global_transform.affine_inverse()*camera.global_transform
	var curve := PackedVector3Array()
	var guard := smoothstep(.50,.85,camera.global_basis.z.y) if _body_active else 0.0
	var chest_inverse := _chest_pose.affine_inverse()
	for i in ARM_SECTIONS:
		var t := float(i)/(ARM_SECTIONS-1)
		var q := 1.0-t
		var at := q*q*q*points[0]+3.0*q*q*t*points[1]+3.0*q*t*t*points[2]+t*t*t*points[3]
		var local_at := into*at
		# The sewn shoulder is inside the jacket; the hand owns the tip.
		# Guide only the intermediate rings along the outside of the vest.
		if guard>0.0 and i>0 and i<ARM_SECTIONS-1:
			var chest_at := chest_inverse*local_at
			var depth := (chest_at.z-.005)/.19
			var height_guard := smoothstep(-.24,-.19,chest_at.y)*(1.0-smoothstep(.20,.25,chest_at.y))
			if absf(depth)<1.0 and height_guard>0.0:
				var boundary := lerpf(.29,.26,t)*sqrt(1.0-depth*depth)
				var side := -1.0 if index==0 else 1.0
				chest_at.x += side*maxf(0.0,boundary-chest_at.x*side)*guard*height_guard
				local_at = _chest_pose*chest_at
		curve.append(local_at)
	# The exact rigid Marshal plates follow the live shoulder, elbow and wrist.
	# Preserve the old authored hand contacts rather than playing a generic aim clip.
	if _marshal_arms.size() == 4 and not _showcase_head:
		var upper := _marshal_arms[index*2]
		var lower := _marshal_arms[index*2+1]
		if is_instance_valid(upper) and is_instance_valid(lower):
			var elbow := curve[2].lerp(curve[3], .5)
			var shoulder := curve[0]
			var drape_guard := smoothstep(.19,.50,camera.global_basis.z.y) if _body_active else 0.0
			if drape_guard > 0.0 and is_instance_valid(_reflection_drape):
				var side := -1.0 if index==0 else 1.0
				var proximal := chest_inverse*shoulder
				var mid := chest_inverse*elbow
				# The intermediate sweep does not steer an imported rigid
				# plate. Seat its shoulder at the garment's outer edge
				# and let the elbow clear it before turning to the wrist.
				var seam_guard := drape_guard*smoothstep(-.36,-.18,proximal.z)
				proximal.x += side*maxf(0.0,.296-proximal.x*side)*seam_guard
				mid.x += side*maxf(0.0,.366-mid.x*side)*seam_guard
				mid.z = lerpf(mid.z,minf(mid.z,-.32),seam_guard)
				shoulder = _chest_pose*proximal
				elbow = _chest_pose*mid
			var facing := into.basis*Vector3.FORWARD
			Contacts.fit_part(upper, shoulder, elbow, facing)
			Contacts.fit_part(lower, elbow, curve[5], facing)
			for id in _arms[index]:
				_put(id,FOLDED)
			return
	for i in ARM_SECTIONS:
		var t := float(i)/(ARM_SECTIONS-1)
		var q := 1.0-t
		var authored := into.basis*(q*q*(points[1]-points[0])+2.0*q*t*(points[2]-points[1])+t*t*(points[3]-points[2]))
		var corrected := curve[mini(i+1,ARM_SECTIONS-1)]-curve[maxi(i-1,0)]
		var tangent := authored.normalized().lerp(corrected.normalized(),guard)
		if tangent.length_squared()<.00001:
			tangent = into.basis*Vector3.FORWARD
		# Orient each section to the corrected path, not the old path
		# through the body, to keep the fitted sleeve from twisting.
		var axis := -tangent.normalized()
		var right := into.basis.x.slide(axis).normalized()
		if right.length_squared()<.25:
			right = Vector3.UP.slide(axis).normalized()
		var up := axis.cross(right).normalized()
		_put(_arms[index][i],Transform3D(Basis(right,up,axis),curve[i]))

func _hide_arm(index: int) -> void:
	if _marshal_arms.size() == 4:
		for part in [_marshal_arms[index*2], _marshal_arms[index*2+1]]:
			if is_instance_valid(part):
				part.hide()
	if not _arm_active[index]:
		return
	_arm_active[index] = false
	for id in _arms[index]:
		_put(id,FOLDED)

func hide_for_action() -> void:
	if is_instance_valid(_hip_prop):
		_hip_prop.hide()
	if is_instance_valid(_reflection_head):
		_reflection_head.hide()
	if is_instance_valid(_reflection_drape):
		_reflection_drape.hide()
	if is_instance_valid(_marshal):
		_marshal.hide()
	if is_instance_valid(_marshal_torso):
		_marshal_torso.hide()
	if _body_active:
		if is_instance_valid(_marshal):
			_marshal.call("reset_locomotion")
		_put(_hips,FOLDED)
		_put(_chest,FOLDED)
		_put(_head_bone,FOLDED)
		for limb: Dictionary in _limb_roots:
			for key in ["t","s","f","k"]:
				_put(limb[key],FOLDED)
	_body_active = false
	_stride_strength = 0.0
	if is_instance_valid(_rider_mesh):
		_rider_mesh.visible = _external_active

func pose(root_pose: Transform3D, velocity: Vector3, phase: float, grounded: bool,
		crouched: bool, sliding: bool, sprinting: bool, delta: float) -> void:
	if not _body_active:
		_duck = float(crouched)
		_slide = float(sliding)
		_air = float(not grounded)
		_run = float(sprinting)
		_pose_grounded = grounded
		_drop_speed = 0.0
		_impact_age = .36
		_direction = Vector2.ZERO
	_body_active = true
	_rider_mesh.show()
	global_transform = root_pose
	var dt := clampf(delta,0.0,.1)
	var blend := 1.0-exp(-dt*15.0)
	_duck = lerpf(_duck,float(crouched),blend)
	_slide = lerpf(_slide,float(sliding),blend)
	var pace := Vector2(velocity.x,velocity.z).length()
	var moving := smoothstep(.3,4.0,pace) if grounded and not sliding else 0.0
	_stride_strength = lerpf(_stride_strength,moving,blend)
	_run = lerpf(_run,float(sprinting and grounded and not sliding),1.0-exp(-dt*9.0))
	_air = lerpf(_air,float(not grounded),1.0-exp(-dt*(13.0 if grounded else 9.0)))
	if not grounded:
		_drop_speed = maxf(_drop_speed,-velocity.y)
	elif not _pose_grounded:
		_impact_strength = smoothstep(1.35,13.0,_drop_speed)
		_impact_age = 0.0
		_drop_speed = 0.0
	_pose_grounded = grounded
	_impact_age = minf(.36,_impact_age+dt)
	var impact := _impact_strength*smoothstep(0.0,.047,_impact_age)*(1.0-smoothstep(.055,.29,_impact_age))*(1.0-_slide)
	var target_direction := Vector2(velocity.x,-velocity.z)/maxf(pace,.35)
	_direction = _direction.lerp(target_direction,1.0-exp(-dt*13.0))
	var lateral := _direction.x
	var advance := _direction.y
	var sway := sin(phase)*_stride_strength
	var bounce := (1.0-cos(2.0*phase))*.5*_stride_strength*(1.0-_slide)*(1.0-_air)
	var height := lerpf(.925,.495,_duck)-.066*_slide-.052*impact+.014*bounce
	var depth := .143+.075*_slide+.022*_run
	_breath_clock = fmod(_breath_clock+dt*.29,1.0)
	var breath := sin(TAU*_breath_clock)*.007*(1.0-_stride_strength)*(1.0-_slide)
	_pelvis_pose = Transform3D(Basis.from_euler(Vector3(.06*impact,-.034*sway,.07*sway-.036*lateral*_stride_strength)),Vector3(.019*sway,height,depth))
	var chest_pitch := .33*_duck+.35*_slide+.085*_run+.11*impact-.048*_air+breath*.6
	var chest_turn := Basis.from_euler(Vector3(chest_pitch,.037*sway,.025*lateral*_stride_strength-.035*sway))
	_chest_pose = Transform3D(chest_turn,_pelvis_pose.origin+Vector3(0,.072+breath,.032-.11*_slide))
	_put(_hips,_pelvis_pose)
	_put(_chest,_chest_pose)
	_hip_prop.transform = _pelvis_pose*Transform3D(Basis.IDENTITY,HipProp.BELT_OFFSET)
	_hip_prop.show()
	var helmet_pose := _chest_pose*Transform3D(Basis.IDENTITY,Vector3(0,.363,.028))
	if is_instance_valid(_reflection_head):
		_reflection_head.transform=helmet_pose
		_reflection_head.visible=not _showcase_head
	if is_instance_valid(_reflection_drape):
		_reflection_drape.transform=_chest_pose
		_reflection_drape.visible=not _showcase_head
	if _showcase_head:
		_put(_head_bone,helmet_pose)
	for index in _limb_roots.size():
		var data := _limb_roots[index]
		var side: float = float(data.side)
		var cycle := phase+(0.0 if side<0.0 else PI)
		var sweep := cos(cycle)*_stride_strength
		var lift := maxf(0.0,sin(cycle))*_stride_strength
		var step := lerpf(.24,.34,_run)*(1.0-.40*_duck)
		var hip := _pelvis_pose*Vector3(side*.111,-.043,.015)
		var heel := Vector3(side*(.145+.050*_slide)+lateral*sweep*step*.47,
			.012+lift*(.094-.046*_duck),-.151+side*.018-advance*sweep*step-.46*_slide)
		# One heel skims out in front; the trailing boot gathers under the
		# bent knee. This also keeps the unimported fallback asymmetrical.
		heel += Vector3(0.0,.028 if side<0.0 else .052,-.105 if side<0.0 else .475)*_slide
		var rise := smoothstep(-3.0,3.0,velocity.y)
		var tuck := Vector3(side*.028,.082+.056*rise+.025*side,-.04-.085*rise+.09*side)
		heel += tuck*_air
		var ankle := heel+Vector3.UP*.076
		var knee := hip.lerp(heel+Vector3.UP*.08,.50)+Vector3(side*.027,.016,-.045-.17*_duck-.045*_slide)
		_put(data.t,_frame(hip,knee,_joint_sizes[index].x))
		_put(data.s,_frame(knee,ankle,_joint_sizes[index].y))
		_put(data.k,Transform3D(Basis.from_euler(Vector3(.08+.47*_duck,side*.10,side*.07)),knee))
		_put(data.f,Transform3D(Basis.from_euler(Vector3(-lift*.46+.15*_slide,side*.12+lateral*.22*_stride_strength,0.0)),heel))

	# Retain the procedural anchors and hands, replacing only visible legs
	# and body surfaces with the imported rig when it is available.
	if is_instance_valid(_marshal) and not _showcase_head:
		_marshal.show()
		_marshal.call("locomotion",velocity,grounded,crouched,sliding,sprinting,delta)
		if is_instance_valid(_marshal_torso):
			# Fit armor between the same hip and shoulder anchors as the
			# fallback rig. A bounding-box offset keeps the actual mesh
			# aligned even if the import origin varies between revisions.
			var bounds := _marshal_torso.get_aabb()
			var fitted := Vector3(.43/maxf(.01,bounds.size.x),.40/maxf(.01,bounds.size.y),.25/maxf(.01,bounds.size.z))
			var pose_basis := _chest_pose.basis.scaled_local(fitted)
			var target := _chest_pose*Vector3(0,.095,.004)
			_marshal_torso.transform=Transform3D(pose_basis,target-pose_basis*bounds.get_center())
			_marshal_torso.show()
			_put(_hips,FOLDED)
			_put(_chest,FOLDED)
		else:
			# No imported chest segment: retain the skinned garment rather
			# than hiding the player's torso along with the procedural legs.
			_put(_hips,_pelvis_pose)
			_put(_chest,_chest_pose)
		_put(_head_bone,FOLDED)
		for limb: Dictionary in _limb_roots:
			for key in ["t","s","f","k"]:
				_put(limb[key],FOLDED)

func update_hip_sidearm(seated: bool, arrival: float) -> void:
	if is_instance_valid(_hip_prop):
		_hip_prop.set_seated(seated,arrival)

func hip_draw_reference() -> Vector3:
	return _hip_prop.reference_point() if _body_active and is_instance_valid(_hip_prop) else Vector3.INF

func shoulder_anchor(side: float) -> Vector3:
	return to_global(_chest_pose*Vector3(side*.166,.186,.013)) if _body_active else Vector3.INF

func _frame(at: Vector3, toward: Vector3,rest_length:=0.0) -> Transform3D:
	var swing := toward-at
	var axis := swing.normalized()
	var right := Vector3.RIGHT.slide(axis).normalized()
	var span := swing.length()/rest_length if rest_length>0.0 else 1.0
	return Transform3D(Basis(right,axis*span,right.cross(axis)),at)

func _mat(color: Color, metal: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal
	material.roughness = roughness
	return material
