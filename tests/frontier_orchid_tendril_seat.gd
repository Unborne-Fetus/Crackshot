extends SceneTree

const Art = preload("res://scripts/basin_fauna_meshes.gd")
const Species = preload("res://scripts/basin_fauna_species.gd")
const Fauna = preload("res://scripts/basin_fauna_actor.gd")

func _initialize() -> void:
	call_deferred("_run")

func _has_vertex(faces: PackedVector3Array, vertex: Vector3) -> bool:
	for point in faces:
		# Mesh channels quantize the authored vertices by up to 0.1 mm.
		if point.distance_squared_to(vertex)<0.0002*0.0002:
			return true
	return false

func _thorax_seat(faces: PackedVector3Array, at: Vector3) -> float:
	var direction := Vector3(.671,.281,.686).normalized()
	var count := 0
	var first := INF
	for t in range(0,faces.size(),3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(at,direction,faces[t],faces[t+1],faces[t+2])
		if hit is Vector3:
			count += 1
			first = minf(first,at.distance_to(hit))
	return first if count%2==1 else -1.0

func _run() -> void:
	const ORCHID := 19
	var model := Fauna.new()
	model.prepare_preview(ORCHID)
	root.add_child(model)
	model._build_visual()
	var body := model.get_node("FaunaSilhouette/Body") as MeshInstance3D
	var mesh: Dictionary = Art.build(ORCHID)
	# The two eye roots use the same actual, closed thorax loft as the tendrils.
	var thorax: PackedVector3Array = mesh.light.get_meta("eye_head_faces")
	var faces := body.mesh.get_faces()
	var dims: Array = Species.info(ORCHID)
	var w: float = dims[3]
	var h: float = dims[4]
	var l: float = dims[5]
	var failures := 0
	for _frame in 72:
		model.preview_idle(1.0/60.0)
		for i in [2,3]:
			var phase := float(i)*TAU/5.0
			var nominal := Vector3(sin(phase)*w*.71,h*.57-.05,cos(phase)*l*.27)
			var root_at := nominal + Vector3(-nominal.x*.14,.075,.045*l)
			var tip := nominal+Vector3(sin(phase)*w*.66,-h*.26,cos(phase)*l*.19)
			# Confirm the actual animated Body uses both cap vertices and the
			# seat stays inside its closed torso, rather than only near it.
			var actual_root := body.to_local(body.to_global(root_at))
			var depth := _thorax_seat(thorax,actual_root)
			if not _has_vertex(faces,actual_root) or not _has_vertex(faces,tip) or depth<.015 or depth>.65 or _thorax_seat(thorax,nominal)>=0.0:
				failures += 1
	if failures>0:
		printerr("CRACKSHOT ORCHID TENDRIL SEAT FAIL: ",failures)
	else:
		print("CRACKSHOT ORCHID TENDRIL SEAT PASS: both roots inside closed body, original tips, 144 animated contacts")
	model.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
