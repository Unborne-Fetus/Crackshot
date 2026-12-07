extends SceneTree

const WORLD = preload("res://scripts/open_world.gd")
const TUNNEL = preload("res://scripts/frontier_tunnels.gd")
const SIGN_FIT := preload("res://scripts/physical_sign_fit.gd")
const ROAD = preload("res://scripts/frontier_road.gd")
const PLAYER = preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool,msg: String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT TUNNEL FAIL: ",msg)

func _point(data: Dictionary,t: float,vertical: float=0.0) -> Vector3:
	var p: Vector2 = data.a+data.dir*t
	return Vector3(p.x,TUNNEL.deck(data,t)+vertical,WORLD.NORTH-p.y)

func _hit(world: Node3D,from: Vector3,to: Vector3,skip: Array[RID]=[]) -> Dictionary:
	return world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1,skip))

func _verify_road_welds(world: Node3D) -> void:
	var joins := 0
	for data: Dictionary in world._tunnels:
		for end: float in [-TUNNEL.DECK_EXTENSION,float(data.length)+TUNNEL.DECK_EXTENSION]:
			var center: Vector2 = data.a+data.dir*end
			var threshold := TUNNEL.deck(data,end)
			var candidates: Array = world._roads.get(world._cell(center),[])
			var matched: Array = []
			for line: Array in candidates:
				var a: Vector2 = line[0]
				var b: Vector2 = line[1]
				if absf(a.direction_to(b).dot(data.dir))>.9998 and minf(a.distance_to(center),b.distance_to(center))<.015:
					matched = line
					break
			expect(not matched.is_empty(),"road reaches the exact solid approach threshold, not the nearest sampled span")
			if matched.is_empty():
				continue
			var phase: float = float(data.get("road_station",INF)) + end*float(data.get("road_sign",1.0))
			var flush := true
			for lateral: float in [-ROAD.HALF_WIDTH,0.0,ROAD.HALF_WIDTH]:
				var edge: Vector2 = center+data.cross*lateral
				var uv := ROAD.uv_at(matched,edge)
				flush = flush and absf(absf(uv.x)-absf(lateral))<.012 and absf(uv.y-phase)<.03
				flush = flush and absf(world._rendered_height(edge)-threshold)<.045
			expect(flush,"deck matches ground height, shoulder width, and paint phase across the full weld")
			joins += int(flush)
	print("ASPHALT WELDS ",joins," / ",world._tunnels.size()*2)

func _verify_road_grade(world: Node3D) -> void:
	# A welded endpoint does not exercise a convex grade break inside the
	# asphalt or a second approach's feather overlapping the alignment.
	var highest := -INF
	var samples := 0
	var cache := {}
	for data: Dictionary in world._tunnels:
		var length := float(data.length)
		var stations: Array[float] = [0.0,length,-8.0,-4.0,4.0,8.0,
			length-8.0,length-4.0,length+4.0,length+8.0]
		var spans := maxi(1,ceili(length/7.0))
		for i in spans:
			stations.append(length*float(i)/float(spans))
		for distance: float in stations:
			for lateral: float in [-5.04,-2.52,0.0,2.52,5.04]:
				var at: Vector2 = data.a+data.dir*distance+data.cross*lateral
				var ground: float = world._interpolated_height(at,WORLD.SUBDIVISIONS,false,cache)
				highest = maxf(highest,ground-TUNNEL.deck(data,distance))
				samples+=1
	expect(highest<ROAD.DRAW_BIAS-.018,"the terrain stays below the road at grade breaks and overlapping cuts")
	print("ASPHALT GRADE ",samples," samples; peak protrusion ",highest," m")

