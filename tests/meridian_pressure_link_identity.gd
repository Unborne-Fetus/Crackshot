extends SceneTree

const Arena := preload("res://scripts/arena.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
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
	# Match the exact physical placements; identical headings elsewhere are separate signs.
	var bounded := {"LOADOUT SERVICE":Vector2(5.4,.55),"SURVEY OPERATIONS":Vector2(5.4,.55),"PRESSURE HALL":Vector2(10.5,1.05),"TUTORIAL":Vector2(10.9,.72),"SENTRY FOUNDRY":Vector2(17.0,1.8)}
	var found := {}
	for room: Node3D in [a.hall_room,a.tutorial_room,a.foundry_room]:
		for n: Node in room.find_children("*","Label3D",true,false):
			var label := n as Label3D
			if not bounded.has(label.text):
				continue
			var expected_area: Vector2 = bounded[label.text]
			var actual_area: Vector2 = label.get_meta(&"sign_safe_area",Vector2.ZERO)
			if not actual_area.is_equal_approx(expected_area):
				continue
			var measured := SignFit.dimensions(label)
			check(measured.x<=actual_area.x+.001 and measured.y<=actual_area.y+.001,"physical panel fits outlined text: "+label.text)
			found[label.text]=true
	check(found.size()==bounded.size(),"all five specified interior signs have fitted panel margins")
	var origin := a._deck_origin
	var back: Array[Label3D] = []
	for n: Node in a.find_children("PressureLink*","Label3D",true,false):
		var label := n as Label3D
		check(String(label.name).begins_with("PressureLinkAtrium"),
			"the connector does not repeat the Atrium-facing destination text")
		if String(label.name).begins_with("PressureLinkAtrium"):
			back.append(label)
	var port := a.open_world.base.get_node_or_null("MeridianLayoutLinks/PortTrainingAtriumReturn") as Label3D
	check(back.size()==2 and port!=null and port.text=="ATRIUM" and not port.double_sided,
		"one return sign per training branch, including the relocated port link")
	# The later signage simplification intentionally removed redundant
	# compass directions. Verify exactly one of each short destination.
	var base_signs := {"TUTORIAL":0,"TRAINING":0,"STEALTH":0}
	for n: Node in a.open_world.base.find_children("*","Label3D",true,false):
		var sign_ := n as Label3D
		if base_signs.has(sign_.text):
			base_signs[sign_.text]+=1
			check(not sign_.double_sided,"Atrium signs never render backward from the room side")
	for destination: String in base_signs:
		check(base_signs[destination]==1,"exactly one Atrium-facing sign for "+destination)

	for label: Label3D in back:
		var offset: Vector3 = label.global_position-origin
		var travel := Vector3(0,0,signf(offset.z)) if absf(offset.x)<.5 else Vector3(signf(offset.x),0,0)
		check(label.text=="ATRIUM" and label.global_basis.z.dot(travel)>.99
			and not label.double_sided,"return sign is legible on the room face of the mounting fascia")
	var foundation := a.hall_room.get_node("Foundation").get_child(1) as MeshInstance3D
	check(foundation.material_override==a.open_world.base.side_portal_tread_material(),
		"Pressure Hall shares the same walking finish as the adjoining inset walkway")
	var expected := [origin+Vector3(31.67,6.298,0),origin+Vector3(0,6.228,25.12)]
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
	for offset: Vector3 in [Vector3(30.1,.1,0),Vector3(28.0,.1,Arena.PORT_TRAINING_DEPTH),Vector3(0,.1,23.0)]:
		var pos := origin+offset
		var floor_ray := PhysicsRayQueryParameters3D.create(pos,pos-Vector3.UP*.4,1)
		var hit := a.get_world_3d().direct_space_state.intersect_ray(floor_ray)
		check(not hit.is_empty() and hit.normal.dot(Vector3.UP)>.99, "physical floor unchanged in the branch")
	a.free()
	if failures==0:
		print("CRACKSHOT PRESSURE LINKS PASS: shared fascia, no duplicate signage, original draw count and floors")
	quit(int(failures>0))
