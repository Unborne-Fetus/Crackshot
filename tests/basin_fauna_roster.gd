extends SceneTree
const Fauna := preload("res://scripts/basin_fauna_actor.gd")
const Species := preload("res://scripts/basin_fauna_species.gd")
const Wildlife := preload("res://scripts/basin_wildlife.gd")
const Terrain := preload("res://scripts/open_world.gd")
var fails := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, reason: String) -> void:
	if not value:
		fails += 1
		printerr("FAUNA ROSTER FAIL: ",reason)

func _check_eye_caps(eye_mesh: Mesh,seats: PackedVector3Array,kind: int,label: String) -> void:
	var arrays := eye_mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var pigment: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	_check(eye_mesh.get_surface_count()==1 and indices.size()<=(384 if kind==18 else 288),
		"fit pupil shape without extra draw or triangles: "+label)
	for seat: Vector3 in seats:
		var axis := Vector3.RIGHT*signf(seat.x)
		var front := -INF
		for point: Vector3 in points:
			if point.distance_to(seat)<.075:
				front=maxf(front,(point-seat).dot(axis))
		var cap := AABB()
		var dark_count := 0
		var bright_count := 0
		for i: int in points.size():
			if points[i].distance_to(seat)>=.075 or absf((points[i]-seat).dot(axis)-front)>.0001:
				continue
			if pigment[i].get_luminance()>.14:
				bright_count+=1
			else:
				cap=AABB(points[i],Vector3.ZERO) if dark_count==0 else cap.expand(points[i])
				dark_count+=1
		var pupil_shape := cap.size.z/maxf(.0001,cap.size.y)
		_check(dark_count>=7 and bright_count==0,"iris cannot refill the outer pupil cap: "+label)
		if kind in [3,6,15,18]:
			_check(pupil_shape>1.7,"wide pupil reads across the grazing animal eye: "+label)
		elif kind in [8,9,16]:
			_check(pupil_shape<.58,"narrow upright pupil reads through the bright iris: "+label)
		else:
			_check(pupil_shape>.64 and pupil_shape<1.4,"round pupil stays distinct from the rim: "+label)

