extends SceneTree
## Inspect the production, cached Vesper actor mesh. Find the eight curved
## crown branches from their authored edge pigments, not a proxy mesh.
const Actor := preload("res://scripts/basin_fauna_actor.gd")
const Species := preload("res://scripts/basin_fauna_species.gd")
const KIND := 14

func _initialize() -> void:
	call_deferred(&"_run")

func _run() -> void:
	var actor := Actor.new()
	actor.set_habitat_paused(true)
	actor.configure(KIND,Vector3.ZERO,null)
	root.add_child(actor)
	var body: ArrayMesh = actor._rig.get_node("Body").mesh
	var data := body.surface_get_arrays(0)
	var positions: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var profile := Species.info(KIND)
	var skin := Color(profile[9])
	var dark := Color(profile[10])
	var flash := Color(profile[11])
	var rims := [skin.lerp(dark,.19),skin.lerp(dark,.23)]
	var peaks: Array[Color] = []
	for rib in 5:
		peaks.append(skin.lerp(flash,.61-float(rib)/4.0*.28))
	var count := 0
	var left := 0
	var inverted := 0
	var opposed := 0
	var minimum_area := INF
	for face in range(0,indices.size(),3):
		var a := indices[face]
		var b := indices[face+1]
		var c := indices[face+2]
		var face_rim := false
		var face_crown := false
		var matches := true
		for idx: int in [a,b,c]:
			var rim := _in_palette(colors[idx],rims)
			var crown := _in_palette(colors[idx],peaks)
			face_rim = face_rim or rim
			face_crown = face_crown or crown
			matches = matches and (rim or crown)
		if not (matches and face_rim and face_crown):
			continue
		var face_normal := (positions[c]-positions[a]).cross(positions[b]-positions[a])
		count += 1
		left += int((positions[a].x+positions[b].x+positions[c].x)<0.0)
		inverted += int(face_normal.y<=0.0)
		minimum_area = minf(minimum_area,face_normal.length()*.5)
		for idx: int in [a,b,c]:
			opposed += int(normals[idx].dot(face_normal)<=0.0)
	print("VESPER BELL RELIEF: ",count," triangles (left ",left,"); ",inverted,
		" inward faces; ",opposed," opposing vertex normals; min area ",minimum_area,
		"; ",body.get_surface_count()," body surface; ",indices.size()/3," body triangles")
	var ok := count==120 and left==60 and inverted==0 and opposed==0 and minimum_area>.000001 		and body.get_surface_count()==1 and indices.size()==1254*3
	actor.queue_free()
	await process_frame
	if ok: print("CRACKSHOT VESPER BELL RELIEF PASS")
	else: printerr("CRACKSHOT VESPER BELL RELIEF FAIL")
	quit(0 if ok else 1)

func _in_palette(color: Color,palette: Array) -> bool:
	for ink: Color in palette:
		if absf(color.r-ink.r)<.004 and absf(color.g-ink.g)<.004 and absf(color.b-ink.b)<.004:
			return true
	return false
