extends SceneTree
const FortressWall = preload("res://scripts/fortress_wall.gd")
# X=40 intersects the recessed climb bay's apron above the perimeter.
# Sample the unmodified shell separately from that intentional overlap.
const SHELL_X := 39.0
const CLIMB_BAY_X := 40.0
const Prop = preload("res://scripts/arena_prop.gd")
const Player = preload("res://scripts/player.gd")
const Turret = preload("res://scripts/fortress_turret.gd")
var errors := 0

func _initialize() -> void:
	call_deferred("_run")

func verdict(yes:bool, key:String) -> void:
	if not yes:
		errors += 1
		printerr("FORTRESS FAIL ",key)

func _settle(n: int) -> void:
	for i in n:
		await physics_frame

func _floor(host: Node3D) -> StaticBody3D:
	var node := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(128,0.2,128)
	c.shape = box
	node.add_child(c)
	host.add_child(node)
	node.position = Vector3(0,-0.1,0)
	return node

func _wall(holder: Node3D,state:Dictionary) -> FortressWall:
	var wall := FortressWall.new()
	wall.build(holder,Vector2(-64,-FortressWall.HALF-58.0),Vector2(128,128),Vector2.ZERO,6,func(_p:Vector2)->float: return 0.0,state)
	return wall

func hit(host:Node3D,x:float,y:float) -> Object:
	return host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,y,-32),Vector3(x,y,-61),1)).get("collider")

func _blast(at: Vector3,radius: float,amount: float) -> int:
	var count := 0
	for panel: Node in get_nodes_in_group(&"arena_breach"):
		count += panel.blast_at(at,radius,amount)
	return count

