extends SceneTree

const WORLD = preload("res://scripts/open_world.gd")
const TUNNEL = preload("res://scripts/frontier_tunnels.gd")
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

func _run() -> void:
	var world := WORLD.new()
	root.add_child(world)
	print("MOUNTAIN BORES ",world._tunnels.size())
	expect(world._tunnels.size()>=3,"mountain roads get multiple real, measured crossings")
	if world._tunnels.is_empty():
		quit(1)
		return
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
	if failures==0:
		print("CRACKSHOT TUNNEL PASS: playable mountain crossing, portals, blocking roof, firm deck, fitted portal returns and grounded cap rims")
	player.queue_free()
	world.queue_free()
	await process_frame
	await physics_frame
	quit(0 if failures==0 else 1)