func _check_lumawing_membranes(actor: Node3D) -> void:
	# The first 70 actual visible faces per wing are the shell; the
	# attached veins that follow may overlap it by design.
	_check(actor._limbs.size()==4,"Lumawing retains four articulated wings")
	for wing_index in actor._limbs.size():
		var limb: MeshInstance3D = actor._limbs[wing_index]
		var array := limb.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = array[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = array[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = array[Mesh.ARRAY_INDEX]
		var folded := 0
		var area := 0.0
		var imported_corners := {}
		for i in range(0,210,3):
			var a := vertices[indices[i]]
			var b := vertices[indices[i+1]]
			var c := vertices[indices[i+2]]
			var n := (c-a).cross(b-a)
			area += absf(n.y)*.5
			if n.y<=0.0:
				folded+=1
			for k in range(i,i+3):
				var j := indices[k]
				imported_corners[vertices[j]] = j
				_check(normals[j].is_normalized() and normals[j].y>.15,"Lumawing membrane has upward smooth normals")
		_check(folded==0,"Lumawing shell covers its original scalloped silhouette once (%s inverted projected faces)"%folded)
		_check(is_equal_approx(area,.53854 if wing_index<2 else .43007),"Lumawing retains the original projected wing area")
		var used := {}
		for i in 210:
			used[indices[i]]=true
		_check(used.size()==41 and imported_corners.size()==41 and indices.size()<=786 and limb.mesh.get_surface_count()==1,
			"Lumawing membrane shares vertices without changing triangle or draw count")

func _check_grazer_feet(actor: Node3D,kind: int,data: Array) -> void:
	var limb := actor._limbs[0] as MeshInstance3D
	var a := limb.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var faces := limb.mesh.get_faces()
	var length_: float = data[5]
	var span := minf(.14,float(data[3])*.28)
	var splayed := kind==15
	var lanes: Array = [-1.,0.,1.] if splayed else [-1.,1.]
	for index in actor._leg_chains.size():
		var toe: Vector3 = actor._leg_chains[index][2]
		var occupied := 0
		for lane: float in lanes:
			var sample := toe+Vector3(lane*span*(.52 if splayed else .39),.20,-.079*length_)
			for ptr in range(0,faces.size(),3):
				var hit: Variant = Geometry3D.ray_intersects_triangle(sample,Vector3.DOWN,faces[ptr],faces[ptr+1],faces[ptr+2])
				if hit is Vector3 and float(hit.y)>.005 and float(hit.y)<.08:
					occupied+=1
					break
		var weighted := 0
		for vi in points.size():
			var point := points[vi]
			if absf(point.x-toe.x)<span*.94 and point.y<.075 and point.z<toe.z-.075*length_ and point.z>toe.z-.13*length_:
				if bones[4*vi+1]==2*index+1 and is_equal_approx(weights[4*vi+1],1.):
					weighted+=1
		_check(occupied==lanes.size() and weighted>=lanes.size()*5,
			"actual rounded toe volumes retain the distal bone and ground clearance: "+actor.species_name)

func _check_front_flank_socket(animal: Node3D,body: MeshInstance3D) -> void:
	var data := Species.info(animal.species)
	var h:float = data[4]
	var length:float = data[5]
	var center := h*(.72 if data[2]==Species.Gait.STALK else .57)
	const SIDE_RIB_VERTICES := 90 # Three 5-sided rings, including both caps.
	const SOFT_SHELL_VERTICES := 504 # Six 10-sided torso rings plus three 8-sided head rings.
	var count := 3+int(animal.species)%3
	var faces := body.mesh.get_faces()
	for side:float in [-1.0,1.0]:
		var axis := body.global_basis*Vector3.RIGHT*side
		var origin := body.to_global(Vector3(side*2.,center+.02*h,-.24*length))
		var shell := -INF
		for i:int in range(0,SOFT_SHELL_VERTICES,3):
			var hit:Variant=Geometry3D.ray_intersects_triangle(origin,-axis,body.to_global(faces[i]),body.to_global(faces[i+1]),body.to_global(faces[i+2]))
			if hit is Vector3:
				shell=maxf(shell,(hit-body.global_position).dot(axis))
		var terminal := faces.size()-SIDE_RIB_VERTICES*(1 if side>0.0 else count+1)
		var inner := INF
		var outer := -INF
		for i:int in range(terminal,terminal+SIDE_RIB_VERTICES,3):
			var hit:Variant=Geometry3D.ray_intersects_triangle(origin,-axis,body.to_global(faces[i]),body.to_global(faces[i+1]),body.to_global(faces[i+2]))
			if hit is Vector3:
				var distance:float=(hit-body.global_position).dot(axis)
				inner=minf(inner,distance)
				outer=maxf(outer,distance)
		_check(inner<shell-.001 and outer>shell+.001,
			"front flank ornament intersects the rendered shell and still protrudes during movement: %s %s (gap %.3fm)"%
			[animal.species_name,side,inner-shell])

func _check_dorsal_shell(actor: Node3D,body: Mesh) -> void:
	var contacts: PackedVector3Array = body.get_meta(&"dorsal_shell_contacts",PackedVector3Array())
	var skin: PackedVector3Array = body.get_meta(&"dorsal_shell_skin",PackedVector3Array())
	var points: PackedVector3Array = body.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var rows := 4 if actor.species==15 else 3
	_check(contacts.size()==rows*4 and not skin.is_empty(),"distinct complete fitted dorsal ridges: "+actor.species_name)
	for i in range(0,contacts.size(),2):
		var root := contacts[i]
		var tip := contacts[i+1]
		var found_contact := false
		for j in range(0,skin.size(),3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(root+Vector3.UP,-Vector3.UP,skin[j],skin[j+1],skin[j+2])
			if hit is Vector3 and float(hit.distance_to(root))<.001:
				found_contact=true
				break
		var rooted := false
		var present := false
		for point: Vector3 in points:
			rooted = rooted or point.distance_to(root-Vector3.UP*(tip.y-root.y)*.45)<.001
			present = present or (point.y>root.y+.026 and point.distance_to(tip)<maxf(.025,(tip.y-root.y)*.67))
		_check(found_contact and rooted and present and tip.y>root.y+.026,
			"modeled relief attaches to the actual body and raises its silhouette: "+actor.species_name)

func _check_lateral_relief(actor: Node3D, body: Mesh) -> void:
	var seats: PackedVector3Array = body.get_meta(&"flank_seats",PackedVector3Array())
	var shell_faces := int(body.get_meta(&"flank_skin_triangles",0))*3
	var faces := body.get_faces()
	var gait: int = Species.info(actor.species)[2]
	var stride := 90 if gait in [Species.Gait.STALK,Species.Gait.BOUND] else 108
	var requested := 2*(3+int(actor.species)%3)
	_check(seats.size()==requested and shell_faces>0,"every authored lateral detail is fitted: "+actor.species_name)
	var start := faces.size()-seats.size()*stride
	for i in seats.size():
		var p := seats[i]
		var axis := Vector3.RIGHT*signf(p.x)
		var witness := p+axis
		var skin_hit := false
		for face in range(0,shell_faces,3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(witness,-axis,faces[face],faces[face+1],faces[face+2])
			skin_hit = skin_hit or (hit is Vector3 and p.distance_to(hit)<.001)
		var inset := false
		var relief := false
		for face in range(start+i*stride,start+(i+1)*stride,3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(witness,-axis,faces[face],faces[face+1],faces[face+2])
			if hit is Vector3:
				var depth: float = (hit-p).dot(axis)
				inset = inset or depth<-.001
				relief = relief or depth>.001
		_check(skin_hit and inset and relief,"raised flank has real skin overlap on both sides: %s rib %d" % [actor.species_name,i])

func _check_dorsal_skin_detail(actor: Node3D, body: Mesh) -> void:
	var evidence: PackedVector3Array = body.get_meta(&"dorsal_surface_relief",PackedVector3Array())
	var expected := 12 if actor.species==7 else (6 if actor.species in [12,17] else 8)
	_check(evidence.size()==expected*3,"all fitted dorsal relief survived: "+actor.species_name)
	var actual := body.get_faces()
	var surface := actual.slice(0,360) # Six 10-sided torso rings, two real caps.
	for i in range(0,evidence.size(),3):
		var seat := evidence[i]
		var peak := evidence[i+1]
		var root := evidence[i+2]
		var nearest_seat := INF
		var nearest_root := INF
		var authored_peak := INF
		var authored_root := INF
		for point: Vector3 in actual:
			authored_peak=minf(authored_peak,point.distance_squared_to(peak))
			authored_root=minf(authored_root,point.distance_squared_to(root))
		for j in range(0,surface.size(),3):
			var seat_hit: Variant = Geometry3D.ray_intersects_triangle(seat+Vector3.UP,-Vector3.UP,surface[j],surface[j+1],surface[j+2])
			var root_hit: Variant = Geometry3D.ray_intersects_triangle(root+Vector3.UP,-Vector3.UP,surface[j],surface[j+1],surface[j+2])
			if seat_hit is Vector3: nearest_seat = minf(nearest_seat,absf(seat_hit.y-seat.y))
			if root_hit is Vector3 and root_hit.y>root.y: nearest_root = minf(nearest_root,root_hit.y-root.y)
		_check(nearest_seat<.0001 and nearest_root>.001 and nearest_root<.0025 and authored_peak<1e-8 and authored_root<1e-8
			and peak.y-seat.y>.005 and peak.y-seat.y<(.023 if actor.species in [7,12] else .016),
			"dorsal skin relief has a drawable peak and a true recessed root: "+actor.species_name)
	print("FAUNA DORSAL SKIN RELIEF: ",actor.species_name," ",evidence.size()/3," raised, skin-fitted features")
	var solids: Array[PackedVector3Array] = body.get_meta(&"dorsal_surface_solids",[] as Array[PackedVector3Array])
	_check(solids.size()==expected and body.get_surface_count()==1,"closed dorsal details share the body draw")
	if actor.species==14:
		_check_bell_fibers(body,solids)
		return
	var sides := 6 if actor.species==7 else 4
	var arrays := body.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for solid: PackedVector3Array in solids:
		_check(solid.size()==sides+1,"constructed skin detail includes every rim vertex")
		var edges := {}
		var up := 0
		var down := 0
		for j in range(0,indices.size(),3):
			var a := solid.find(points[indices[j]])
			var b := solid.find(points[indices[j+1]])
			var c := solid.find(points[indices[j+2]])
			if mini(a,mini(b,c))<0:
				continue
			var normal := (solid[c]-solid[a]).cross(solid[b]-solid[a])
			up += int(normal.y>0)
			down += int(normal.y<0)
			for edge: Vector2i in [Vector2i(a,b),Vector2i(b,c),Vector2i(c,a)]:
				var key := Vector2i(mini(edge.x,edge.y),maxi(edge.x,edge.y))
				edges[key]=int(edges.get(key,0))+1
		_check(up==sides and down==sides-2 and edges.size()==3*sides-3 and edges.values().count(2)==edges.size(),
			"skin relief has real closed outward faces: %s %d %d %s" % [actor.species_name,up,down,edges])
	print("FAUNA CLOSED SKIN RELIEF: ",actor.species_name," ",solids.size()," fully capped features")

func _check_bell_fibers(body: Mesh,solids: Array[PackedVector3Array]) -> void:
	var data := body.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	for fiber in solids:
		_check(fiber.size()==15,"crown fiber has five complete triangular rings")
		var edges := {}
		var direction := {}
		var faces := 0
		var volume := 0.0
		for j in range(0,indices.size(),3):
			var a := fiber.find(points[indices[j]])
			var b := fiber.find(points[indices[j+1]])
			var c := fiber.find(points[indices[j+2]])
			if mini(a,mini(b,c))<0:
				continue
			faces += 1
			volume += (fiber[a]-fiber[0]).dot((fiber[c]-fiber[0]).cross(fiber[b]-fiber[0]))/6.0
			for edge: Vector2i in [Vector2i(a,b),Vector2i(b,c),Vector2i(c,a)]:
				var key := Vector2i(mini(edge.x,edge.y),maxi(edge.x,edge.y))
				edges[key] = int(edges.get(key,0))+1
				direction[key] = int(direction.get(key,0))+(1 if edge.x<edge.y else -1)
		_check(faces==26 and edges.size()==39 and edges.values().count(2)==39 and direction.values().count(0)==39 and volume>1e-7,
			"crown fiber has positive closed volume and consistent winding: %d faces, %d edges, %d opposed, %f volume" % [faces,edges.size(),direction.values().count(0),volume])
	print("FAUNA CLOSED BELL FIBERS: ",solids.size()," complete crown fibers")

# Independent ray test through the original soft torso and dorsal cap.
# The new strip must be both visibly present and joined to both originals.
func _check_lumawing_dorsal(actor: Node3D, body: Mesh, vertices: PackedVector3Array) -> void:
	var detail: PackedVector3Array = body.get_meta(&"dorsal_scute_vertices",PackedVector3Array())
	var thorax: PackedVector3Array = actor._signal_mesh.mesh.get_meta(&"eye_head_faces",PackedVector3Array())
	_check(detail.size()==40 and body.get_surface_count()==1 and actor._limbs.size()==4,
		"eight raised scutes share Lumawing's body draw and preserve its four wing parts")
	if detail.size()!=40:
		return
	var min_relief := INF
	var roots := 0
	for i in detail.size():
		var v := detail[i]
		var top := -INF
		for j in range(0,thorax.size(),3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(v.x,2.0,v.z),Vector3.DOWN,thorax[j],thorax[j+1],thorax[j+2])
			if hit is Vector3:
				top = maxf(top,hit.y)
		_check(vertices.has(v) and is_finite(top),"dorsal detail is on the rendered torso")
		if i%5==4:
			min_relief = minf(min_relief,v.y-top)
			_check(v.y-top>.016 and v.y-top<.036,"crown is visible but shallow")
		else:
			roots += 1
			_check(v.y-top<-.005 and v.y-top>-.021,"scute feet are embedded in the real thorax")
	print("LUMAWING DORSAL SCUTES: ",roots," embedded feet; minimum relief ",min_relief," m")


func _check_ash_mantle(actor: Node3D, body: Mesh) -> void:
	var fit: PackedVector3Array = body.get_meta(&"dorsal_mantle_fit",PackedVector3Array())
	var all_faces := body.get_faces()
	var torso := all_faces.slice(0,504)
	var cover := all_faces.slice(504,744)
	var points: PackedVector3Array = body.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var joins := 0
	var largest_gap := 0.0
	_check(fit.size()==72,"all nine, bilaterally fitted Ash Roller shell joins are present")
	for i in range(0,fit.size(),4):
		var belly := fit[i]
		var cap := fit[i+1]
		var bottom := fit[i+2]
		var top := fit[i+3]
		var b_hit := _ash_face_height(torso,belly,false)
		var c_hit := _ash_face_height(cover,cap,true)
		var closest_bottom := INF
		var closest_top := INF
		for p: Vector3 in points:
			closest_bottom=minf(closest_bottom,p.distance_squared_to(bottom))
			closest_top=minf(closest_top,p.distance_squared_to(top))
		var gap := c_hit-b_hit
		largest_gap = maxf(largest_gap,gap)
		joins += int(gap>.025)
		_check(absf(b_hit-belly.y)<.0001 and absf(c_hit-cap.y)<.0001 and
			bottom.y<belly.y-.009 and top.y>cap.y+.010 and closest_bottom<1e-8 and closest_top<1e-8,
			"real Ash Roller mantle starts within its torso and reaches inside the shell")
	if fit.size()>=4:
		var start := actor._rig.transform as Transform3D
		for i in 120:
			actor._update_rig(1./60.,4.0)
			_check(actor._rig.get_node("Body").mesh==body,"body and mantle share the same animated mesh")
		_check(not actor._rig.transform.is_equal_approx(start),"shell connection checked after a real movement pose")
	print("ASH ROLLER MANTLE: ",joins," open contacts fitted, maximum original gap ",largest_gap," m")
	_check(joins>=8 and largest_gap>.07,"the old exposed shell void has substantially fitted real tissue")

func _ash_face_height(faces: PackedVector3Array,at: Vector3,bottom: bool) -> float:
	var result := INF if bottom else -INF
	for i in range(0,faces.size(),3):
		var contact: Variant = Geometry3D.ray_intersects_triangle(at+Vector3.UP*3.,-Vector3.UP,faces[i],faces[i+1],faces[i+2])
		if contact is Vector3:
			result=minf(result,contact.y) if bottom else maxf(result,contact.y)
	return result


func _check_shard_tortoise_crystals(body: Mesh) -> void:
	var witness: PackedVector3Array = body.get_meta(&"dorsal_crystal_contacts",PackedVector3Array())
	var faces := body.get_faces()
	_check(witness.size()==40 and body.get_surface_count()==1,"four solved crystals on the existing Tortoise torso draw")
	var signed_sides := {}
	for start in range(0,witness.size(),10):
		var seat := witness[start]
		var top := witness[start+1]
		signed_sides[signf(seat.x)]=true
		var shape := witness.slice(start+1,start+10)
		var indexed := {}
		var center := Vector3.ZERO
		for j in shape.size():
			indexed[Vector3i((shape[j]*10000.0).round())]=j
			center += shape[j]/float(shape.size())
		var border := {}
		var skin_error := INF
		var panels := 0
		var normals := {}
		for i in range(0,faces.size(),3):
			var points := [faces[i],faces[i+1],faces[i+2]]
			var ids: Array[int] = []
			for v: Vector3 in points:
				ids.append(int(indexed.get(Vector3i((v*10000.0).round()),-1)))
			if ids[0]>=0 and ids[1]>=0 and ids[2]>=0:
				panels += 1
				var normal: Vector3 = (points[2]-points[0]).cross(points[1]-points[0]).normalized()
				normals[Vector3i(normal*20.0)] = true
				var outward: Vector3 = (points[0]+points[1]+points[2])/3.0-center
				_check(normal.dot(outward)>.001,"mineral facets face out of the solid")
				for j in 3:
					var a: int = ids[j]
					var b: int = ids[(j+1)%3]
					var edge := Vector2i(mini(a,b),maxi(a,b))
					border[edge] = int(border.get(edge,0))+1
				continue
			var contact: Variant = Geometry3D.ray_intersects_triangle(seat+Vector3.UP*1.1,Vector3.DOWN,points[0],points[1],points[2])
			if contact is Vector3:
				skin_error = minf(skin_error,contact.distance_to(seat))
		_check(skin_error<.0001 and top.y-seat.y>.045,"crystal station is set into the actual dome and has visible height")
		var shoulders := 0
		for j in 4:
			_check(shape[j+1].y<seat.y-.015,"all crystal base corners sit below the shell seat")
			shoulders += int(shape[j+5].y>seat.y+.013)
		_check(shoulders>=3,"most shoulder corners rise above the shell, without leaving a gap")
		_check(panels==14 and normals.size()>=9,"each real crystal has a closed multi-facet volume, not a flat card")
		for count: int in border.values():
			_check(count==2,"crystal facets are welded along every edge")
	_check(signed_sides.size()==2,"distinct exposed formations on both shell flanks")


func _check_hip_motion(actor: Node3D, body: Mesh) -> void:
	var roots: PackedVector3Array = body.get_meta(&"leg_roots")
	var faces := body.get_faces()
	var sk: Skeleton3D = actor._skeleton
	var worst := INF
	for frame in 480:
		var speed := 5.8*(.33 if frame<160 else (1.0 if frame<320 else .68))
		actor._update_rig(1./60.,speed,Vector2(.65,-.7).rotated(float(frame)*.04))
		for j in roots.size():
			var p := sk.get_bone_global_pose(j*2)*sk.get_bone_global_rest(j*2).affine_inverse()*roots[j]
			for side: float in [-1.,1.]:
				var axis := Vector3.RIGHT*side
				var margin := -INF
				for face in range(0,faces.size(),3):
					var hit: Variant = Geometry3D.ray_intersects_triangle(p+axis*2.,-axis,faces[face],faces[face+1],faces[face+2])
					if hit is Vector3:
						margin=maxf(margin,(hit-p).dot(axis))
				worst=minf(worst,margin)
	print("%s HIP OVERLAP: %d samples across walk, bound and turn; minimum %.3f m" % [actor.species_name,480*roots.size()*2,worst])
	_check(worst>.012,actor.species_name+" hips stay under the real torso throughout native gait")

func _check_hip_cap_motion(actor: Node3D, body: Mesh) -> void:
	var roots: PackedVector3Array = body.get_meta(&"leg_roots")
	var faces := body.get_faces()
	var sk: Skeleton3D = actor._skeleton
	var leg: Array = actor._limbs[0].mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = leg[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = leg[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = leg[Mesh.ARRAY_WEIGHTS]
	var caps: Array[PackedVector3Array] = []
	for j in roots.size():
		var points := PackedVector3Array()
		for i in vertices.size():
			if bones[i*4]==j*2 and weights[i*4]>.999 and vertices[i].distance_to(roots[j])<.21 and not points.has(vertices[i]):
				points.append(vertices[i])
		_check(points.size()==8,actor.species_name+" has seven cap rim vertices plus its center")
		caps.append(points)
	var worst := INF
	for frame in range(0,480,6):
		var speed: float = actor._speed*(.33 if frame<160 else (1.0 if frame<320 else .68))
		actor._update_rig(6./60.,speed,Vector2(.65,-.7).rotated(float(frame)*.04))
		for j in roots.size():
			var pose := sk.get_bone_global_pose(j*2)*sk.get_bone_global_rest(j*2).affine_inverse()
			for sample in caps[j]:
				var p := pose*sample
				for side: float in [-1.,1.]:
					var axis := Vector3.RIGHT*side
					var margin := -INF
					for face in range(0,faces.size(),3):
						var hit: Variant = Geometry3D.ray_intersects_triangle(p+axis*2.,-axis,faces[face],faces[face+1],faces[face+2])
						if hit is Vector3:
							margin=maxf(margin,(hit-p).dot(axis))
					worst=minf(worst,margin)
	print("%s CAPS OVERLAP: %.3f m" % [actor.species_name,worst])
	_check(worst>.003,actor.species_name+" entire inner hip cap stays inside the visible body across the gait")


func _run() -> void:
	var names := {}
	var forms := {}
	var styles := {}
	var pigments := {}
	var dorsal_patterns:Dictionary={}
	var motion_profiles := {}
	var skin_profiles := {}
	var bounds := {}
	var max_instances := 0
	var worst_triangles := 0
	var at := Vector3(0,0,100)
	for i in range(Species.FIRST+Species.ROWS.size()):
		var actor := Fauna.new()
		actor.set_habitat_paused(true)
		actor.configure(i,at,null)
		root.add_child(actor)
		_check(actor.species==i and not names.has(actor.species_name) and actor.max_health>0, "unique playable identity %d"%i)
		names[actor.species_name]=true
		var body_node := actor._rig.get_node("Body") as MeshInstance3D
		var body: Mesh = body_node.mesh
		var skin := body_node.material_override as ShaderMaterial
		var surface_profile := Species.skin_profile(i)
		_check(skin!=null and skin.get_shader_parameter(&"skin_profile").is_equal_approx(surface_profile),"authored species material: "+actor.species_name)
		_check(not skin_profiles.has(surface_profile) and surface_profile.x>=29.0 and surface_profile.x<=81.0 and surface_profile.y>=.65 and surface_profile.y<=2.46 and surface_profile.z>=.50 and surface_profile.z<=.89 and surface_profile.w>=.044 and surface_profile.w<=.141,"distinct bounded skin profile: "+actor.species_name)
		skin_profiles[surface_profile]=true
		for part: MeshInstance3D in actor._limbs:
			_check(part.material_override==skin,"body and limbs share one cached species skin")
		_check(Fauna._species_paints[i]==skin,"species skin reused through the existing cache")
		var aabb := body.get_aabb()
		var geometry := body.surface_get_arrays(0)
		var vertices: PackedVector3Array = geometry[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = geometry[Mesh.ARRAY_INDEX]
		var used := PackedByteArray()
		used.resize(vertices.size())
		var bad_indices := 0
		for idx: int in indices:
			if idx<0 or idx>=vertices.size():
				bad_indices += 1
			else:
				used[idx] = 1
		_check(bad_indices==0 and not indices.is_empty() and used.count(0)==0,
			"all authored body geometry is drawable: "+actor.species_name)
		var cheek: PackedVector3Array = body.get_meta(&"cheek_scales",PackedVector3Array())
		_check(cheek.size()>=4 and cheek.size()<=8 and cheek.size()%2==0 and body.get_surface_count()==1,
			"both sides have fitted cheek shapes without adding a draw: "+actor.species_name)
		var cheek_sides := {}
		for detail in range(0,cheek.size(),2):
			var seat := cheek[detail]
			var ridge := cheek[detail+1]
			cheek_sides[signf(seat.x)]=true
			_check(absf(ridge.x)-absf(seat.x)>.006 and vertices.has(ridge),
				"actual cheek vertices lift outward off the seated face: "+actor.species_name)
		_check(cheek_sides.size()==2,"both flanks carry measured relief: "+actor.species_name)
		var grid_hash := hash(vertices)
		_check(not forms.has(grid_hash) and vertices.size()>40 and aabb.size.y>0.20,"authored body topology and nonempty geometry: "+actor.species_name)
		forms[grid_hash] = true
		bounds[Vector3i(aabb.size*20.0)] = true
		var draws := 0
		var triangles := 0
		for node in actor._rig.get_children():
			if not node is MeshInstance3D:
				continue
			for surface in node.mesh.get_surface_count():
				draws+=1
				var mesh_arrays: Array = node.mesh.surface_get_arrays(surface)
				triangles+=int(mesh_arrays[Mesh.ARRAY_INDEX].size()/3.0)
		if i>=3:
			_check_lateral_relief(actor,body)
		if i in [7,12,14,17]:
			_check_dorsal_skin_detail(actor,body)
		if i==2:
			_check_lumawing_dorsal(actor,body,vertices)
		if i==4:
			_check_ash_mantle(actor,body)
		if i==15:
			_check_shard_tortoise_crystals(body)
		if i in [3,7]:
			_check_hip_motion(actor,body)
		if i in [6,7,8,18]:
			_check_hip_cap_motion(actor,body)
		if i>0:
			var eye_mesh: Mesh = actor._signal_mesh.mesh
			var seats: PackedVector3Array = eye_mesh.get_meta(&"eye_seats",PackedVector3Array())
			var faces: PackedVector3Array = eye_mesh.get_meta(&"eye_head_faces",PackedVector3Array())
			_check(seats.size()==2 and not faces.is_empty(),"paired eyes use the actual head or torso geometry: "+actor.species_name)
			var eye_points: PackedVector3Array = eye_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			if i>=Species.FIRST:
				_check_eye_caps(eye_mesh,seats,i,actor.species_name)
			for seat: Vector3 in seats:
				var attached := false
				for j in range(0,faces.size(),3):
					# Ray across the exact head, through the fitted seat.
					var axis := Vector3(signf(seat.x),0,0)
					var hit: Variant = Geometry3D.ray_intersects_triangle(seat+axis*.25,-axis,faces[j],faces[j+1],faces[j+2])
					if hit is Vector3 and seat.distance_to(hit)<.001:
						attached=true
						break
				var inward := false
				var outward := false
				for point: Vector3 in eye_points:
					if point.distance_to(seat)<.08:
						inward=inward or absf(point.x)<absf(seat.x)-.005
						outward=outward or absf(point.x)>absf(seat.x)+.005
				_check(attached and inward and outward,"eye crosses the actual face surface rather than floating: "+actor.species_name)
		if i in [1,2,3,5,6,8,9,10,11,13,18]:
			var facial_roots: PackedVector3Array = body.get_meta(&"facial_roots",PackedVector3Array())
			var expected_roots := 4 if i==1 else (1 if i==3 else (3 if i in [8,13] else 2))
			var facial_triangles: PackedVector3Array = actor._signal_mesh.mesh.get_meta(&"eye_head_faces",PackedVector3Array())
			_check(facial_roots.size()==expected_roots*2,"all facial appendages have fitted roots: "+actor.species_name)
			for k in range(0,facial_roots.size(),2):
				var seat_point := facial_roots[k]
				var root_point := facial_roots[k+1]
				var outward_axis := root_point.direction_to(seat_point)
				var matched_seat := false
				var matched_root := false
				for face_index in range(0,facial_triangles.size(),3):
					var contact: Variant = Geometry3D.ray_intersects_triangle(seat_point+outward_axis*.15,-outward_axis,facial_triangles[face_index],facial_triangles[face_index+1],facial_triangles[face_index+2])
					if contact is Vector3 and seat_point.distance_to(contact)<.001:
						matched_seat=true
						break
				for vertex: Vector3 in vertices:
					if vertex.distance_to(root_point)<.001:
						matched_root=true
						break
				_check(matched_seat and matched_root and root_point.distance_to(seat_point)>.002,
					"facial ornament root is embedded behind its actual face intersection: "+actor.species_name)
		if i in [4,6]:
			var crests: PackedVector3Array = body.get_meta(&"fitted_crest_contacts",PackedVector3Array())
			_check(crests.size()==(42 if i==4 else 35) and body.get_surface_count()==1,
				"all fitted crest ridges share the existing body draw: "+actor.species_name)
			var crest_indices: PackedInt32Array = body.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
			for k in range(0,crests.size(),7):
				var seat := crests[k]
				var peak := crests[k+1]
				_check(peak.y-seat.y>.036,"raised crest is not a flat plate: "+actor.species_name)
				var shell := crests.slice(k+1,k+7)
				var edges := {}
				var upward := 0
				var downward := 0
				for f in range(0,crest_indices.size(),3):
					var a := shell.find(vertices[crest_indices[f]])
					var b := shell.find(vertices[crest_indices[f+1]])
					var c := shell.find(vertices[crest_indices[f+2]])
					if mini(a,mini(b,c))<0:
						continue
					var normal := (shell[c]-shell[a]).cross(shell[b]-shell[a])
					upward+=int(normal.y>0.)
					downward+=int(normal.y<0.)
					for edge: Vector2i in [Vector2i(a,b),Vector2i(b,c),Vector2i(c,a)]:
						var key := Vector2i(mini(edge.x,edge.y),maxi(edge.x,edge.y))
						edges[key]=int(edges.get(key,0))+1
				_check(upward==6 and downward==2 and edges.size()==12 and edges.values().count(2)==12,
					"each crest is closed and faces outward on both sides: %s %s %s %s"%[actor.species_name,upward,downward,edges])
		if i==8:
			var crown_species := Species.info(i)
			var crown_h: float = crown_species[4]
			var crown_l: float = crown_species[5]
			var tip := Vector3(0,crown_h*(.72+.61),-crown_l*.32)
			var keeps_tip := false
			for vertex: Vector3 in vertices:
				keeps_tip = keeps_tip or vertex.distance_to(tip)<.001
			var crown_faces := body.get_faces()
			var front := INF
			var back := -INF
			var ray := Vector3(0,crown_h*(.72+.52),-2.0)
			for j in range(0,crown_faces.size(),3):
				var hit: Variant = Geometry3D.ray_intersects_triangle(ray,Vector3.BACK,crown_faces[j],crown_faces[j+1],crown_faces[j+2])
				if hit is Vector3 and absf(hit.z-tip.z)<.09:
					front=minf(front,hit.z)
					back=maxf(back,hit.z)
			_check(keeps_tip and back-front>.026,"Crown Mantis keeps its pointed crown with real front-to-back thickness")

		if is_instance_valid(actor._skeleton):
			var leg_roots:PackedVector3Array=body.get_meta(&"leg_roots",PackedVector3Array())
			_check(leg_roots.size()==actor._leg_chains.size(),"each skinned leg has an authored embedded root: "+actor.species_name)
			var leg_torso_faces:PackedVector3Array=body.get_faces()
			var leg_vertices:PackedVector3Array=actor._limbs[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for root_point:Vector3 in leg_roots:
				var root_exists:=false
				for vertex:Vector3 in leg_vertices:
					if vertex.distance_to(root_point)<.001:
						root_exists=true
						break
				var brackets:=0
				for direction:float in [-1.0,1.0]:
					var axis:=Vector3.RIGHT*direction
					var ray_origin:=root_point+axis*2.0
					for face_index in range(0,leg_torso_faces.size(),3):
						var root_hit:Variant=Geometry3D.ray_intersects_triangle(ray_origin,-axis,leg_torso_faces[face_index],leg_torso_faces[face_index+1],leg_torso_faces[face_index+2])
						if root_hit is Vector3 and (root_hit-root_point).dot(axis)>.005:
							brackets+=1
							break
				_check(root_exists and brackets==2,"real skinned root vertex is enclosed by the torso: "+actor.species_name)
		if i==2:
			_check(actor._limbs.size()==4,"original Lumawing retains four articulated wings")
			var thorax:PackedVector3Array=actor._signal_mesh.mesh.get_meta(&"eye_head_faces",PackedVector3Array())
			for wing:MeshInstance3D in actor._limbs:
				var outward:=Vector3.RIGHT*signf(wing.position.x)
				var seated:=false
				for face_index in range(0,thorax.size(),3):
					var contact:Variant=Geometry3D.ray_intersects_triangle(wing.position+outward*2.0,-outward,thorax[face_index],thorax[face_index+1],thorax[face_index+2])
					if contact is Vector3 and (contact-wing.position).dot(outward)>.005:
						seated=true
						break
				_check(seated,"original Lumawing wing pivot is inside the actual thorax")
		if i>=Species.FIRST:
			max_instances=maxi(max_instances,draws)
			worst_triangles=maxi(worst_triangles,triangles)
			var data := Species.info(i)
			styles[data[2]]=true
			_check(not pigments.has(data[9]) and Color(data[9])!=Color(data[10]) and Color(data[9])!=Color(data[11]),"distinct species pigment: "+actor.species_name)
			pigments[data[9]]=true
			var dorsal: Array[Color]=Species.dorsal_colors(i)
			var distinct_ribs:Dictionary={}
			for pigment:Color in dorsal:
				distinct_ribs[pigment]=true
			var pattern_key:=hash(Species.DORSAL_PATTERNS[i-Species.FIRST])
			_check(dorsal.size()==6 and distinct_ribs.size()==6 and not dorsal_patterns.has(pattern_key),"unique multitone dorsal pattern: "+actor.species_name)
			dorsal_patterns[pattern_key]=true
			var body_colors:PackedColorArray=geometry[Mesh.ARRAY_COLOR]
			var skin_colors:Dictionary={}
			for pigment:Color in body_colors:
				skin_colors[pigment]=true
			_check(body_colors.size()==vertices.size() and skin_colors.size()>20,"actual body retains multiple vertex pigments: "+actor.species_name)
			var profile := Species.motion_profile(i)
			_check(profile.size()==7 and not motion_profiles.has(hash(profile)), "individually authored movement profile: "+actor.species_name)
			motion_profiles[hash(profile)]=true
			_check(float(profile[0])>=.75 and float(profile[0])<=1.2 and float(profile[1])<=1.2
				and float(profile[2])>=.55 and float(profile[2])<=.8 and float(profile[3])<=1.4,
				"visual gait parameters preserve bounded stride and support duty")
			_check(draws<=6 and triangles<2600,"bounded mesh/surface budget: "+actor.species_name)
			if i in [5,9,15]:
				_check_dorsal_shell(actor,body)
			if int(data[2])==Species.Gait.GRAZE:
				_check_grazer_feet(actor,i,data)
			if int(data[2])==Species.Gait.UNDULATE:
				_check(actor._limbs.size()==3,"three anchored fin assemblies: "+actor.species_name)
				var torso_faces:PackedVector3Array=body.get_faces()
				for fin:MeshInstance3D in actor._limbs:
					var fin_bounds:=fin.mesh.get_aabb()
					_check(fin_bounds.has_point(Vector3.ZERO) and fin.mesh.get_faces().size()>36,"fin root has real volume around the animation pivot")
					var contacts:=0
					for side:float in [-1.0,1.0]:
						var axis:=Vector3.RIGHT*side
						var origin:=fin.position+axis*2.0
						var best:=INF
						for face_index in range(0,torso_faces.size(),3):
							var contact:Variant=Geometry3D.ray_intersects_triangle(origin,-axis,torso_faces[face_index],torso_faces[face_index+1],torso_faces[face_index+2])
							if contact is Vector3:
								var distance:float=(contact-fin.position).dot(axis)
								if distance>0.0:
									best=minf(best,distance)
						contacts+=int(best>0.0 and is_finite(best))
					_check(contacts==2,"animated fin pivot is bracketed by actual torso surfaces: "+actor.species_name)
			if Species.flight(int(data[2])):
				var roots_inside := true
				var wing_torso_faces:PackedVector3Array=body.get_faces()
				for part: MeshInstance3D in actor._limbs:
					roots_inside=roots_inside and absf(part.position.x)<=float(data[3])*.30
					var side_axis:=Vector3.RIGHT*signf(part.position.x)
					var ray_origin:=part.position+side_axis*2.0
					var outward_contact:=INF
					for face_index in range(0,wing_torso_faces.size(),3):
						var wing_contact:Variant=Geometry3D.ray_intersects_triangle(ray_origin,-side_axis,wing_torso_faces[face_index],wing_torso_faces[face_index+1],wing_torso_faces[face_index+2])
						if wing_contact is Vector3:
							var offset:float=(wing_contact-part.position).dot(side_axis)
							if offset>0.0:
								outward_contact=minf(outward_contact,offset)
					_check(is_finite(outward_contact) and outward_contact>.005,"wing pivot is seated behind actual outward torso geometry: "+actor.species_name)
				_check(roots_inside,"wing pivots are embedded in the thorax instead of offset outside it: "+actor.species_name)
				if actor.species==13:
					_check(actor._limbs.size()==2,"Cinder Kestrel retains its two articulated wing surfaces")
					for part: MeshInstance3D in actor._limbs:
						var wing_points: PackedVector3Array=part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
						var trailing_tips := 0
						for point in wing_points:
							if point.z>.45 and absf(point.x)>.54 and absf(point.x)<1.18:
								trailing_tips+=1
						_check(trailing_tips>=20,"Cinder Kestrel wing has modeled trailing primaries, not a single slab")
					var tail_sides := Vector2i.ZERO
					for p: Vector3 in vertices:
						if p.z>.77 and absf(p.x)>.115:
							if p.x<0.0:
								tail_sides.x+=1
							else:
								tail_sides.y+=1
					_check(tail_sides.x>=8 and tail_sides.y>=8,"forked Cinder Kestrel tail has separated left and right tips")

			_check(actor._height>actor._radius*2.0,"stable capsule fit")
			actor.set_habitat_paused(false)
			actor.react_to_disturbance(at+Vector3.FORWARD,true)
			_check((actor._flee>0.0)==(int(data[1])==Fauna.PASSIVE) and (actor._provoked>0.0)==(int(data[1])==Fauna.DEFENSIVE),"temperament determines actual reaction")
			var limb := actor._limbs[0] as MeshInstance3D
			var travel := 0.0
			var sway := 0.0
			for frame in 56:
				actor._update_rig(1.0/60.0,actor._speed*.8)
				travel=maxf(travel,absf(limb.rotation.x)+absf(limb.rotation.y)+absf(limb.rotation.z))
				if is_instance_valid(actor._skeleton):
					travel=maxf(travel,actor._skeleton.get_bone_pose_rotation(1).get_angle())
				sway=maxf(sway,actor._rig.rotation.length())
			_check(actor._rig.position.is_finite() and actor._rig.rotation.is_finite(),"finite movement pose: "+actor.species_name)
			_check(travel>.14 and sway>.02,"living articulation plays for "+actor.species_name+" %f/%f"%[travel,sway])
			if i in [3,8,17]:
				body_node.force_update_transform()
				_check_front_flank_socket(actor,body_node)
		if i==2:
			_check_lumawing_membranes(actor)
		actor.free()
	_check(skin_profiles.size()==20 and Fauna._species_paints.size()==20,"twenty cached distinct wildlife skin profiles")
	var finish: Shader = preload("res://shaders/fauna_surface.gdshader")
	_check(finish.code.contains("mix(pore_mean,resolved_pore,fine_weight)") and finish.code.contains("grain_footprint*7.2")
		and finish.code.contains("(resolved_pore-pore_mean)*fine_weight"),"distant skin preserves mean pore pigment and filters both grain scales without baking relief")
	_check(motion_profiles.size()==17,"seventeen individual newer species movement profiles")
	_check(pigments.size()==17,"all seventeen newer species have individual body palettes")
	_check(dorsal_patterns.size()==17,"all seventeen newer species have distinct multitone dorsal patterns")
	_check(names.size()==20 and forms.size()==20 and bounds.size()>=18 and styles.size()==7,"20 distinct species and silhouettes, seven additional gait profiles")
	var fauna := Wildlife.new()
	var world := Terrain.new()
	root.add_child(world)
	root.add_child(fauna)
	fauna.setup(world,null,null)
	var plans := {}
	for y in range(1,Terrain.CELLS,2):
		for x in range(1,Terrain.CELLS,2):
			for row in fauna._plan_tile(Vector2i(x,y)):
				plans[row.species]=true
	_check(plans.size()==20,"actual dry, eligible spawn plans cover all 20 species")
	_check(Wildlife.LIVE_LIMIT==24 and Wildlife.CORPSE_HEADROOM==4 and Wildlife.TICK==.27 and Wildlife.NEW_SPECIES_BUILDS_PER_TICK==1,"existing population and schedule bounds unchanged")
	print("CRACKSHOT FAUNA ROSTER %s: %d native species, %d gait profiles, max new %d draws / %d triangles"%["PASS" if fails==0 else "FAIL",plans.size(),styles.size(),max_instances,worst_triangles])
	quit(0 if fails==0 else 1)