func _run() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var state := {}
	var wall := _wall(holder,state)
	await _settle(2)
	var edge_z := -58.0
	verdict(absf(pow(FortressWall.SIDE/1609.344,2)-0.125)<0.000001 and FortressWall.HEIGHT>50.0,
		"one-eighth-square-mile sides and a 164-foot perimeter")
	verdict(wall.cells.size()>200 and wall.activated_bays==0 and wall.get_child_count()<155,"intact shell batches hundreds of logical bays without spawning their fracture objects")
	verdict(hit(holder,64,1.2) is AnimatableBody3D and hit(holder,SHELL_X,1.2)==wall and hit(holder,SHELL_X,49.4)==wall and hit(holder,SHELL_X,50.4)==null,
		"closed lift shutter and full-height wall collision match the geometry")
	var apron := hit(holder,CLIMB_BAY_X,50.4)
	verdict(hit(holder,CLIMB_BAY_X,1.2)==wall and is_instance_valid(apron)
		and apron.name==&"FortressCatwalk" and hit(holder,CLIMB_BAY_X,51.15)==null,
		"climb bay has a solid upper apron and a clear crest rather than a phantom wall")
	var centers: Array[Vector3] = []
	for cell: Dictionary in wall.cells:
		if cell.row==0 and float(cell.at.x)<52.0:
			centers.append(cell.at)
	var offsets := Vector3(0,-0.32,0.09)
	var tutorial := Prop.new()
	holder.add_child(tutorial)
	tutorial.position = Vector3(-24,0.705,-48)
	tutorial.setup(Vector3(2.70,1.79,0.19),StandardMaterial3D.new(),Color.WHITE,true,46.0)
	var predicted: Array[int] = []
	var actual: Array[int] = []
	for tier in 4:
		if tier>0:
			tutorial.restore()
			await _settle(2)
		tutorial.damage_at(30.0,tutorial.global_position+offsets,0.0,tier)
		predicted.append(tutorial.broken_cell_count)
		var point := centers[tier*3]+offsets
		verdict(wall.damage_at(30.0,point,0.0,tier),"normal projectile expands and fractures a local bay")
		var pane := hit(holder,point.x,1.45) as StaticBody3D
		if is_instance_valid(pane) and pane is Prop:
			actual.append(pane.broken_cell_count)
		else:
			for data: Dictionary in wall.cells:
				if data.at==centers[tier*3] and is_instance_valid(data.panel):
					var local_panel: StaticBody3D = data.panel
					actual.append(local_panel.broken_cell_count)
					var shard: RigidBody3D = local_panel.debris.get_child(0)
					verdict(shard.get_child(0).shape is ConvexPolygonShape3D,"physical debris uses the tutorial's fitted irregular shard hull")
		await _settle(2)
		verdict(hit(holder,point.x,11.5)==wall,"tall armor directly above shot remains intact")
	verdict(actual==predicted,"all four weapon tiers exactly match tutorial @ the same local point: %s vs %s"%[actual,predicted])
	var point := centers[9]+offsets
	verdict(hit(holder,point.x,point.y)==null and hit(holder,point.x+4.6,1.2)==wall,"shot opens a usable local section and keeps nearby bays")
	var pane: StaticBody3D
	for data: Dictionary in wall.cells:
		if data.at==centers[9]:
			pane = data.panel
	verdict(is_instance_valid(pane) and pane.debris.get_child_count()==actual[3],"shot produces every visible piece as real debris")
	var elevated := centers[9]+Vector3(0,FortressWall.ROW_HEIGHT*3.0,0)
	verdict(wall.damage_at(46.0,elevated,0.0,0),"an upstairs hit also fractures locally")
	var loft: float = INF
	var fragment: RigidBody3D
	for data: Dictionary in wall.cells:
		if data.at.distance_squared_to(elevated)<0.0001 and is_instance_valid(data.panel):
			fragment = data.panel.debris.get_child(0)
			loft = fragment.global_position.y
	_floor(holder).position = Vector3(48,-0.1,-58)
	await _settle(220)
	verdict(is_instance_valid(fragment) and fragment.global_position.y<loft-2.0 and fragment.global_position.y>-0.35,"new fragments fall and settle on the world floor")
	var blast_x := 31.2
	var blocked_pose := Vector3(blast_x,0.73,edge_z+0.49)
	var screen := StaticBody3D.new()
	screen.position = blocked_pose
	var screen_shape := CollisionShape3D.new()
	var screen_box := BoxShape3D.new()
	screen_box.size = Vector3(3.10,3.10,0.08)
	screen_shape.shape = screen_box
	screen.add_child(screen_shape)
	holder.add_child(screen)
	await _settle(2)
	var blocked := _blast(Vector3(blast_x,0.73,edge_z+0.86),1.44,190.0)
	screen.queue_free()
	await _settle(3)
	var exposed := _blast(Vector3(blast_x,0.73,edge_z+0.43),1.44,190.0)
	verdict(blocked==0 and exposed>=3 and exposed<60,"tutorial grenade occlusion and localized convex fragments applied to exterior wall")
	verdict(hit(holder,47,11.2)==wall,"blast does not erase the perimeter")
	# Impact the join between untouched bays: both sides have to clear, but
	# the upper wall and adjacent face must keep their normal collision.
	var seam := 64.0-FortressWall.GATE_HALF-FortressWall.STEP*16.0
	verdict(hit(holder,seam-.28,.9)==wall and hit(holder,seam+.28,.9)==wall,
		"assault lane begins with solid untouched bays")
	for action: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"jump",&"crouch",&"sprint",&"dash"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var rider := Player.new()
	root.add_child(rider)
	rider.reset_player(Vector3(seam,.08,edge_z+8.0))
	rider.set_traversal_mode(&"motorcycle")
	var impacts: Array[float] = []
	rider.motorcycle_impact.connect(func(speed: float) -> void: impacts.append(speed))
	await _settle(15)
	verdict(rider.use_traversal(),"rider mounts outside the perimeter")
	Input.action_press(&"move_forward")
	for i in 115:
		await _settle(1)
		if rider.global_position.z<edge_z-1.0:
			break
	Input.action_release(&"move_forward")
	verdict(rider.global_position.z<edge_z-1.0 and impacts.size()==1,
		"real rider crosses two streamed bays in one impact: %s / %s" % [rider.global_position,impacts])
	rider.queue_free()
	await _settle(2)
	verdict(hit(holder,seam-.28,.9)==null and hit(holder,seam+.28,1.75)==null
		and hit(holder,seam+4.0,1.0)==wall and hit(holder,seam+.30,4.0)==wall,
		"seam aperture clears a rider while adjoining and overhead armor stays solid: %s %s %s %s" % [hit(holder,seam-.28,.9),hit(holder,seam+.28,1.75),hit(holder,seam+4.0,1.0),hit(holder,seam+.30,4.0)])
	var stress := 0
	for cell: Dictionary in wall.cells:
		if cell.row>=3 and cell.row<=13 and int(cell.row)%2==1 and float(cell.at.x)>8.0 and float(cell.at.x)<44.0:
			wall.damage_at(56.0,cell.at+offsets,0.0,3)
			stress += 1
			if stress%5==0:
				await _settle(1)
		if stress>=60:
			break
	await _settle(3)
	var live_fragments := 0
	for ref: WeakRef in Prop._stream_debris:
		if is_instance_valid(ref.get_ref()):
			live_fragments += 1
	verdict(stress>=55 and wall.activated_bays<=8 and live_fragments<=48,"repeatedly shooting 60 distinct bays retains a strict budget")
	verdict(hit(holder,point.x,point.y)==null and hit(holder,SHELL_X,49.4)==wall,"evicting first fracture preserves exact hole and untouched upper wall")
	wall.queue_free()
	await _settle(3)
	for turret in get_nodes_in_group(&"crackshot_target"):
		turret.queue_free()
	await _settle(3)
	wall = _wall(holder,state)
	await _settle(3)
	verdict(hit(holder,point.x,point.y)==null and hit(holder,47,11.2)==wall,"exact shard gaps survive unload and reconstruction")
	var turret := Turret.new()
	turret.setup("test/turret",state)
	holder.add_child(turret)
	_floor(holder)
	var player := CharacterBody3D.new()
	player.set_script(preload("res://tests/fortress_target.gd"))
	holder.add_child(player)
	player.position = Vector3(8,0,0)
	var blocker := StaticBody3D.new()
	holder.add_child(blocker)
	var cover := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5,2.8,4)
	cover.shape = box
	blocker.position = Vector3(4,1.4,0)
	blocker.add_child(cover)
	var head := turret.get_node("TraversingPulseHead") as Node3D
	var cowl := head.get_node("IdleCowl") as Node3D
	var shoulder := cowl.get_node("LeftBrace") as Node3D
	var elbow := shoulder.get_node("Elbow") as Node3D
	await _settle(3)
	var idle_head_pose := head.transform
	var sweep_min := cowl.rotation.y
	var sweep_max := cowl.rotation.y
	var elbow_min := elbow.rotation.y
	var elbow_max := elbow.rotation.y
	for i in 7:
		await _settle(6)
		sweep_min = minf(sweep_min,cowl.rotation.y)
		sweep_max = maxf(sweep_max,cowl.rotation.y)
		elbow_min = minf(elbow_min,elbow.rotation.y)
		elbow_max = maxf(elbow_max,elbow.rotation.y)
	verdict(player.health==100.0,"LOS is occluded by cover")
	verdict(sweep_max-sweep_min>0.05 and elbow_max-elbow_min>0.02 and head.transform.is_equal_approx(idle_head_pose),"idle cowl and articulated braces sweep without moving the gameplay head")
	blocker.queue_free()
	await _settle(44)
	verdict(player.health<100.0 and turret.pulse_count>0,"open line lets sentry damage a nearby player")
	verdict(is_zero_approx(cowl.rotation.y) and is_zero_approx(elbow.rotation.y),"decorative idle animation settles during existing active presentation")
	var barrel_ray := PhysicsRayQueryParameters3D.create(head.to_global(Vector3(0,.08,-1.83)),head.to_global(Vector3(0,.08,-1.18)),1)
	verdict(head.has_node("PulseReceiver") and head.has_node("LuminousEmitter") and holder.get_world_3d().direct_space_state.intersect_ray(barrel_ray).get("collider")==turret,"hostile emitter has a distinct receiver and collision updated with its aiming")
	turret.take_damage(200.0)
	var until: float = player.health
	await _settle(49)
	verdict(player.health==until and not turret.enabled and turret.collision_layer==0,"destroyed turret never fires again")
	var reloaded := Turret.new()
	reloaded.setup("test/turret",state)
	holder.add_child(reloaded)
	verdict(not reloaded.enabled and reloaded.health==0.0,"turret defeat persists")
	if errors==0:
		print("FORTRESS DEFENSES PASS: gate, localized breach, persistent wall and turret, genuine line-of-sight")
	quit(0 if errors==0 else 1)
