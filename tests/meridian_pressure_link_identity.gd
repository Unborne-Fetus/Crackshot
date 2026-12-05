extends SceneTree

const Arena := preload("res://scripts/arena.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT PRESSURE LINKS FAIL: ",reason)

func _run() -> void:
	var a := Arena.new()
	root.add_child(a)
	a.build()
	var origin := a._deck_origin
	var groups := {"TUTORIAL":Vector3.RIGHT,"RANGES":Vector3.LEFT,"STEALTH":Vector3.BACK}
	var there: Array[Label3D] = []
	var back: Array[Label3D] = []
	for n: Node in a.find_children("PressureLink*","Label3D",true,false):
		var label := n as Label3D
		if String(label.name).begins_with("PressureLinkDestination"):
			there.append(label)
		elif String(label.name).begins_with("PressureLinkAtrium"):
			back.append(label)
	check(there.size()==3 and back.size()==3,"one correctly directed label pair on each of three branches")
	var base_signs := 0
	for n: Node in a.open_world.base.find_children("*","Label3D",true,false):
		var sign_ := n as Label3D
		if sign_.text in ["EAST  /  TUTORIAL","WEST  /  SHOOTING RANGES","SOUTH  /  STEALTH TRAINING"]:
			base_signs += 1
			check(not sign_.double_sided,"Atrium signs never render backward from the training side")
	check(base_signs==3,"original Atrium-facing branch signs remain")

	for label: Label3D in there:
		var travel := Vector3.ZERO
		for group: String in groups:
			if label.text.contains(group):
				travel = groups[group]
		var matched := false
		for return_label: Label3D in back:
			var separation := return_label.global_position-label.global_position
			if separation.dot(travel) < .353 or separation.length() > .37:
				continue
			matched = true
			check(return_label.text=="MERIDIAN / ATRIUM" and return_label.global_basis.z.dot(travel)>.99
				and label.global_basis.z.dot(travel)<-.99 and not label.double_sided and not return_label.double_sided,
				"separate legible faces on the two physical sides of each shared fascia")
		check(matched,"a mounting fascia has one destination and return")
	var expected := [origin+Vector3(31.67,6.298,0),origin+Vector3(-31.67,6.298,0),origin+Vector3(0,6.228,25.12)]
	var batches := 0
	var lens := a.get_node("Shell_lum") as MultiMeshInstance3D
	for n: Node in a.get_children():
		batches += int(n is MultiMeshInstance3D)
	check(batches==23,"existing shell material draw batches only")
	if DisplayServer.get_name()!="headless":
		for destination: Vector3 in expected:
			var aligned := 0
			for i: int in lens.multimesh.instance_count:
				var t := lens.multimesh.get_instance_transform(i)
				var dp := (t.origin-destination).abs()
				if dp.y<.005 and absf(dp.x+dp.z-1.28)<.002 and t.basis.z.length()>=10.59:
					aligned += 1
			check(aligned==2,"each branch has paired continuous ceiling channels")
	# The visual update does not add a collision body to those passages.
	await physics_frame
	await physics_frame
	for offset: Vector3 in [Vector3(30.1,.1,0),Vector3(-30.1,.1,0),Vector3(0,.1,23.0)]:
		var pos := origin+offset
		var floor_ray := PhysicsRayQueryParameters3D.create(pos,pos-Vector3.UP*.4,1)
		var hit := a.get_world_3d().direct_space_state.intersect_ray(floor_ray)
		check(not hit.is_empty() and hit.normal.dot(Vector3.UP)>.99, "physical floor unchanged in the branch")
	a.free()
	if failures==0:
		print("CRACKSHOT PRESSURE LINKS PASS: shared fascia, separate directional plaques, original draw count and floors")
	quit(int(failures>0))
