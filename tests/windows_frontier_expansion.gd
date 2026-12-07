extends SceneTree
const World = preload("res://scripts/open_world.gd")
const Atlas = preload("res://scripts/basin_atlas.gd")
const Settlements = preload("res://scripts/friendly_frontier.gd")
const Towers = preload("res://scripts/waypoint_towers.gd")
const Frontier = preload("res://scripts/frontier_waypoints.gd")
const Player = preload("res://scripts/player.gd")
const RoadsideArt = preload("res://scripts/frontier_landscape.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(result: bool, label: String) -> void:
	if not result:
		failures += 1
		printerr("WINDOWS FRONTIER FAIL: ",label)

func _verify_roadside_lights(world:World) -> void:
	# Assemble only the production corridor for these real indexed cells,
	# rather than loading another seven complete vegetation/terrain tiles.
	# Match each fixture's exact authored poses, even in shared cells.
	var verified_heads:=0
	for id:int in [11,122,182,205,206,9,64]:
		var location:Vector2=world._route_feature_positions[id]
		var cell:=world._cell(location)
		var origin:=world._origin(cell)
		var holder:=Node3D.new()
		world.add_child(holder)
		holder.position=world._world(origin)
		world._build_corridor(holder,cell,origin)
		await physics_frame
		await physics_frame
		var body:=holder.get_node_or_null("CorridorInfrastructureCollision") as StaticBody3D
		expect(is_instance_valid(body),"indexed roadside corridor has physical structures")
		if not is_instance_valid(body):
			holder.free()
			continue
		for row:Array in world._route_feature_bins[cell]:
			if int(row[3])!=id:
				continue
			var fixture:=RoadsideArt.new()
			fixture.build_feature(Vector3(location.x-origin.x,world._rendered_height(location),origin.y-location.y),row[1],row[2],id,
				func(p:Vector3)->float:return world._rendered_height(origin+Vector2(p.x,-p.z)),
				world._roadside_marker_shoulder(id))
			var size:=Vector3(.6,1.15,.6) if int(row[2])==0 else Vector3(3.1,.68,1.0)
			var matched:=0
			for solid:Array in fixture.solids:
				if not (solid[2] as Vector3).is_equal_approx(size):
					continue
				var center:Vector3=holder.to_global(solid[1])
				var found:=false
				for child:Node in body.get_children():
					var shape:=child as CollisionShape3D
					if shape!=null and shape.shape is BoxShape3D and shape.shape.size.is_equal_approx(size) and shape.global_position.distance_to(center)<.01:
						found=true
						break
				var top:=center+Vector3.UP*size.y*.5
				var hit:=world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top+Vector3.UP*.20,top-Vector3.UP*.12,1))
				expect(found and not hit.is_empty() and hit.get("collider")==body and absf(float(hit.get("position",Vector3.INF).y)-top.y)<.01,
					"native roadside light has matching authored collider and physical top at %d"%id)
				matched+=1
			expect(matched==(2 if int(row[2])==0 else 1),"each indexed fixture retains its complete set of elevated light housings")
			verified_heads+=matched
		holder.free()
		await process_frame
	expect(verified_heads==12,"twelve native roadside light heads checked")
	print("WINDOWS ROADSIDE LIGHTS: ",verified_heads," / 12 matched physical tops")

