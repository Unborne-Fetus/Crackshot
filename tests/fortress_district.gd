extends SceneTree

const Chamfer = preload("res://scripts/field_chamfer.gd")
const World = preload("res://scripts/open_world.gd")
const District = preload("res://scripts/fortress_district.gd")
const Outpost = preload("res://scripts/frontier_outposts.gd")
const SignFit = preload("res://scripts/physical_sign_fit.gd")
const Player = preload("res://scripts/player.gd")
const Guard = preload("res://scripts/enemy.gd")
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

func _ground(_q: Vector2) -> float:
	return 0.0

func _check_street_frontage() -> void:
	for style in 6:
		var frontage := District.new()
		frontage._street_frontage(17.0,12.0,1.0,style)
		var clad_faces := 0
		var sloped := 0
		var elements := 0
		for batch: Array in frontage._parts:
			for pose: Transform3D in batch:
				var span := pose.basis.get_scale()
				elements += 1
				_expect(absf(pose.origin.x)-span.x*.5>17.0*.24*.5,
					"detail leaves the through-lane clear at the narrowest frontage")
				if pose.origin.y<2.4:
					_expect(pose.origin.z+span.z*.5<12.45,
						"ground-level trim never masquerades as a protruding solid")
					clad_faces += int(span.y>1.0 and span.z<.10 and span.x>3.0)
				else:
					_expect(pose.origin.y-span.y*.5-absf(pose.basis.z.y)*.5>2.86,
						"sloped canopies leave the entire pedestrian space overhead")
				sloped += int(absf(pose.basis.z.y)>.12)
		_expect(frontage._colliders.is_empty() and frontage._roof_guards.is_empty(),
			"new street-level cladding doesn't change terrain collision or AI")
		_expect(clad_faces==2 and sloped==2 and elements<=16,
			"both bays have an inlaid face and sloped canopy within a bounded visual tally")

func _check_east_plaza() -> void:
	var world := World.new()
	world.expansion_mode = 1
	root.add_child(world)
	var point := District.EAST_PLAZA_MARK
	var key := world._cell(point)
	var origin := world._origin(key)
	var extent := world._cell_extent(key)
	var center := world.site_map(District.EAST_PLAZA_FORT)
	_expect(key==Vector2i(36,53) and center.distance_to(Vector2(-640,6812))<.01,
		"the marked plaza is in the expected live city tile")
	var holder := Node3D.new()
	root.add_child(holder)
	holder.position = world._world(origin)
	District.new().build(holder,origin,extent,center,District.EAST_PLAZA_FORT,world._rendered_height)
	var district := holder.get_node("FortressDistrict")
	var rows: Array = district.get_meta(&"east_plaza_islands",[])
	_expect(rows.size()==4,"all four short-parcel islands fit the actual terrain and street grid")
	_expect(not rows.any(func(r: Rect2)->bool:return r.has_point(point)),
		"the exact report/standing position remains clear")
	await _frames(2)
	for row: Rect2 in rows:
		var at := row.get_center()
		var floor := world._rendered_height(at)
		var hit := _ray(world._world(at,floor+5.0),world._world(at,floor+.21),holder)
		_expect(not hit.is_empty(),"each island is visibly backed by solid geometry")
	for at: Vector2 in [point,Vector2(-422,6831),Vector2(-385,6848),Vector2(-387,6812)]:
		var floor := world._rendered_height(at)
		_expect(_ray(world._world(at,floor+2.45),world._world(at,floor+.25),holder).is_empty(),
			"reported position, the two service alleys, and arterial remain clear")
	holder.free()
	world.free()

