extends SceneTree

const Arsenal := preload("res://scripts/arsenal.gd")
const Models := preload("res://scripts/arsenal_models.gd")
const Inspect := preload("res://scripts/weapon_inspect.gd")
const Player := preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT SHOTGUN INSPECTION FAIL: ", label)

func _mesh_occludes(node: Node3D, start: Vector3, end: Vector3) -> bool:
	if not node.is_visible_in_tree():
		return false
	if node is MeshInstance3D and node.mesh!=null:
		var faces: PackedVector3Array = node.mesh.get_faces()
		var local_start := node.to_local(start)
		var local_end := node.to_local(end)
		for i in range(0,faces.size(),3):
			if Geometry3D.segment_intersects_triangle(local_start,local_end,faces[i],faces[i+1],faces[i+2])!=null:
				return true
	for child in node.get_children():
		if child is Node3D and _mesh_occludes(child,start,end):
			return true
	return false

func _check_opening(chassis: Node3D, loupe: Node3D, round: Node3D, camera: Camera3D) -> void:
	var eye := camera.global_position
	var target := round.global_position
	var sight := eye.direction_to(target)
	_check(sight.dot(-loupe.global_basis.z)>.999 and Geometry3D.get_closest_point_to_segment(
		loupe.global_position,eye,target).distance_to(loupe.global_position)<.002,
		"eye ray passes directly through the lens into the chamber")
	var from := chassis.to_local(eye)
	var inside := chassis.to_local(target)
	var entry := from.lerp(inside,(Models.INSPECT_PORT_X-from.x)/(inside.x-from.x))
	_check(inside.distance_to(Models.INSPECT_CHAMBER)<.001 and from.x<Models.INSPECT_PORT_X
		and absf(entry.y-inside.y)<Models.INSPECT_PORT_HALF.x
		and absf(entry.z-inside.z)<Models.INSPECT_PORT_HALF.y,
		"inspection shell sits behind the receiver opening, not in front of the gun")
	_check(not _mesh_occludes(chassis,eye,target),"the receiver mesh does not block the chamber sightline")
	var viewport_pixel := camera.unproject_position(target)
	_check(camera.get_viewport().get_visible_rect().has_point(viewport_pixel),"chamber opening stays inside the rendered frame")

func _run() -> void:
	var actor := Player.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	var guns := Arsenal.new()
	root.add_child(guns)
	guns.setup(actor,actor.camera)
	guns.set_process(false)
	guns.set_physics_process(false)
	var rig: Dictionary = guns._viewmodel_rigs[0]
	var round: Node3D = rig.inspect_round
	var loupe: Node3D = rig.inspect_lens
	var start := actor.camera.global_transform
	var ammo := guns.magazines.duplicate()
	var cases := {}
	var shell_kinds := {}
	guns._inspect_rng.seed = 4513
	for i in 9:
		_check(guns.inspect_weapon(),"ordinary shotgun can raise the cracked loupe")
		guns._process(Inspect.duration(0,false)*[.30,.43,.57,.70][i%4])
		_check(round.visible and loupe.visible and round != rig.feed
			and round.name == &"InspectDisplayLiveRound","hands reveal an independent live-round prop and loupe")
		_check(guns.magazines==ammo and actor.camera.global_transform.is_equal_approx(start),
			"cosmetic ammunition neither changes the chamber nor steers the real aim")
		_check(is_equal_approx(guns._held_art.scale.x,Arsenal.HELD_ART_WIDTH) and round.scale.is_equal_approx(Vector3.ONE*.82),
			"the scaled-down inspection sample is staged with the full widened held art")
		_check_opening(rig.chassis,loupe,round,actor.camera)
		_check(rig.inspect_cover.position.z<-.14,"cosmetic cover visibly slides away from the chamber")
		cases[guns._inspect_shell_mark] = true
		var kind: StringName=round.get_meta(&"inspect_shell_kind")
		var ink: Color=rig.inspect_case.albedo_color
		_check((kind==&"blank" and ink.b>ink.r+.25) or (kind==&"live" and ink.r>ink.b+.25),
			"every blue display case is a blank; every red display case is live")
		shell_kinds[kind]=true
		guns._process(1.3)
		_check(not loupe.visible and not round.visible and is_zero_approx(rig.inspect_cover.position.z)
			and rig.chassis.transform.is_equal_approx(Transform3D.IDENTITY),
			"putting the loupe away restores the exact grip")
	_check(cases.size()>1 and shell_kinds.has(&"blank") and shell_kinds.has(&"live"),"successive inspections show both shell categories")
	_check(guns.inspect_weapon(),"another inspection can start before interruption")
	guns._process(.50)
	guns.input_suspended = true
	guns._process(.016)
	_check(not guns.is_inspecting() and not loupe.visible and not round.visible,
		"pause cancels inspection and removes both props")
	if failures==0:
		print("CRACKSHOT SHOTGUN INSPECTION PASS: cracked loupe, live-round variation, aim and ammo unchanged")
	quit(int(failures>0))
