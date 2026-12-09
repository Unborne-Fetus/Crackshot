extends SceneTree

const Frontier := preload("res://scripts/friendly_frontier.gd")
const World := preload("res://scripts/open_world.gd")
const Player := preload("res://scripts/player.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const LEGACY_SIDE := 1609.344 * sqrt(40.0)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var failure := false
	var legacy := Rect2(Vector2(-LEGACY_SIDE*0.5,0),Vector2.ONE*LEGACY_SIDE)
	var windows := Rect2(Vector2(-LEGACY_SIDE,-LEGACY_SIDE*0.5),Vector2.ONE*LEGACY_SIDE*2.0)
	var registry := Frontier.sites()
	failure = _expect(registry.size()==7,"exactly seven friendly settlements") or failure
	var holder := Node3D.new()
	root.add_child(holder)
	Frontier.build_chunk(holder, Vector2.ZERO, Vector2.ONE*128.0, Callable(self,&"_height"))
	failure = _expect(holder.get_child_count()==0,"unrelated chunks remain empty") or failure
	var seen := {}
	var deck_casts := {}
	var wall_casts := {}
	var deck_materials := {}
	var wall_materials := {}
	for row: Dictionary in registry:
		var p: Vector2 = row["position"]
		var id: String = row["id"]
		failure = _expect(not seen.has(id),"unique settlement id: "+id) or failure
		seen[id] = true
		failure = _expect(not Frontier.clears_foundation(p),"settlement center protected from vegetation") or failure
		failure = _expect(windows.has_point(p) and not legacy.has_point(p),"site inside Windows-only frontier") or failure
		failure = _expect(Frontier.nearest_site(p).get("id") == row["id"],"nearest site registered") or failure
		# Half-open bounds: the shared right edge belongs to the next chunk only.
		var before := holder.get_child_count()
		Frontier.build_chunk(holder,p-Vector2(128,0),Vector2(128,128),Callable(self,&"_height"))
		failure = _expect(holder.get_child_count()==before,"excluded right edge: "+id) or failure
		Frontier.build_chunk(holder,p,Vector2(128,128),Callable(self,&"_height"))
		failure = _expect(holder.get_child_count()==before+1,"included left edge: "+id) or failure
		var site := holder.get_node_or_null(NodePath(id))
		failure = _expect(site != null,"named settlement attaches: "+id) or failure
		if site != null:
			var residents := 0
			var structure_counts := {}
			var site_finish: Array = Frontier.SITE_FINISHES[id]
			for child: Node in site.get_children():
				if child.is_in_group(&"friendly_frontier_citizen"):
					residents += 1
				if not child is MeshInstance3D or not child.has_meta(&"structure_finish"):
					continue
				var role: StringName = child.get_meta(&"structure_finish")
				structure_counts[role]=int(structure_counts.get(role,0))+1
				if role not in [&"deck",&"wall",&"roof",&"post"]: continue
				var mat := child.material_override as ShaderMaterial
				failure = _expect(mat!=null and mat.shader==Frontier.FIELD_FINISH and child.mesh.get_surface_count()==1,
					"regional finish stays on the original structural draw: "+id) or failure
				var box := child.mesh as BoxMesh
				var shapes := child.find_children("*","CollisionShape3D",true,false)
				failure = _expect(box!=null and shapes.size()==1 and shapes[0].shape.size.is_equal_approx(box.size),
					"painted structure retains its only exact collider: "+id) or failure
				if mat==null: continue
				match role:
					&"deck", &"wall":
						var which := 0 if role==&"deck" else 1
						var palette: Color = mat.get_shader_parameter(&"paint")
						var material := int(mat.get_shader_parameter(&"surface_material_id"))
						failure = _expect(palette.is_equal_approx(site_finish[which]) and material==Catalog.id(site_finish[3+which]),
							"both long-distance paint and near atlas match the regional recipe: "+id) or failure
						if role==&"deck":
							deck_casts[palette.to_html()] = true
							deck_materials[material] = true
						else:
							wall_casts[palette.to_html()] = true
							wall_materials[material] = true
					&"roof":
						failure = _expect(int(mat.get_shader_parameter(&"surface_material_id"))==Catalog.id(site_finish[5]),"regional canopy finish: "+id) or failure
					&"post":
						var cast: Color = mat.get_shader_parameter(&"paint")
						failure = _expect(cast.is_equal_approx(site_finish[2]),"regional post cast: "+id) or failure
			failure = _expect(structure_counts=={&"deck":1,&"footing":4,&"ramp":6 if id=="rainwell" else 4,&"post":4,&"roof":1,&"wall":1,&"plaque":1},
				"retain site architecture and all three Rainwell switchback flights at "+id) or failure
			failure = _expect(residents==2,"two residents at "+id) or failure
	failure = _expect(deck_casts.size()==7 and wall_casts.size()==7 and deck_materials.size()==7 and wall_materials.size()==7,
		"all seven stops have local structural casts and near materials") or failure
	failure = _expect(holder.get_child_count()==7,"seven sites attach once, including seam ownership") or failure
	failure = _expect(get_nodes_in_group(&"friendly_frontier_citizen").size()==14,"fourteen residents across seven settlements") or failure
	for npc: Node in get_nodes_in_group(&"friendly_frontier_citizen"):
		failure = _expect(not npc.is_in_group(&"arena_enemy"),"citizens are not hostile NPCs") or failure
		failure = _expect(not String(npc.get_meta(&"frontier_dialogue","")).is_empty(),"citizens have dialogue") or failure
	holder.free()
	failure = _expect(get_nodes_in_group(&"friendly_frontier_citizen").is_empty(),"stream-out releases all citizens") or failure
	failure = (await _walk_surveyed_spans()) or failure
	if not failure:
		print("CRACKSHOT FRIENDLY FRONTIER SMOKE PASS: seven regional finishes, fourteen residents, solid two-way slopes, shelf routes and west switchback, stream-out")
	quit(1 if failure else 0)

func _height(p: Vector2) -> float:
	return 5.0+0.008*p.x-0.02*p.y

func _expect(condition: bool, note: String) -> bool:
	if not condition:
		push_error("Friendly frontier smoke: " + note)
	return not condition

func _walk_surveyed_spans() -> bool:
	# Ordinary approach directions in the expanded atlas (not mesh-local axes).
	var surveys := {"coppercross":[Vector2.RIGHT],"lantern":[Vector2.DOWN,Vector2.LEFT],
		"rainwell":[Vector2.DOWN],"stoneweft":[Vector2.DOWN]}
	for key: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"jump",&"dash"]:
		if not InputMap.has_action(key):
			InputMap.add_action(key)
	var world := World.new()
	world.expansion_mode = 1
	root.add_child(world)
	var walker := Player.new()
	walker.active = false
	root.add_child(walker)
	var failure := false
	for row: Dictionary in Frontier.SITES:
		if not surveys.has(row.id):
			continue
		var center: Vector2 = row.position
		var cell := world._cell(center)
		world._ensure_chunk(cell)
		var site: Node3D = world.chunks[cell].get_node(String(row.id))
		for d: Vector2 in surveys[row.id]:
			var edge := 7.25 if is_zero_approx(d.x) else 11.25
			var reach := edge+7.0
			for child: Node in site.get_children():
				var mesh := child as MeshInstance3D
				if mesh==null or mesh.get_meta(&"structure_finish",&"")!=&"ramp":
					continue
				if Vector2(mesh.position.x,-mesh.position.z).normalized().dot(d)<.98:
					continue
				var dz := mesh.mesh.get_aabb().size.z*.5
				for sign_z: float in [-1.0,1.0]:
					var end := mesh.transform*Vector3(0.0,.115,dz*sign_z)
					reach = maxf(reach,Vector2(end.x,-end.z).dot(d))
			for metres: float in [0.,edge,lerpf(edge,reach,.25),lerpf(edge,reach,.5),lerpf(edge,reach,.75),reach+1.8,reach+4.]:
				var k := world._cell(center+d*metres)
				world._ensure_chunk(k)
				world._set_collision(k,true)
			await physics_frame
			await physics_frame
			var from := center+d*(reach+1.8)
			walker.reset_player(world._world(from,world._rendered_height(from)+.075))
			walker.rotation.y = atan2(d.x,-d.y)
			walker.active = true
			for i in 12:
				await physics_frame
			Input.action_press(&"move_forward")
			for i in 550:
				await physics_frame
				if d.dot(world._map(walker.global_position)-center)<edge-1.30:
					break
			Input.action_release(&"move_forward")
			var planar := d.dot(world._map(walker.global_position)-center)
			var above := walker.global_position.y-site.global_position.y
			var reached := planar<edge-1.30 and absf(above)<.14 and walker.is_on_floor()
			failure = _expect(reached,"%s %s natural approach joins deck without jumping (distance %.2f, height %.2f)"%
				[row.id,d,planar,above]) or failure
			if reached:
				for i in 10:
					await physics_frame
				Input.action_press(&"move_back")
				for i in 550:
					await physics_frame
					if d.dot(world._map(walker.global_position)-center)>reach+1.30:
						break
				Input.action_release(&"move_back")
				for i in 6:
					await physics_frame
				planar = d.dot(world._map(walker.global_position)-center)
				var terrain := world._rendered_height(world._map(walker.global_position))
				failure = _expect(planar>reach+1.30 and absf(walker.global_position.y-terrain)<.19,
					"%s %s deck joins natural ground without crossing the ramp hull (distance %.2f/%.2f, height %.2f)"%[row.id,d,planar,reach+1.30,walker.global_position.y-terrain]) or failure
			walker.active = false
	failure = (await _walk_shelf_doglegs(world,walker)) or failure
	failure = (await _walk_rainwell_west(world,walker)) or failure
	walker.free()
	world.free()
	return failure


