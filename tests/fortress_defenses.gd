extends SceneTree
const FortressWall = preload("res://scripts/fortress_wall.gd")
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
	wall.build(holder,Vector2(-64,-850),Vector2(128,128),Vector2.ZERO,6,func(_p:Vector2)->float: return 0.0,state)
	return wall

func hit(host:Node3D,x:float,y:float) -> Object:
	return host.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,y,-32),Vector3(x,y,-61),1)).get("collider")

func _run() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var state := {}
	var wall := _wall(holder,state)
	await _settle(2)
	var edge_z := -850.0 + FortressWall.HALF
	verdict(wall.cells.size()>45 and wall.cells.size()<130,"a single batch of local wall cells, not whole mile")
	verdict(hit(holder,64,1.2)==null and hit(holder,40,1.2)==wall,"17m real gate opening flanked by wall")
	var before := wall.wall_count
	verdict(wall.damage_at(165.0,Vector3(40,1.2,edge_z),0.8,2),"projectile uses normal breach interface")
	await _settle(2)
	verdict(hit(holder,40,1.2)==null and hit(holder,35,1.2)==wall and hit(holder,40,4.8)==wall,"only local lower panel absent")
	verdict(wall.wall_count==before-1,"neighbor armor preserved")
	var blasted := wall.blast_at(Vector3(34,1.25,edge_z),1.44,190.0)
	verdict(blasted>=1 and blasted<=3,"grenade breach removes only nearby panels")
	await _settle(2)
	verdict(hit(holder,30,1.2)==wall,"blasting does not erase the perimeter")
	wall.queue_free()
	await _settle(3)
	for turret in get_nodes_in_group(&"crackshot_target"):
		turret.queue_free()
	await _settle(3)
	wall = _wall(holder,state)
	await _settle(3)
	verdict(hit(holder,40,1.2)==null and hit(holder,30,1.2)==wall,"destroyed wall survives unload/reload")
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
	await _settle(42)
	verdict(player.health==100.0,"LOS is occluded by cover")
	blocker.queue_free()
	await _settle(44)
	verdict(player.health<100.0 and turret.pulse_count>0,"open line lets sentry damage a nearby player")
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
