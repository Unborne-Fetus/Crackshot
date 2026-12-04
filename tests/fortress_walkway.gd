extends SceneTree
const WALL = preload("res://scripts/fortress_wall.gd")
const WALK = preload("res://scripts/fortress_walkway.gd")
const PLAYER = preload("res://scripts/player.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok:bool, label:String) -> void:
	if not ok:
		failures += 1
		printerr("FORTRESS CATWALK FAIL: ",label)

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _ray(a:Vector3,b:Vector3,excludes:Array[RID]=[]) -> Dictionary:
	return root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1,excludes))

func _tile(x:float,y:float) -> Node3D:
	var node := Node3D.new()
	node.position = Vector3(x,0,-y)
	root.add_child(node)
	WALL.new().build(node,Vector2(x,y),Vector2.ONE*64.0,Vector2.ZERO,0,func(_p:Vector2):return 0.0,{})
	return node

func _run() -> void:
	var wall_z := WALL.HALF
	var deck_y := WALL.HEIGHT+WALK.FREEBOARD
	var edge_z := wall_z-WALK.INSET
	# Deliberately split the north wall and its access stairs across chunks.
	for x: float in [-128,-64,0,64,128,192,256]:
		_tile(x,-300)
	# An actual east corner plus its adjoining perpendicular wing.
	_tile(256,-236)
	var ground := StaticBody3D.new()
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size=Vector3(700,1,700)
	hit.shape=shape
	ground.add_child(hit)
	ground.position.y=-0.5
	root.add_child(ground)
	await ticks(3)
	var have_deck := true
	for x: float in [-75,-64,0,36,64,128,224,WALL.HALF-1.65]:
		var at := Vector3(x,deck_y,edge_z)
		var d := _ray(at+Vector3.UP*2,at-Vector3.UP)
		have_deck = have_deck and not d.is_empty() and "FortressCatwalk" in String(d.collider.name)
		if not d.is_empty():
			have_deck = have_deck and absf(d.position.y-deck_y)<0.16
	expect(have_deck,"solid deck remains continuous over gates, between chunks and at the corner")
	var gate := _ray(Vector3(0,1.5,wall_z-2),Vector3(0,1.5,wall_z+2))
	expect(gate.get("collider") is AnimatableBody3D,"gate uses its own movable shutter beneath the independent bridge")
	var across := Vector3(WALL.HALF-WALK.INSET,deck_y,wall_z-6)
	var d := _ray(across+Vector3.UP*2,across-Vector3.UP)
	expect(not d.is_empty() and "FortressCatwalk" in String(d.collider.name),"east wing reaches the north turn without a gap")
	for action: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action): InputMap.add_action(action)
	var player := PLAYER.new()
	player.position=Vector3(138.5,.08,wall_z-WALK.ACCESS_INSET)
	root.add_child(player)
	await ticks(8)
	Input.action_press(&"move_left")
	Input.action_press(&"sprint")
	for i in 1000:
		await physics_frame
		if player.position.x<35.2:
			break
	Input.action_release(&"move_left")
	Input.action_release(&"sprint")
	expect(player.position.x<37.0 and absf(player.position.y-deck_y)<0.30,"player reaches the catwalk on foot across the two ramp seams")
	Input.action_press(&"move_back")
	await ticks(40)
	Input.action_release(&"move_back")
	expect(player.position.z>edge_z-1.3 and absf(player.position.y-deck_y)<0.32,"raised landing connects ramp to the actual wall deck without jumping")
	if failures==0:
		print("FORTRESS CATWALK PASS: connected gate and corner spans, separate lift shutter, and walkable ramp access")
	quit(int(failures>0))
