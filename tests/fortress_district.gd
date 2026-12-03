extends SceneTree

const District = preload("res://scripts/fortress_district.gd")
const Player = preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, message: String) -> void:
	if not ok:
		printerr("CRACKSHOT DISTRICT FAIL: ",message)
		failures += 1

func _ray(a: Vector3,b: Vector3,for_world: Node3D) -> Dictionary:
	return for_world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1))

func _frames(frames: int) -> void:
	for i in frames:
		await physics_frame

func _run() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var tile_origin := Vector2(-1728,384)
	var terrain := StaticBody3D.new()
	terrain.position = Vector3(64,-.25,-64)
	terrain.collision_layer = 1
	var support := BoxShape3D.new()
	support.size = Vector3(136,.50,136)
	var cs := CollisionShape3D.new()
	cs.shape = support
	terrain.add_child(cs)
	holder.add_child(terrain)
	var center := Vector2(-2000,700)
	var extent := Vector2(128,128)
	District.new().build(holder,tile_origin,extent,center,0,func(_q: Vector2)->float: return 0.0)
	var district := holder.get_node_or_null("FortressDistrict")
	_expect(is_instance_valid(district),"standard tile builds a district")
	if not is_instance_valid(district):
		quit(1)
		return
	_expect(int(district.get_meta(&"fortress_shape_count"))<=150,"physics complexity stays bounded per tile")
	var meshes := 0
	for child in district.get_children():
		meshes += int(child is MultiMeshInstance3D or child is MeshInstance3D)
	_expect(meshes>=7 and meshes<=8,"architecture and paving are instanced into eight or fewer major draws")
	await _frames(2)
	var spawn := District.spawn_points(tile_origin,extent,center,0)
	_expect(spawn.size()==8,"a full district tile exposes eight named encounter slots")
	for p: Vector2 in spawn:
		var at := p-tile_origin
		var point := Vector3(at.x,1.0,-at.y)
		_expect(_ray(point-Vector3.RIGHT*.7,point+Vector3.RIGHT*.7,holder).is_empty(),"encounter spawn clear of solid structures")
	var chapel := 64.0-128.0*.247
	var tower_z := -64.0-128.0*.247
	var barracks_z := -64.0+128.0*.247
	_expect(_ray(Vector3(chapel,1.11,barracks_z-10),Vector3(chapel,1.11,barracks_z+10),holder).is_empty(),"both barracks doors are clear")
	_expect(not _ray(Vector3(chapel+2,1.11,barracks_z-12),Vector3(chapel+2,1.11,barracks_z-5),holder).is_empty(),"barracks facade has a fitted blocking wall")
	_expect(not _ray(Vector3(chapel,15,barracks_z),Vector3(chapel,0,barracks_z),holder).is_empty(),"barracks roof and floor are physical")
	_expect(not _ray(Vector3(chapel,12,tower_z),Vector3(chapel,0,tower_z),holder).is_empty(),"lookout has a solid platform or canopy")
	for action: String in ["move_forward","move_back","move_left","move_right","sprint","jump","crouch","dash"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var player = Player.new()
	holder.add_child(player)
	player.global_position = Vector3(chapel,.06,tower_z+20.0)
	player.active = true
	await _frames(4)
	Input.action_press(&"move_forward")
	await _frames(203)
	Input.action_release(&"move_forward")
	_expect(player.global_position.y>4.69 and player.global_position.z<tower_z+4.12,"real first-person player can walk up tower ramp onto platform")
	player.queue_free()
	for to_remove in [holder,district]:
		if is_instance_valid(to_remove):
			to_remove.queue_free()
	await process_frame
	var cross := Node3D.new()
	root.add_child(cross)
	var gap := tile_origin+Vector2(95.616,32.384)
	District.new().build(cross,tile_origin,extent,gap,0,func(_q: Vector2)->float: return 0.0)
	await _frames(2)
	for offset: float in [-10.0,0.0,10.0]:
		_expect(_ray(Vector3(95.6+offset,.9,0),Vector3(95.6+offset,.9,-128),cross).is_empty(),"north-south fortress gate axis has 22 m clearance")
		_expect(_ray(Vector3(0,.9,-32.4+offset),Vector3(128,.9,-32.4+offset),cross).is_empty(),"east-west fortress gate axis has 22 m clearance")
	_expect(District.build_bounds(Vector2(-2100,590),Vector2(128,128),Vector2.ZERO).size==Vector2.ZERO,"unrelated terrain does not build fortress geometry")
	cross.queue_free()
	await process_frame
	for variation in 11:
		var sample := Node3D.new()
		root.add_child(sample)
		District.new().build(sample,tile_origin,extent,center,variation,func(p: Vector2)->float: return (p.x+p.y)*.014)
		var local := sample.get_node("FortressDistrict")
		_expect(int(local.get_meta(&"fortress_shape_count"))<=150,"shape budget holds for plan variation %d"%variation)
		sample.queue_free()
		await process_frame
	await process_frame
	if failures==0:
		print("CRACKSHOT DISTRICT PASS: per-tile budgets, clear spawns, enterable barracks, walkable tower and open cardinal gates")
	quit(int(failures!=0))