func _run() -> void:
	for action: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"jump",&"dash",&"crouch",&"sprint",&"run"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var native := World.new()
	expect(native.windows_expansion_enabled()==(OS.has_feature("windows") and not OS.has_feature("web")),
		"default map extent follows the executable platform")
	native.free()
	var core := World.new()
	core.expansion_mode = 0
	var wide := World.new()
	wide.expansion_mode = 1
	root.add_child(core)
	root.add_child(wide)
	expect(core.map_area_sq_miles()==40 and wide.map_area_sq_miles()==160 and
		is_equal_approx(wide.map_bounds().get_area()/core.map_bounds().get_area(),4.0),
		"Windows doubles each dimension, core still 40 square miles")
	for x: int in range(-40,120):
		var a := Vector2i(x,x)
		var size := wide._cell_extent(a)
		var start := wide._origin(a)
		expect(size.x>0 and size.y>0 and wide._valid_cell(a),"expanded edge cells have positive extent")
		expect(wide._cell(start+size*.5)==a,"cell center round trips at %d"%x)
		if x<119:
			expect((start+size).distance_to(wide._origin(a+Vector2i.ONE))<.004,"no tile gap at %d"%x)
		if x>=0 and x<80:
			expect(size==core._cell_extent(a) and start==core._origin(a),"original tile coordinates at %d"%x)
	for row: Array in World.POIS:
		var p: Vector2 = row[1]
		expect(wide._world(p).is_equal_approx(core._world(p)) and wide._cell(p)==core._cell(p),
			"legacy coordinates stay published: %s"%row[0])
		expect(absf(wide.height_at(p)-core.height_at(p))<.04,"legacy landmark height: %s"%row[0])
	var core_towers := Towers.new()
	var wide_towers := Towers.new()
	root.add_child(core_towers)
	root.add_child(wide_towers)
	core_towers.setup(core)
	wide_towers.setup(wide)
	var old_records := core_towers.records()
	var wide_records := wide_towers.records()
	expect(wide_records.size()==old_records.size()+Frontier.SITES.size(),"all surveyed towers are Windows-only")
	for i in old_records.size():
		expect(wide_records[i].id==old_records[i].id and wide_records[i].map.distance_to(old_records[i].map)<.01
			and not wide_records[i].frontier,"all legacy tower save keys and positions stay stable")
	var display := Atlas.new()
	display.size = Vector2(1152,648)
	display.terrain = core
	display.set_waypoints(old_records)
	expect(display._waypoints.size()==old_records.size(),"Web does not gain frontier settlements or relays")
	display.terrain = wide
	display.set_waypoints(wide_records)
	var screen := Rect2(25,25,800,800)
	var spacing: Array[Vector2] = []
	var settled := Settlements.sites()
	expect(settled.size()==7,"four more friendly stops, original three retained")
	for row: Dictionary in Settlements.sites():
		var p: Vector2 = row.position
		var cell := wide._cell(p)
		expect(not core.contains_position(wide._world(p)) and wide.contains_position(wide._world(p)),
			"settlement %s is in the Windows-only extension"%row.id)
		expect(display._map_point(display._screen(p,screen),screen).distance_to(p)<.005,
			"atlas projects the settlement into its real location")
		wide._ensure_chunk(cell)
		var holder: Node3D = wide.chunks[cell]
		expect(holder.has_node(NodePath(String(row.id))),"a streamed chunk contains %s"%row.id)
		var stop := holder.get_node_or_null(NodePath(String(row.id)))
		expect(stop!=null and stop.get_node_or_null(NodePath(String(row.role).validate_node_name()))!=null,
			"friendly places contain actual residents, not only a label")
		if is_instance_valid(stop):
			var support_count := 0
			var pavilion_count := 0
			var lantern_count := 0
			var roof_count := 0
			var fascia_count := 0
			var awning_count := 0
			for child in stop.get_children():
				var mesh := child as MeshInstance3D
				if mesh==null:
					continue
				var footing := bool(mesh.get_meta(&"settlement_footing",false))
				var pavilion: bool = mesh.get_meta(&"structure_finish",&"")==&"post"
				var lantern := bool(mesh.get_meta(&"lantern_support",false))
				var roof: bool = mesh.get_meta(&"structure_finish",&"")==&"roof"
				var fascia: bool = mesh.name==&"PavilionFascia"
				var awning: bool = mesh.name==&"BrasswaterAwning"
				if not (footing or pavilion or lantern or roof or fascia or awning):
					continue
				roof_count+=int(roof)
				fascia_count+=int(fascia)
				awning_count+=int(awning)
				if fascia:
					expect(mesh.get_child_count()==0,"decorative fascia remains non-solid")
					continue
				support_count+=int(footing)
				pavilion_count+=int(pavilion)
				lantern_count+=int(lantern)
				var bodies := mesh.find_children("*","StaticBody3D",false,false)
				expect(bodies.size()==1,"each solid support has exactly one collision body at %s"%row.id)
				if bodies.size()==1:
					var body := bodies[0] as StaticBody3D
					var shapes := body.find_children("*","CollisionShape3D",false,false)
					expect(body.collision_layer==1 and shapes.size()==1,"support has one active world collision shape")
					if shapes.size()==1:
						var collider := shapes[0] as CollisionShape3D
						var box := collider.shape as BoxShape3D
						expect(box!=null and not collider.disabled and box.size.is_equal_approx(mesh.mesh.get_aabb().size),
							"support collision fits the visible geometry")
						expect(body.position.is_zero_approx() and collider.position.is_zero_approx(),"support collider is centered in the visible mesh")
				if roof or awning:
					var lower := INF
					var bounds := mesh.mesh.get_aabb()
					for corner in 8:
						lower = minf(lower,(mesh.transform*bounds.get_endpoint(corner)).y)
					expect(lower>2.2,"overhead collision retains standing clearance")
				if footing:
					expect(is_equal_approx(absf(mesh.position.x),10.5) and is_equal_approx(absf(mesh.position.z),6.6),
						"footing remains at the corner, clear of the four central approaches")
			expect(support_count==4 and pavilion_count==4 and lantern_count==(2 if row.id=="lantern" else 0),
				"every original footing and pavilion support remains present at %s"%row.id)
			expect(roof_count==1 and fascia_count==1 and awning_count==(1 if row.id=="brasswater" else 0),
				"roof, decorative fascia and shelter awning remain present at %s"%row.id)
		expect(not wide._growth_clearance(p,20.0),"vegetation stays out of the settlement's approaches")
		var cursor := display._screen(p,display._map_rect())
		var target := display._pointer_target(cursor)
		expect(target.x>=0 and display._waypoints[target.x].friendly and not display._waypoints[target.x].unlocked,
			"friendly marker is discoverable but not an unauthorized fast-travel site")
		display._pin_at(cursor,target.x)
		var checkpoint := display.checkpoint_pin()
		display.restore_pin({})
		display.restore_pin(checkpoint)
		expect(display.navigation_pin.distance_to(p)<.01 and display.navigation_pin_title==row.name,
			"friendly navigation pin restores its name and real position")
		spacing.append(p)
	var climber := Player.new()
	root.add_child(climber)
	for row: Dictionary in Frontier.SITES:
		var id: StringName = row.id
		var p: Vector2 = row.position
		for previous: Vector2 in spacing:
			expect(p.distance_to(previous)>=1750.0,"outer sites preserve empty stretches rather than clustering")
		spacing.append(p)
		expect(core_towers.get_title(id).is_empty() and wide_towers.get_title(id)==row.title,
			"stable Windows relay is registered only on its platform")
		expect(not core.contains_position(wide._world(p)) and wide.contains_position(wide._world(p))
			and not wide._growth_clearance(p,20.0),"new relay is outside the old perimeter with a clear apron")
		expect(not wide_towers.landing(id).is_finite(),"locked relay cannot be used to travel")
		var tower_row: Dictionary = wide_towers._items[id]
		var min_height := wide._rendered_height(p)
		for x: float in [-5.2,0.0,5.2]:
			for y: float in [-11.7,0.0,11.7]:
				min_height = minf(min_height,wide._rendered_height(p+Vector2(x,y)))
		expect(tower_row.ground-min_height<3.35 and min_height>World.WATER_LEVEL+2.0,
			"tower skirt reaches the surveyed terrain without hanging over water")
		var apron := wide_towers._access_point(tower_row)
		wide_towers.update_view(apron,true)
		var structure: Node3D = wide_towers._live.get(id)
		expect(structure!=null and structure.get_node_or_null("RelayLadder")!=null and wide_towers._live.size()==1,
			"physical ladder appears only within streaming range")
		if structure==null:
			continue
		var summit := wide_towers._challenge_point(tower_row)
		expect(wide_towers._roofs.has(id) and wide_towers._roofs[id].contains_feet(summit),
			"streamed summit is a physical roof above terrain")
		wide_towers.update_summit_encounter(summit,true)
		var commander: Node = wide._commander
		expect(is_instance_valid(commander) and wide.command_arena_active(),"commander instantiated")
		if is_instance_valid(commander):
			commander.emit_signal(&"defeated")
		wide.close_command_arena()
		expect(id in wide_towers.pending_ids() and not wide_towers.landing(id).is_finite(),
			"commander defeat permits linking but does not unlock travel")
		var terminal := wide_towers._roofs[id].get_node("SummitLinkTerminal") as StaticBody3D
		if not is_instance_valid(terminal):
			expect(false,"streamed frontier rooftop has a physical terminal")
			continue
		var card:=wide_towers._roofs[id].get_node("DroppedSecurityKeycard") as Node3D
		climber.relocate_player(card.global_position)
		for _frame in 8:
			await physics_frame
		expect(wide_towers.start_terminal(climber),"each frontier guard drops a reachable card")
		climber.relocate_player(terminal.to_global(Vector3(0,.05,1.34)))
		for _frame in 8:
			await physics_frame
		expect(wide_towers.start_terminal(climber),"grounded player can start the defeated relay's handshake")
		# Advance the timed interaction deterministically for each of the
		# surveyed sites; the dedicated relay fixture covers frame timing.
		for gate in Towers.TERMINAL_GATES.size():
			wide_towers._tick_terminal(Towers.TERMINAL_SECONDS,climber)
			expect(wide_towers.start_terminal(climber),"the live summit terminal accepts its prompted confirmation")
		wide_towers._tick_terminal(Towers.TERMINAL_SECONDS,climber)
		expect(id not in wide_towers.pending_ids() and wide_towers.landing(id).is_finite(),
			"finishing the terminal handshake unlocks the actual landing")
	climber.free()
	wide_towers.set_unlocked(wide_towers.unlocked_ids())
	expect(wide_towers.unlocked_ids().size()==Frontier.SITES.size(),"all surveyed relay IDs survive normal save restore")
	wide_towers.free()
	core_towers.free()
	display.free()
	core.free()
	await _verify_roadside_lights(wide)
	var contacts: Array[Vector3] = []
	for pair: Array in [
			[Vector2(World.HALF,4500),Vector2.RIGHT],
			[Vector2(-World.HALF,4500),Vector2.LEFT],
			[Vector2(1500,0),Vector2.UP],
			[Vector2(1500,World.SIDE_METERS),Vector2.DOWN]]:
		var p: Vector2 = pair[0]
		var direction: Vector2 = pair[1]
		var inner := p-direction*.25
		var outer := p+direction*.25
		expect(absf(wide._rendered_height(inner)-wide._rendered_height(outer))<.60,
			"former world boundary has no crossing lip at %s"%p)
		for sample: Vector2 in [inner,outer]:
			var k := wide._cell(sample)
			wide._ensure_chunk(k)
			wide._set_collision(k,true)
			contacts.append(wide._world(sample,wide._rendered_height(sample)))
	await physics_frame
	await physics_frame
	for mark: Vector3 in contacts:
		var result := wide.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(mark+Vector3.UP*2,mark-Vector3.UP*2,1))
		expect(not result.is_empty() and absf(float(result.get("position",Vector3.INF).y)-mark.y)<.08,
			"terrain collision on both sides of the former border at %s"%mark)
	expect(wide.colliders.size()<=8,"only explicitly streamed nearby tiles own terrain collision")
	# The extended map already contains six authored outer lakes. Prove
	# their real streamed surfaces and bed collision, not merely that
	# coordinates were added to a landscape constant.
	var wet_lakes:=0
	for basin:Vector4 in World.FRONTIER_BASINS:
		var center:=Vector2(basin.x,basin.y)
		var cell:=wide._cell(center)
		var depth:float=World.WATER_LEVEL-wide._rendered_height(center)
		expect(depth>2.0 and wide._water_depth(center,cell)>0.0,"outer basin has a genuinely submerged center: "+str(center))
		wide._ensure_chunk(cell)
		wide._set_collision(cell,true)
		var tile:Node3D=wide.chunks[cell]
		var surface:=tile.get_node_or_null("WaterSurface") as MeshInstance3D
		var rendered:=surface!=null and surface.mesh!=null and surface.mesh.get_surface_count()>0
		expect(rendered,"outer basin streams actual water geometry: "+str(center))
		if rendered:
			expect(absf(surface.global_position.y-World.WATER_LEVEL)<.001 and surface.find_children("*","CollisionObject3D",true,false).is_empty(),"lake uses the shared flat non-solid surface")
			expect(surface.material_override==wide._water_mat,"outer lake uses the animated inland water shader")
		var feet:Vector3=wide._world(center,World.WATER_LEVEL-1.5)
		expect(is_equal_approx(wide.pedestrian_water_surface_at(feet),World.WATER_LEVEL),"outer lake participates in normal swimming")
		await physics_frame
		await physics_frame
		var bed:Vector3=wide._world(center,wide._rendered_height(center))
		var hit:=wide.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(bed+Vector3.UP*2.0,bed-Vector3.UP*2.0,1))
		expect(not hit.is_empty() and absf(float(hit.get("position",Vector3.INF).y)-bed.y)<.08,"outer lake retains its real terrain bed collider")
		wet_lakes+=int(rendered and depth>2.0)
		wide._forget_chunk(cell)
		await process_frame
	expect(wet_lakes==6,"all six additional outer-map lakes are present in the extended world")
	print("WINDOWS OUTER LAKES: ",wet_lakes," / 6 streamed animated water bodies with real bed and swimming checks")
	wide.free()
	if failures==0:
		print("CRACKSHOT WINDOWS FRONTIER PASS: 160 square miles, legacy coordinates, ride-through borders, sparse settlements, streamed relay arenas and stable unlocks")
	quit(0 if failures==0 else 1)
