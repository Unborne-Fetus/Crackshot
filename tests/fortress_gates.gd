extends SceneTree
const WALL = preload("res://scripts/fortress_wall.gd")
const GATE = preload("res://scripts/fortress_gate.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const PLAYER = preload("res://scripts/player.gd")
var misses := 0

class SensorProbe extends Node3D:
	var active := true

func _initialize() -> void:
	call_deferred("_run")

func expect(ok:bool,label:String) -> void:
	if not ok:
		misses += 1
		printerr("FORTRESS GATES FAIL: ",label)

func _settle(frames:int) -> void:
	for i in frames:
		await physics_frame

func _cross(gate:Node3D,y:float,x:float=0.0) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(gate.to_global(Vector3(x,y,-4)),
		gate.to_global(Vector3(x,y,4)),1)
	return root.world_3d.direct_space_state.intersect_ray(query)

func _run() -> void:
	var hall := WALL.HALF
	var gates: Array[Node3D] = []
	var loaded: Dictionary = {}
	for gate_point:Vector2 in [Vector2(0,-hall),Vector2(0,hall),Vector2(-hall,0),Vector2(hall,0)]:
		# Load both neighbor tiles to prove the gate is not both spawned and
		# physically duplicated when the entrance is centered on a tile edge.
		for aside:Vector2 in [Vector2.ZERO,Vector2(-.01,-.01)]:
			var origin := ((gate_point+aside)/64.0).floor()*64.0
			if loaded.has(origin):
				continue
			loaded[origin]=true
			var tile := Node3D.new()
			tile.position=Vector3(origin.x,0,-origin.y)
			root.add_child(tile)
			WALL.new().build(tile,origin,Vector2.ONE*64.0,Vector2.ZERO,7,func(_q:Vector2)->float:return 0.0,{})
			for child:Node in tile.get_children():
				if child is GATE:
					gates.append(child)
	expect(gates.size()==4,"all four cardinal entrances have one tile-owned module")
	var probe := SensorProbe.new()
	probe.position=Vector3(0,25,0)
	root.add_child(probe)
	probe.add_to_group(&"player")
	await _settle(4)
	for i in gates.size():
		var gate:Node3D=gates[i]
		var signs := gate.find_children("*","Label3D",true,false)
		expect(signs.size()==2,"both gate fascia faces have labels")
		for n: Node in signs:
			var label := n as Label3D
			var safe_area: Vector2 = label.get_meta(&"sign_safe_area",Vector2.ZERO)
			var measured := SignFit.dimensions(label)
			expect(safe_area.is_equal_approx(Vector2(7.05,.82)) and measured.x<=safe_area.x+.001 and measured.y<=safe_area.y+.001,"outlined fascia text stays above brass trim")
		var sign_dir := -1.0 if i%2==0 else 1.0
		expect(_cross(gate,1.4).get("collider")==gate._leaf,"side %d closed shutter blocks sight/shots"%i)
		expect(_cross(gate,14.0).get("collider")==gate._frame,"side %d tall entrance includes a solid lintel"%i)
		expect(gate.find_children("*","MultiMeshInstance3D",true,false).size()==3,
			"side %d gate art and indicators use three batches"%i)
		probe.global_position=gate.to_global(Vector3(0,1,sign_dir*(GATE.OPEN_DEPTH-1.0)))
		await _settle(13)
		expect(_cross(gate,1.4).is_empty() and _cross(gate,6.0).is_empty() and gate._light_state==2,
			"side %d approach raises actual shutter collider in under a quarter second"%i)
		probe.global_position=gate.to_global(Vector3(11.1,1,0))
		probe.active=false
		await _settle(205)
		expect(_cross(gate,1.4).is_empty(),"side %d player in aperture prevents crushing"%i)
		probe.global_position=Vector3(0,25,0)
		probe.active=true
		if i==0:
			var guard := CharacterBody3D.new()
			guard.collision_layer=2
			guard.collision_mask=0
			guard.position=gate.to_global(Vector3(4,1.1,0))
			var collider := CollisionShape3D.new()
			collider.shape=CapsuleShape3D.new()
			guard.add_child(collider)
			root.add_child(guard)
			await _settle(205)
			expect(_cross(gate,1.4).is_empty(),"a second body in the shutter's sweep also stops closing")
			guard.queue_free()
		await _settle(205)
		expect(_cross(gate,1.4).get("collider")==gate._leaf and gate._light_state==0,
			"side %d shutter closes and becomes solid after clearing entrance"%i)
	# Use the actual controller to cross the reoriented gate without
	# triggering it out of band or suppressing any collision at the waypoint.
	probe.queue_free()
	await _settle(3)
	var ground := StaticBody3D.new()
	var floor_node := CollisionShape3D.new()
	var floor_s := BoxShape3D.new()
	floor_s.size=Vector3(670,1,670)
	floor_node.shape=floor_s
	ground.add_child(floor_node)
	ground.position.y=-.5
	root.add_child(ground)
	for action:StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var agent := PLAYER.new()
	agent.position=Vector3(0,.085,hall+18.0)
	root.add_child(agent)
	await _settle(6)
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await _settle(185)
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	expect(agent.position.z<hall-6.0 and absf(agent.position.y)<.2,
		"actual player sprints from the road through the automatic shutter and onto the inner road")
	agent.reset_player(Vector3(0,.08,hall+36.0))
	agent.set_traversal_mode(&"motorcycle")
	await _settle(210)
	expect(agent.use_traversal(),"actual motorcycle mounts before the approach")
	agent.velocity = Vector3.FORWARD*PLAYER.MOTORCYCLE_SPEED
	Input.action_press(&"move_forward")
	var slowest := PLAYER.MOTORCYCLE_SPEED
	for i in 44:
		await _settle(1)
		slowest = minf(slowest,agent.motorcycle_speed())
		if agent.position.z<hall-6.0:
			break
	Input.action_release(&"move_forward")
	expect(agent.position.z<hall-6.0 and slowest>PLAYER.MOTORCYCLE_SPEED*.98,
		"full-speed motorcycle crosses the initially closed shutter without losing speed: %.1f m/s at %.2f" % [slowest,agent.position.z-hall])
	if misses==0:
		print("FORTRESS GATES PASS: four streamed shutters, solid lintels, bidirectional sensors, occupancy safety, real sprint traversal")
	quit(int(misses>0))