func _verify_portal_signs(world: Node3D) -> void:
	var clear := 0
	var probes := 0
	var portals := 0
	for data: Dictionary in world._tunnels:
		for end: float in [float(data.roof_first),float(data.roof_last)]:
			var dir := 1.0 if end==float(data.roof_first) else -1.0
			var outward := Vector3(-data.dir.x,0.0,data.dir.y)*dir
			var side := Vector3(data.cross.x,0.0,-data.cross.y)
			var mouth := _point(data,end,TUNNEL.ROOF_HEIGHT-.68)
			var sign: Label3D
			# An exact portal can fall in a neighboring tile from its first
			# or last covered span; stream that actual owner.
			for offset: float in [-8.0,0.0,8.0,12.0,25.0,40.0]:
				var at := mouth+outward*offset
				world._ensure_chunk(world._cell(Vector2(at.x,WORLD.NORTH-at.z)))
			for holder: Node3D in world.chunks.values():
				for child: Node in holder.get_children():
					if child is Label3D and child.text=="ASHFALL  /  TRANSIT BORE" and child.global_position.distance_to(mouth)<1.2:
						sign = child
						break
			expect(is_instance_valid(sign),"each visible bore fascia owns a real approach sign")
			if not is_instance_valid(sign):
				continue
			portals+=1
			expect(sign.global_basis.z.dot(outward)>.999,"both signs face approaching vehicles")
			expect(not sign.double_sided and not sign.no_depth_test,"portal lettering only renders on its outward face and respects solid geometry")
			await physics_frame
			await physics_frame
			var bounds := sign.get_aabb()
			expect(bounds.size.x>5.0 and bounds.size.y>.5,"real sign glyph AABB is available")
			var safe_area: Vector2 = sign.get_meta(&"sign_safe_area",Vector2.ZERO)
			var measured := SIGN_FIT.dimensions(sign)
			expect(sign.has_meta(&"sign_safe_area") and is_equal_approx(safe_area.y,.84),"each fascia reserves a visible border")
			expect(measured.x<=safe_area.x+.001 and measured.y<=safe_area.y+.001,"outlined transit lettering fits both panel axes")
			var ink := bounds.get_center()
			for distance: float in [12.0,25.0,40.0]:
				for lateral: float in [-2.4,0.0,2.4]:
					var eye := mouth+outward*distance+side*lateral
					eye.y = world._rendered_height(Vector2(eye.x,WORLD.NORTH-eye.z))+1.65
					for y: float in [-.44,0.0,.44]:
						for x: float in [-.40,0.0,.40]:
							var glyph := ink+Vector3(bounds.size.x*x,bounds.size.y*y,0.0)
							probes+=1
							clear += int(_hit(world,eye,sign.to_global(glyph)).is_empty())
	expect(clear==probes and portals==world._tunnels.size()*2,"the fascia must not mask any letter height from either lane on the approach")
	print("PORTAL SIGN SIGHTLINES ",clear," / ",probes," across ",portals," mouths")

