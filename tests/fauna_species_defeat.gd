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

func _ordinary_pose_samples(actor: Node3D) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	if is_instance_valid(actor._skeleton):
		for i in actor._skeleton.get_bone_count():
			var q: Quaternion = actor._skeleton.get_bone_pose_rotation(i)
			result.append_array(PackedFloat32Array([q.x,q.y,q.z,q.w]))
	else:
		for limb in actor._limbs:
			var q: Quaternion = limb.quaternion
			result.append_array(PackedFloat32Array([q.x,q.y,q.z,q.w]))
	return result

func _step_angle(before: PackedFloat32Array,after: PackedFloat32Array) -> float:
	var peak := 0.0
	for i in range(0,before.size(),4):
		var a := Quaternion(before[i],before[i+1],before[i+2],before[i+3])
		var b := Quaternion(after[i],after[i+1],after[i+2],after[i+3])
		peak=maxf(peak,2.0*acos(clampf(absf(a.dot(b)),0.0,1.0)))
	return peak

# Deliberately measure every actual drawable vertex. The implementation
# uses a bounded support witness set, so this test can detect missed toes
# or membrane tips rather than simply validating its own sample points.
func _lowest_drawable(actor: Node3D,normal:=Vector3.UP,world:=false) -> float:
	var lowest := INF
	var skin: Array[Transform3D] = []
	var sk: Skeleton3D = actor._skeleton
	if is_instance_valid(sk):
		for i in sk.get_bone_count():
			skin.append(sk.get_bone_global_pose(i)*sk.get_bone_global_rest(i).affine_inverse())
	for mesh in actor._rig.get_children():
		if not mesh is MeshInstance3D: continue
		var arrays: Array = mesh.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = [] if mesh.skin==null else arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = [] if mesh.skin==null else arrays[Mesh.ARRAY_WEIGHTS]
		var pose: Transform3D = mesh.global_transform if world else actor._rig.transform*mesh.transform
		for i in vertices.size():
			var p := vertices[i]
			if not bones.is_empty():
				p = (skin[bones[4*i]]*p).lerp(skin[bones[4*i+1]]*p,weights[4*i+1])
			lowest=minf(lowest,(pose*p).dot(normal))
	return lowest

func _check_ordinary_defeat() -> void:
	var waveform := {}
	var max_step := 0.0
	var deepest := 0.0
	var parts := 0
	for kind in range(20):
		if kind in [Fauna.CINDER_KESTREL,Fauna.RUST_DREDGER]: continue
		var actor := Fauna.new()
		actor.configure(kind,Vector3.ZERO,null)
		root.add_child(actor)
		actor.set_physics_process(false)
		for i in 60:
			actor._update_rig(1./60.,3.6 if i>15 else 0.)
		var body_start: Transform3D = actor._rig.transform
		var sampled := _ordinary_pose_samples(actor)
		var live := sampled.duplicate()
		var old_depth := _lowest_drawable(actor)
		actor.take_damage(actor.max_health+1.0)
		actor._defeat_tween.pause()
		_check(actor._rig.transform.is_equal_approx(body_start) and _step_angle(sampled,_ordinary_pose_samples(actor))<.002,
			"begin from exactly the current moving pose: "+actor.species_name)
		var last := body_start
		var distance := 0.0
		for frame in 26:
			actor._defeat_tween.custom_step(1./62.)
			var pose: Transform3D = actor._rig.transform
			var now := _ordinary_pose_samples(actor)
			var movement := pose.origin.distance_to(last.origin)
			var fluctuation := _step_angle(sampled,now)
			max_step=maxf(max_step,fluctuation)
			distance=maxf(distance,pose.origin.distance_to(body_start.origin))
			_check(movement<.065 and fluctuation<.26 and pose.is_finite(),
				"bounded smooth local pose at 62 FPS: "+actor.species_name)
			if frame in [7,13,19,25]:
				var new_depth := _lowest_drawable(actor)
				deepest = minf(deepest,new_depth)
				_check(new_depth>minf(-.066,old_depth-.022),
					"actual skinned silhouette remains on the support grade: "+actor.species_name)
			_check(actor.position.is_zero_approx() and not actor.enabled
				and actor.collision_layer==0 and actor.collision_mask==0,
				"animation cannot move or reactivate the body: "+actor.species_name)
			last=pose
			sampled=now
		parts+=sampled.size()/4
		_check(_step_angle(live,sampled)>.10 and distance>.055 and distance<.60 and actor.visible,
			"appendages and local body contribute before the original hold: "+actor.species_name)
		var offset: Vector3 = last.origin-body_start.origin
		var end: Vector3 = last.basis.get_euler()-body_start.basis.get_euler()
		waveform[Vector3i(roundi(absf(offset.y)*24),roundi(absf(end.z)*23),roundi(absf(offset.z)*24))]=true
		actor._defeat_tween.custom_step(Fauna.DOWNED_VISUAL_HOLD_SECONDS-.03)
		_check(actor.visible and actor._rig.transform.is_equal_approx(last),"keep the held pose through the longer visual hold: "+actor.species_name)
		actor._defeat_tween.custom_step(.06)
		_check(not actor.visible,"hide at the new visual deadline: "+actor.species_name)
		actor.free()
	print("WILDLIFE ORDINARY DEFEAT: 18 species, ",waveform.size()," distinct silhouette settles, ",parts,
		" bone/appendage tracks, max angular step rad ",max_step,"; lowest drawable m ",deepest)
	_check(waveform.size()>=6,"there is no universal pose shared across the gait classes")