func _walk_shelf_doglegs(world: World,walker: Player) -> bool:
	var failure := false
	for row: Dictionary in Frontier.SITES:
		if row.id not in ["coppercross","rainwell"]:
			continue
		var center: Vector2 = row.position
		var cell := world._cell(center)
		var site: Node3D = world.chunks[cell].get_node(String(row.id))
		var ramp := site.get_node_or_null("SupportedShelfRamp") as MeshInstance3D
		if ramp==null:
			failure = _expect(false,"surveyed shelf path exists at "+str(row.id)) or failure
			continue
		var route: PackedVector3Array = ramp.get_meta(&"walking_route")
		var turn := site.to_global(route[0])
		var toe := site.to_global(route[2])
		var deck := turn-Vector3.BACK*signf(route[0].z)*3.0
		var outward := Vector3(toe.x-turn.x,0,toe.z-turn.z).normalized()
		var shelf := toe+outward*1.9
		shelf.y = world._rendered_height(world._map(shelf))
		for segment: PackedVector3Array in [PackedVector3Array([deck,turn]),PackedVector3Array([turn,shelf])]:
			for t: float in [0.0,.2,.4,.6,.8,1.0]:
				var point := segment[0].lerp(segment[1],t)
				var key := world._cell(world._map(point))
				point.y = world._rendered_height(world._map(point))
				world._ensure_chunk(key)
				world._set_collision(key,true)
				failure = _expect(not world.road_supports_travel(point),"shelf path does not intrude into through traffic") or failure
		await physics_frame
		await physics_frame
		walker.reset_player(shelf+Vector3.UP*.055)
		walker.active = true
		var up := await _walk_to_shelf_point(walker,turn)
		var into := await _walk_to_shelf_point(walker,deck)
		var out := await _walk_to_shelf_point(walker,turn)
		var down := await _walk_to_shelf_point(walker,shelf)
		failure = _expect(up and into and out and down,
			"%s real player traverses shelf and turns both ways: %s"%[row.id,[up,into,out,down]]) or failure
		var support := (ramp.get_child(0).get_child(0) as CollisionShape3D).shape as BoxShape3D
		failure = _expect(support.size.is_equal_approx(ramp.mesh.get_aabb().size)
			and site.find_children("ShelfRampPier*","MeshInstance3D",false,false).size()>=2,
			"shelf ramp uses exact visible collider and grounded supports") or failure
		walker.active = false
	return failure


