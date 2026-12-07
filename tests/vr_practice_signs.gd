extends SceneTree

const Practice := preload("res://scripts/vr_onboarding.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var room := Practice.new()
	root.add_child(room)
	room.build()
	var count := 0
	var ok := true
	var widest_gate := 0.0
	for node in room.get_children():
		if node is MeshInstance3D and node.name == &"TopGate":
			widest_gate = node.mesh.get_aabb().size.x
	for node in room.get_children():
		if node is Label3D:
			count += 1
			ok = _fits(room,node,widest_gate) and ok
	var guide: Label3D = room.guide
	room.update_progress(room.to_global(Vector3(0,0,-2)),false,false)
	ok = guide.text=="JUMP OVER THE RAISED BLOCK" and _fits(room,guide,widest_gate) and ok
	var long_scale := guide.pixel_size
	room.update_progress(room.to_global(Vector3(0,0,-2)),false,true)
	ok = guide.text=="USE JUMP" and guide.pixel_size>=long_scale and _fits(room,guide,widest_gate) and ok
	ok = room.update_progress(room.to_global(Vector3(0,.65,-6)),true,true)==false and ok
	ok = room.update_progress(room.to_global(Vector3(0,0,-15)),false,true) and ok
	ok = ok and count==5
	print("CRACKSHOT VR PRACTICE SIGN %s: %d caption panels, both input hints, practice exits only after jumping" % ["PASS" if ok else "FAIL",count])
	quit(0 if ok else 1)

func _fits(room: Node3D, label: Label3D, gate: float) -> bool:
	var path: NodePath = label.get_meta(&"sign_panel",NodePath())
	var panel := room.get_node_or_null(path) as MeshInstance3D if not path.is_empty() else null
	var extent := SignFit.dimensions(label)
	if not is_instance_valid(panel):
		printerr("Unbacked VR caption: '%s' measured %s vs %.3f m gate" % [label.text,extent,gate])
		return false
	var bounds := panel.transform*panel.mesh.get_aabb()
	var half := extent*.5
	var fits := bounds.size.x<=gate+.001 and label.position.x-half.x>=bounds.position.x+.10 and label.position.x+half.x<=bounds.end.x-.10 and 		label.position.y-half.y>=bounds.position.y+.04 and label.position.y+half.y<=bounds.end.y-.04 and 		label.position.z>bounds.end.z and label.pixel_size>=.006 and not label.no_depth_test
	if not fits:
		printerr("VR caption '%s' extent %s outside panel %s" % [label.text,extent,bounds])
	return fits