func _run() -> void:
	await _check_east_plaza()
	_check_street_frontage()
	var sign_holder := Node3D.new()
	root.add_child(sign_holder)
	var outpost := Outpost.new()
	outpost._place=sign_holder
	outpost._sign(Vector3.ZERO,"OXYGEN / EXCHANGE",.009,Vector2(2.96,.44))
	outpost._sign(Vector3.UP,"REPAIR / 01",.012,Vector2(3.9,.40))
	for child in sign_holder.get_children():
		var label := child as Label3D
		var area: Vector2 = label.get_meta(&"sign_safe_area")
		var size: Vector2 = SignFit.dimensions(label)
		_expect(size.x<=area.x+.001 and size.y<=area.y+.001,"outpost caption fits its assigned area")
	sign_holder.queue_free()
	var profile := Chamfer.make()
	_expect(profile.get_faces().size()==44*3 and profile.get_aabb().size.is_equal_approx(Vector3.ONE),
		"softened profile keeps bounded 44-triangle geometry and full collider bounds")
	var normals: PackedVector3Array = profile.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var angled := 0
	for n: Vector3 in normals:
		angled += int(absf(n.x)>.12 and absf(n.y)>.12)
	_expect(angled>=6,"visible bevels have genuine diagonal normals, not just flat-colored faces")
	var holder := Node3D.new()
	root.add_child(holder)
	var tile := Vector2(-1728,384)
	var extent := Vector2(128,128)
	var center := tile + Vector2(-110,170)
	var terrain := StaticBody3D.new()
	terrain.position = Vector3(64,-.25,-64)
	terrain.collision_layer = 1
	var support := BoxShape3D.new()
	support.size = Vector3(136,.50,136)
	var cs := CollisionShape3D.new()
	cs.shape = support
	terrain.add_child(cs)
	holder.add_child(terrain)
	var builder := District.new()
	builder.build(holder,tile,extent,center,0,_ground)
	var district := holder.get_node_or_null("FortressDistrict")
	_expect(is_instance_valid(district),"standard tile builds a district")
	if not is_instance_valid(district):
		quit(1)
		return
	_expect(int(district.get_meta(&"fortress_shape_count"))<=1380,"physics complexity stays bounded per tile: %d"%int(district.get_meta(&"fortress_shape_count")))
	_expect(float(district.get_meta(&"fortress_coverage"))>.32,"building footprints cover nearly half the tile")
	_expect(int(district.get_meta(&"fortress_story_count"))>=4,"mixed-use blocks include taller multistory towers")
	# The outdoor cleanup removed non-functional district captions.
	# Outpost wayfinding above still uses its original measured fit.
	_expect(district.find_children("*","Label3D",true,false).is_empty(),
		"district has no decorative facade captions")
	var meshes := 0
	var quiet_facade := false
	var vertical_elevation := false
	for child in district.get_children():
		meshes += int(child is MultiMeshInstance3D or child is MeshInstance3D)
		if not child is MultiMeshInstance3D:
			continue
		var batch: MultiMesh = child.multimesh
		var finish := batch.mesh.surface_get_material(0) as ShaderMaterial
		if finish!=null and is_equal_approx(float(finish.get_shader_parameter(&"architectural_scale")),.32):
			quiet_facade = true
	# The dummy renderer does not expose the MultiMesh transform buffer.
	# Inspect the exact authored transforms fed into its batched upload.
	for pose: Transform3D in builder._parts[District.FRAME]:
		var span := pose.basis.get_scale()
		vertical_elevation = vertical_elevation or (span.x<.45 and span.y>District.STORY*2 and span.z>4.0)
	_expect(quiet_facade,"district masonry and metal have their own subdued surface finish")
	_expect(vertical_elevation,"multi-storey vertical relief breaks up the district's horizontal openings")
	_expect(meshes>=7 and meshes<=12,"architecture and paving are instanced into twelve or fewer major draws")
	await _frames(2)
	var spawn := District.garrison_sockets(tile,extent,center,0,_ground)
	var elevated := 0
	var distinct := {}
	var roof_mask := District.ROOF_GUARD_MASK
	var roof_bounds := district.get_node_or_null("FortressGuardRoofBounds") as StaticBody3D
	_expect(is_instance_valid(roof_bounds) and roof_bounds.collision_layer==roof_mask and Guard.ROOF_GUARD_MASK==roof_mask,"AI exclusion is separate from player and world sight collision")
	var tested_roof := 0
	for lot: Dictionary in District._lots(District.build_bounds(tile,extent,center),center,District._plan(tile,0)):
		var at: Vector2 = lot.at
		var crown := District._tier(lot,int(lot.stories)-1)
		var y := District._deck_height(lot,_ground)+float(lot.stories)*District.STORY
		var before := Vector3(at.x-tile.x+crown.x*.31,y+4,tile.y-at.y)
		var end := before-Vector3.UP*4.15
		var ai := holder.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(before,end,roof_mask))
		_expect(ai.get("collider")==roof_bounds and not _ray(before,end,holder).is_empty(),"real rendered roof has separately filtered guard exclusion and solid player deck")
		for socket: Vector3 in spawn:
			if absf(socket.x-at.x)<=crown.x*.5 and absf(socket.z-at.y)<=crown.y*.5:
				_expect(absf(socket.y-y)>.20,"no normal or distant-stream socket on a rendered crown")
		tested_roof += 1
	_expect(tested_roof>=3,"multiple rooftop forms checked against the live garrison list")
	for p: Vector3 in spawn:
		distinct[p] = true
		elevated += int(p.y>3)
		var point := Vector3(p.x-tile.x,p.y+.85,tile.y-p.z)
		_expect(_ray(point-Vector3.RIGHT*.41,point+Vector3.RIGHT*.41,holder).is_empty(),"encounter socket clear at chest height")
		_expect(not _ray(point,point-Vector3.UP*1.03,holder).is_empty(),"encounter socket has a real floor")
	_expect(spawn.size()>=150 and distinct.size()==spawn.size() and elevated>=100,"distinct street and elevated encounter sockets")
	var routes: Array = district.get_meta(&"fortress_stairs")
	var stair: Array = routes[0]
	var stair_idx := 0
	for i in routes.size():
		if int(routes[i][3])>int(stair[3]):
			stair = routes[i]
			stair_idx = i
	_expect(int(stair[3])==25,"a 25-story skyscraper is built")
	var architecture := district.get_node("FortressArchitecture")
	_expect(architecture.get_child_count()==1 and architecture.get_child(0).shape is ConcavePolygonShape3D,
		"geometry batches into one registered collision BVH")
	var map: Vector2 = stair[0]
	var anchor := Vector3(map.x-tile.x,stair[1],tile.y-map.y)
	var rot := Basis(Vector3.UP,stair[2])
	var level_count: int = stair[3]
	var enemy := Guard.new()
	enemy.exterior_creature = true
	holder.add_child(enemy)
	enemy.active = false
	for level: int in [level_count-2,level_count-1]:
		var axis := 1.0 if level%2==0 else -1.0
		var lane := -2.17 if level%2==0 else 2.17
		var a_local := Vector3(lane,float(level)*District.STORY,axis*(District.STAIR_END+.11))
		var b_local := Vector3(lane,float(level+1)*District.STORY,-axis*(District.STAIR_END+.11))
		enemy.global_position = anchor+rot*(a_local.lerp(b_local,.60)+Vector3.UP*.18)
		await _frames(2)
		var finish := anchor+rot*(b_local+Vector3.UP*.18)
		var contact := KinematicCollision3D.new()
		var stopped: bool = enemy.test_move(enemy.global_transform,finish-enemy.global_position,contact)
		if level==level_count-1:
			_expect(stopped and contact.get_collider()==roof_bounds,"actual enemy capsule cannot cross the final ramp into the playable roof")
		else:
			_expect(not stopped or contact.get_collider()!=roof_bounds,"same capsule retains access through interior upper-floor ramps")
	enemy.queue_free()
	await _frames(2)
	var lot := District._lots(District.build_bounds(tile,extent,center),center,District._plan(tile,0))[stair_idx]
	var local_x := float(lot.w)*.30
	var front := float(lot.d)*.5
	_expect(_ray(anchor+rot*Vector3(0,1.3,front+1),anchor+rot*Vector3(0,1.3,front-1),holder).is_empty(),"tower has a working front door")
	_expect(not _ray(anchor+rot*Vector3(local_x,1.3,front+1),anchor+rot*Vector3(local_x,1.3,front-1),holder).is_empty(),"tower facade is physically solid")
	for i in range(1,level_count+1):
		var point := anchor+rot*Vector3(District._tier(lot,i-1).x*.34,District.STORY*float(i),0)
		_expect(not _ray(point+Vector3.UP*.3,point-Vector3.UP*.28,holder).is_empty(),"each upper floor is individually solid")
	for action: String in ["move_forward","move_back","move_left","move_right","sprint","jump","crouch","dash"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var player = Player.new()
	holder.add_child(player)
	var a := Vector3(-2.17,.07,District.STAIR_END+1.2)
	player.global_position = anchor+rot*a
	player.rotation.y = float(stair[2])
	player.active = true
	await _frames(4)
	# Use input (not teleporting) through all 25 alternating ramp flights.
	var visited := 0
	for level in level_count:
		var forwards := level%2==0
		var key := &"move_forward" if forwards else &"move_back"
		Input.action_press(key)
		var frames := 0
		var dest := -8.70 if forwards else 8.70
		while frames<340:
			var local: Vector3 = rot.transposed()*(player.global_position-anchor)
			if (local.z<=dest if forwards else local.z>=dest):
				break
			await _frames(1)
			frames += 1
		Input.action_release(key)
		var w: Vector3 = rot.transposed()*(player.global_position-anchor)
		if w.y< float(level+1)*District.STORY-.09:
			_expect(false,"real player climbs floor %d without jumping: "%[level+1]+str(w))
			break
		visited += 1
		if level==level_count-1:
			break
		var sidestep := &"move_right" if forwards else &"move_left"
		Input.action_press(sidestep)
		for _frame in 110:
			var local: Vector3 = rot.transposed()*(player.global_position-anchor)
			if (local.x>=2.10 if forwards else local.x<=-2.10):
				break
			await _frames(1)
		Input.action_release(sidestep)
		await _frames(7)
	_expect(visited==level_count,"ground-to-roof traversal reaches every real floor")
	player._step_audio.stop()
	player._step_audio.stream = null
	player.queue_free()
	holder.queue_free()
	await process_frame
	var cross := Node3D.new()
	root.add_child(cross)
	var gate := tile+Vector2(95.616,32.384)
	District.new().build(cross,tile,extent,gate,0,_ground)
	await _frames(2)
	for offset: float in [-10.0,0.0,10.0]:
		_expect(_ray(Vector3(95.6+offset,.9,0),Vector3(95.6+offset,.9,-128),cross).is_empty(),"north-south fortress gate axis is clear")
		_expect(_ray(Vector3(0,.9,-32.4+offset),Vector3(128,.9,-32.4+offset),cross).is_empty(),"east-west fortress gate axis is clear")
	_expect(District.build_bounds(Vector2(-2100,590),Vector2(128,128),Vector2.ZERO).size==Vector2.ZERO,"unrelated terrain does not build fortress geometry")
	cross.queue_free()
	await process_frame
	var frontier := Node3D.new()
	root.add_child(frontier)
	preload("res://scripts/frontier_outposts.gd").new().build(frontier,0,"ROOF PROBE","village",Color.WHITE,_ground)
	await _frames(2)
	var village_bay := Vector3(22,6.86,-18)
	var village_span := Vector3(7.0,6.75,-9.0)
	var village_space := frontier.get_world_3d().direct_space_state
	for probe: Vector3 in [village_bay,village_span]:
		var guard_hit := village_space.intersect_ray(PhysicsRayQueryParameters3D.create(probe+Vector3.UP*5,probe-Vector3.UP*.05,roof_mask))
		_expect((not guard_hit.is_empty())==(probe==village_bay),"service-bay rooftop denies guards but central upper span remains open")
		_expect(not _ray(probe+Vector3.UP*.9,probe-Vector3.UP*.06,frontier).is_empty(),"frontier roof and upper span keep physical player decks")
	frontier.queue_free()
	await process_frame
	var shape_signatures := {}
	var roof_steps := 0
	for variation in 11:
		var forms := District.skyline_layout(tile,extent,center,variation,_ground)
		var mass_kinds := {}
		for data: Dictionary in forms:
			var size: Vector3 = data.size
			var at: Vector3 = data.at
			mass_kinds[Vector2i(roundi(size.x),roundi(size.z))] = true
			var distinct_color: Color = data.color
			shape_signatures[Vector4(roundf(size.x),roundf(size.y),roundf(size.z),distinct_color.r)] = true
			roof_steps += int(at.y>District.STORY*1.3)
		_expect(mass_kinds.size()>=3, "visible building footprints vary within the same block")
		var sample := Node3D.new()
		root.add_child(sample)
		District.new().build(sample,tile,extent,center,variation,func(p: Vector2)->float: return (p.x+p.y)*.014)
		var local := sample.get_node("FortressDistrict")
		_expect(local.find_children("*","Label3D",true,false).is_empty(),
			"plan variation %d has no decorative facade captions"%variation)
		_expect(int(local.get_meta(&"fortress_shape_count"))<=1380,"shape budget holds for plan variation %d: %d"%[variation,int(local.get_meta(&"fortress_shape_count"))])
		sample.queue_free()
		await process_frame
	_expect(shape_signatures.size()>=16 and roof_steps>=8,"borough styles have visibly distinct massing and real upper setbacks: %d, %d"%[shape_signatures.size(),roof_steps])
	_expect(absf(pow(District.SIDE / 1609.344, 2.0)-0.125)<0.0001,"districts are one-eighth of a square mile")
	await _frames(4)
	if failures==0:
		print("CRACKSHOT DISTRICT PASS: dense playable varied 4–25 story blocks, elevated garrisons, fitted ramps and bounded per-tile geometry")
	quit(int(failures!=0))