func _run() -> void:
	var world := WORLD.new()
	root.add_child(world)
	print("MOUNTAIN BORES ",world._tunnels.size())
	expect(world._tunnels.size()>=3,"mountain roads get multiple real, measured crossings")
	if world._tunnels.is_empty():
		quit(1)
		return
	_verify_road_welds(world)
	_verify_road_grade(world)
	var data: Dictionary = world._tunnels[0]
	for t: Dictionary in world._tunnels:
		print("BORE ",t.a," to ",t.b," length ",t.length)
		if float(t.length)<float(data.length):
			data = t
	var t0: float = data.roof_first
	var t1: float = data.roof_last
	var mid := (t0+t1)*0.5
	var inside := _point(data,mid,1.40)
	world.update_view(inside,false)
	for _i in 7:
		await physics_frame
		world.update_view(inside,false)
	var shared_finish := false
	for holder: Node3D in world.chunks.values():
		var paved := holder.get_node_or_null(^"BoreRoadway") as MeshInstance3D
		if is_instance_valid(paved):
			shared_finish = shared_finish or paved.material_override==ROAD.material()
	expect(shared_finish,"visible tunnel surface uses canonical service road material, not liner shading")
	var floor_hit := _hit(world,inside,inside-Vector3.UP*3)
	expect(not floor_hit.is_empty() and "MountainBore" in String(floor_hit.collider.name),"tunnel has a continuous solid roadbed")
	var ceiling := _hit(world,inside,inside+Vector3.UP*10)
	expect(not ceiling.is_empty() and "MountainBore" in String(ceiling.collider.name),"tunnel has a real ceiling that stops rays")
	var cap := _hit(world,inside+Vector3.UP*200,inside+Vector3.UP*5)
	expect(not cap.is_empty() and cap.position.y>inside.y+7.0 and "BoreMountainCollisions" in String(cap.collider.name),"the mountain above the passage remains solid")
	for edge: float in [t0,t1]:
		var direction := 1.0 if edge==t0 else -1.0
		var a := _point(data,edge-direction*6.0,1.55)
		var b := _point(data,edge+direction*13.0,1.55)
		world.update_view(a,false)
		for _i in 3:
			await physics_frame
		expect(_hit(world,a,b).is_empty(),"mountain cut leaves portal open on %s"%edge)
		var crest := _point(data,edge,TUNNEL.ROOF_HEIGHT+0.55)
		var out := Vector3(data.dir.x,0,-data.dir.y)*direction
		var skip: Array[RID] = []
		var fitted := false
		for attempt in 4:
			var lip := _hit(world,crest-out*1.25,crest+out*1.25,skip)
			if lip.is_empty():
				break
			if "BoreMountainCollisions" in String(lip.collider.name):
				fitted = true
				break
			# The sloped liner occasionally meets this ray just before the
			# fitted rock, so look past its separate collision body.
			skip.append(lip.rid)
		expect(fitted,"exposed portal return is physically sealed above the travel lane")
	# Check both visible side joins against the same triangulated ground
	# underfoot, not an uncut-height approximation.
	for sign: float in [-1.0,1.0]:
		for j in 7:
			var along := lerpf(t0,t1,float(j)/6.0)
			var lateral := sign*TUNNEL.CUT_EDGE
			var map_at: Vector2 = data.a+data.dir*along+data.cross*lateral
			var raw := Callable(world,&"_raw_height")
			var floor := Callable(world,&"_rendered_height")
			var edge_y := TUNNEL.cap_height(data,along,lateral,raw,floor)
			expect(is_equal_approx(edge_y,world._rendered_height(map_at)-0.34),
				"cap rim sinks below real collision terrain at both sides of the tunnel")
	# Run through the actual generated ridge with ordinary player input and collision.
	for action: String in ["move_left","move_right","move_forward","move_back","sprint","crouch","jump","dash"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var player := PLAYER.new()
	player.position = _point(data,2.5,0.12)
	player.rotation.y = atan2(-data.dir.x,data.dir.y)
	world.update_view(player.position,false)
	root.add_child(player)
	await physics_frame
	await physics_frame
	Input.action_press("move_forward")
	Input.action_press("sprint")
	var advanced := 0.0
	for _i in ceili(float(data.length)*7.0)+100:
		world.update_view(player.global_position,false)
		var p := Vector2(player.global_position.x,WORLD.NORTH-player.global_position.z)
		advanced = TUNNEL.coordinates(data,p).x
		if advanced>=float(data.length)+7.0:
			break
		await physics_frame
	Input.action_release("move_forward")
	Input.action_release("sprint")
	expect(advanced>=float(data.length)+6.0,"player walks through both open portals without teleport: %.1f/%.1fm"%[advanced,data.length])
	await _verify_portal_signs(world)
	if failures==0:
		print("CRACKSHOT TUNNEL PASS: playable mountain crossing, portals, blocking roof, firm deck, flush road welds and paint, fitted portal returns and grounded cap rims")
	player.queue_free()
	world.queue_free()
	await process_frame
	await physics_frame
	quit(0 if failures==0 else 1)
