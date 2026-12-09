extends SceneTree

const Hull := preload("res://scripts/meridian_twin_keels.gd")
const Arena := preload("res://scripts/arena.gd")

func _initialize() -> void:
	call_deferred("_run")

# Intersect a vertical witness through the actual oriented BoxMesh, not
# its enlarged world AABB. Use the point under each lens midpoint.
func _vertical_extent(piece: MeshInstance3D, witness: Vector3) -> Vector2:
	var inverse := piece.transform.affine_inverse()
	var origin := inverse * Vector3(witness.x,0,witness.z)
	var direction := inverse.basis * Vector3.UP
	var box := piece.get_aabb()
	var low := -INF
	var high := INF
	for axis in 3:
		if absf(direction[axis])<.00001:
			if origin[axis]<box.position[axis] or origin[axis]>box.end[axis]:
				return Vector2(INF,-INF)
			continue
		var a := (box.position[axis]-origin[axis])/direction[axis]
		var b := (box.end[axis]-origin[axis])/direction[axis]
		low=maxf(low,minf(a,b))
		high=minf(high,maxf(a,b))
	return Vector2(low,high)

func _run() -> void:
	var hull := Hull.new()
	root.add_child(hull)
	var failures := 0
	for group_name: String in ["PortArrival","StarboardArrival"]:
		var route := hull.get_node(group_name)
		var prefix := "Port" if group_name=="PortArrival" else ""
		var guards := route.find_children(prefix+"RoadGuardJoin*","MeshInstance3D",false,false)
		var lenses := route.find_children(prefix+"RoadEdgeLightJoin*","MeshInstance3D",false,false)
		var mounts := route.find_children(prefix+"ArrivalLensJunctionMount*","MeshInstance3D",false,false)
		if guards.size()!=2 or lenses.size()!=2:
			failures+=1
			continue
		for i in lenses.size():
			var guard := guards[i] as MeshInstance3D
			var lens := lenses[i] as MeshInstance3D
			var a := _vertical_extent(guard,lens.position)
			var b := _vertical_extent(lens,lens.position)
			print("MERIDIAN ARRIVAL LENS ",group_name," ",i,": unbracketed gap ",snappedf(b.x-a.y,.001)," m")
			if mounts.size()!=2:
				failures+=1
				continue
			var mount := mounts[i] as MeshInstance3D
			var span := _vertical_extent(mount,lens.position)
			var body := route.get_node_or_null(String(mount.name)+"Body") as StaticBody3D
			var size_matches := false
			if body!=null:
				var shape := body.get_child(0) as CollisionShape3D
				var box := shape.shape as BoxShape3D
				size_matches=box!=null and box.size.is_equal_approx(mount.get_aabb().size)
			if not (a.x<a.y and b.x<b.y and span.x<a.y-.01 and span.y>b.x+.01 and size_matches
					and absf(mount.position.x-lens.position.x)<.001):
				failures+=1
	var arena := Arena.new()
	root.add_child(arena)
	arena.build()
	var base: Node3D = arena.open_world.base
	var live: Node3D = base._new_hub
	var starboard := live.get_node("StarboardArrival")
	var port := live.get_node("PortArrival")
	var coat: ShaderMaterial = live.get_node("StarboardKeel/RecessedDeckRim").material_override
	var rail: ShaderMaterial = base._materials[&"exposed_rail"]
	var regular_lens: Material = live.get_node("StarboardKeel/WarmRim").material_override
	for piece: MeshInstance3D in starboard.find_children("RoadGuard*","MeshInstance3D",false,false):
		var paint: ShaderMaterial = piece.material_override
		if String(piece.name).begins_with("RoadGuardJoin"):
			failures+=int(paint!=coat)
		else:
			failures+=int(paint==rail or not is_equal_approx(float(paint.get_shader_parameter(&"station_arrival_rail_end")),piece.get_aabb().size.y*.5))
	for piece: MeshInstance3D in starboard.find_children("ArrivalLensJunctionMount*","MeshInstance3D",false,false):
		failures+=int(piece.material_override!=coat)
	for piece: MeshInstance3D in starboard.find_children("RoadEdgeLight*","MeshInstance3D",false,false):
		failures+=int(piece.material_override!=regular_lens)
	for piece: MeshInstance3D in port.find_children("PortRoadGuard*","MeshInstance3D",false,false):
		failures+=int(piece.material_override!=rail)
	failures+=int(starboard.get_node("SlopingArrivalLane").material_override!=base._materials[&"ramp"])
	if failures>0:
		printerr("MERIDIAN ARRIVAL LENS MOUNTS FAIL: ",failures," fitted support or live finish checks failed")
	else:
		print("CRACKSHOT MERIDIAN ARRIVAL LENS MOUNTS PASS: all four lenses supported; starboard-only finish taper leaves amber and roadway unchanged")
	quit(0 if failures==0 else 1)