# The two custom rigs previously skipped terrain support entirely.
# Ground the real fixtures with their normal physics, then measure the
# rendered mesh vertices against flat and inclined collision planes.
func _check_special_grade(kind:int, angles:Vector3) -> void:
	var grade:=StaticBody3D.new()
	grade.basis=Basis.from_euler(angles)
	grade.position=-grade.basis.y*.20
	var plane:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(16,.40,16)
	plane.shape=shape
	grade.add_child(plane)
	root.add_child(grade)
	var actor:=Fauna.new()
	actor.configure(kind,Vector3(0,.65,0),null)
	root.add_child(actor)
	actor._roam_at=999.0
	actor._roam_target=actor.home
	for frame in 54:
		await physics_frame
	var normal:=actor.get_floor_normal()
	_check(actor.is_on_floor() and normal.dot(grade.basis.y)>.98,"special defeat fixture has real terrain footing")
	actor.set_physics_process(false)
	actor.set_process(false)
	for frame in 48:
		actor._update_rig(1./60.,3.6 if frame>=18 else 0.)
	var start:=actor._rig.transform
	var position_:=actor.position
	var live_depth:=_lowest_drawable(actor,normal,true)
	actor.take_damage(actor.max_health+1.)
	actor._defeat_tween.pause()
	_check(actor._rig.transform.is_equal_approx(start),"grounded custom pose preserves its live entry")
	var previous:=start.origin
	var peak:=0.0
	var worst:=INF
	for frame in 26:
		actor._defeat_tween.custom_step(1./62.)
		worst=minf(worst,_lowest_drawable(actor,normal,true))
		peak=maxf(peak,previous.distance_to(actor._rig.position))
		previous=actor._rig.position
	var final_depth:=_lowest_drawable(actor,normal,true)
	print("WILDLIFE CUSTOM GRADE: ",actor.species_name," ",angles," live ",live_depth,
		" worst ",worst," final ",final_depth," step ",peak)
	_check(final_depth>-.060 and final_depth<.075,"custom settled silhouette fits the actual floor")
	_check(worst>=minf(live_depth-.018,-.085) and peak<.055,"support settles without deepening contact or a one-frame hop")
	_check(actor.position==position_ and actor.collision_layer==0 and actor.collision_mask==0,"grade support leaves the body fixed and non-solid")
	actor.queue_free()
	grade.queue_free()
	await physics_frame
	await physics_frame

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
			unit._defeat_tween.custom_step(Fauna.DOWNED_VISUAL_HOLD_SECONDS-.04)
			_check(unit.visible,"longer post-settle visibility without collision")
			unit._defeat_tween.custom_step(.06)
			_check(not unit.visible,"hide when the longer hold ends")
			unit.free()
	_check_ordinary_defeat()
	for kind: int in [Fauna.CINDER_KESTREL,Fauna.RUST_DREDGER]:
		for angles: Vector3 in [Vector3.ZERO,Vector3(.25,0,0),Vector3(0,0,.35),Vector3(0,0,-.35)]:
			await _check_special_grade(kind,angles)
	if failures==0:
		print("CRACKSHOT FAUNA DEFEAT PASS: ordinary wildlife and existing Kestrel/Dredger variations, unchanged collision, extended downed visibility")
	quit(1 if failures else 0)