func _walk_rainwell_west(world: World,walker: Player) -> bool:
	var row: Dictionary = Frontier.SITES[2]
	var cell := world._cell(row.position)
	var site: Node3D = world.chunks[cell].get_node("rainwell")
	var ramp := site.get_node_or_null("RainwellWestSwitchback") as MeshInstance3D
	if not is_instance_valid(ramp):
		return _expect(false,"Rainwell's west approach is a constructed switchback")
	var route: PackedVector3Array = ramp.get_meta(&"walking_route")
	var trail := PackedVector3Array()
	for step: Vector3 in route:
		trail.append(site.to_global(step))
	var toe := trail[-1]
	var start := toe-Vector3.BACK*1.9
	start.y = world._rendered_height(world._map(start))
	trail.append(start)
	var failure := false
	for i in range(1,trail.size()):
		for t: float in [0.,.25,.50,.75,1.]:
			var point := trail[i-1].lerp(trail[i],t)
			var k := world._cell(world._map(point))
			world._ensure_chunk(k)
			world._set_collision(k,true)
			point.y = world._rendered_height(world._map(point))
			failure = _expect(not world.road_supports_travel(point),"Rainwell west stays out of roadway") or failure
	await physics_frame
	await physics_frame
	walker.reset_player(start+Vector3.UP*.05)
	walker.active = true
	await physics_frame
	await physics_frame
	var reached := 0
	for direction: int in [-1,1]:
		for leg in range(1,trail.size()):
			var waypoint := trail.size()-1-leg if direction<0 else leg
			if not await _walk_to_shelf_point(walker,trail[waypoint]):
				failure = _expect(false,"Rainwell west ordinary walking misses direction %d waypoint %d"%[direction,waypoint]) or failure
				walker.active = false
				return failure
			reached+=1
	failure = _expect(reached==2*(trail.size()-1),"all west switchback turns work uphill and downhill") or failure
	walker.active = false
	return failure


func _walk_to_shelf_point(walker: Player,goal: Vector3) -> bool:
	Input.action_press(&"move_forward")
	var reached := false
	for tick in 440:
		var d := goal-walker.global_position
		d.y = 0.0
		if d.length()<.30:
			reached = true
			break
		walker.rotation.y = atan2(-d.x,-d.z)
		await physics_frame
	Input.action_release(&"move_forward")
	for tick in 7:
		await physics_frame
	var ok := reached and absf(walker.global_position.y-goal.y)<.18 and walker.is_on_floor()
	if not ok:
		var note := []
		for i in walker.get_slide_collision_count():
			var hit := walker.get_slide_collision(i)
			note.append([hit.get_collider().get_parent().name,hit.get_normal()])
		print("SHELF WITNESS goal ",goal," feet ",walker.global_position," floor ",walker.is_on_floor()," contacts ",note)
	return ok
