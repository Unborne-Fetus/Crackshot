extends SceneTree
const Boss:=preload("res://scripts/commander.gd")
const Remnant:=preload("res://scripts/enemy.gd")
var errors:=0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok:bool,note:String) -> void:
	if not ok:
		errors+=1
		printerr("CRACKSHOT JUSTICAR SHELL FAIL: ",note)

func _mesh_bounds(part:Node3D,space:Node3D) -> AABB:
	var first:=true
	var bounds:=AABB()
	for mesh:MeshInstance3D in part.find_children("*","MeshInstance3D",true,false):
		if not mesh.is_visible_in_tree():
			continue
		var box:=space.global_transform.affine_inverse()*mesh.global_transform*mesh.get_aabb()
		bounds=box if first else bounds.merge(box)
		first=false
	return bounds

func _run() -> void:
	var boss:=Boss.new()
	boss.configure_commander(Boss.GHOSTLIGHT_PROFILE)
	boss.commander_title+=" / RELAY GUARD"
	root.add_child(boss)
	boss.set_arena_combat(0,Vector3.ZERO)
	boss.set_physics_process(false)
	var regular:=Remnant.new()
	regular.exterior_creature=true
	regular.max_health=153
	regular.remnant_archetype=2
	root.add_child(regular)
	regular.set_physics_process(false)
	var control:=Boss.new()
	control.configure_commander(Boss.GHOSTLIGHT_PROFILE)
	root.add_child(control)
	control.set_physics_process(false)
	await physics_frame
	var frame:=boss.find_child("JusticarReliquaryFrame",true,false) as Node3D
	var mask:=boss.find_child("JusticarMonolithicMask",true,false) as Node3D
	_check(frame!=null and mask!=null and frame.get_parent()==boss._finisher_torso and mask.get_parent()==boss._head,
		"new relic armor is carried by the real torso and head pose anchors")
	if frame==null or mask==null:
		quit(1)
		return
	_check(regular.find_child("JusticarReliquaryFrame",true,false)==null and control.find_child("JusticarReliquaryFrame",true,false)==null,
		"ordinary Remnants and unrelated boss uses keep their intentional art")
	_check(boss.find_child("BuriedMask",true,false)==null or not (boss.find_child("BuriedMask",true,false) as Node3D).visible,
		"the former common enemy mask is not drawn beneath the fitted replacement")
	var comparison:=_mesh_bounds(regular._finisher_torso,regular._visual_root)
	var designed:=_mesh_bounds(frame,boss._visual_root)
	_check(designed.size.x>comparison.size.x*.95 and designed.size.x>1.10 and designed.size.z>.45,
		"broad architectural frame remains large independent of boss scale and palette: authored %s / ordinary %s"%[designed.size,comparison.size])
	var circles:Array[MeshInstance3D]=[]
	for key:String in ["JusticarShoulderAureoleL","JusticarShoulderAureoleR"]:
		var bearing:=frame.get_node_or_null(key) as Node3D
		var ring:=bearing.get_node_or_null("WheelRace/OpenShoulderRace") as MeshInstance3D if bearing!=null else null
		_check(ring!=null and ring.mesh is TorusMesh and (ring.mesh as TorusMesh).inner_radius>.12,
			"actual open wheel geometry gives each shoulder a view-dependent aperture")
		if ring!=null:
			circles.append(ring)
	for pivot:Node3D in [boss.leg_left,boss.leg_right]:
		var skirt:=pivot.get_node_or_null("JusticarSuspendedKeel") as Node3D
		_check(skirt!=null and _mesh_bounds(skirt,pivot).size.y>.51,
			"the distinctive lower skirt blades replace the common pointed carapace on both animated pivots")
	_check(frame.find_children("*","CollisionObject3D",true,false).is_empty() and mask.find_children("*","CollisionObject3D",true,false).is_empty(),
		"new silhouette artwork adds no collision or damage volumes")
	for shape_name:String in ["PosedHeadCollision","PosedArmCollision0","PosedArmCollision1"]:
		var shape:=boss.get_node(shape_name) as CollisionShape3D
		var old:=control.get_node(shape_name) as CollisionShape3D
		_check(shape.shape.get_debug_mesh().get_aabb().is_equal_approx(old.shape.get_debug_mesh().get_aabb()),
			"existing posed collision dimensions are identical to the equivalent original boss")
	boss._arena_exposed=2.0
	boss._sync_ghostlight_ward(.22)
	_check(not boss._ghostlight_shield.visible and frame.is_visible_in_tree() and mask.is_visible_in_tree(),
		"opaque core and silhouette remain distinct when attackable with the ward hidden")
	var before:=mask.global_transform
	boss._head.rotate_y(.24)
	_check(not mask.global_transform.is_equal_approx(before) and _mesh_bounds(mask,boss._head).size.x>.30,
		"new closed mask follows ordinary articulated head posing")
	for ring:MeshInstance3D in circles:
		_check(ring.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and ring.is_visible_in_tree(),
			"both negative-space wheels are real visible meshes")
	if errors==0:
		print("CRACKSHOT JUSTICAR SHELL PASS: shield-independent relic silhouette, two open wheels, articulated mask and identical real hit volumes")
	quit(int(errors>0))
