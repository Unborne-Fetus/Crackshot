extends SceneTree

const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const Geology := preload("res://scripts/basin_geology.gd")
const Tunnels := preload("res://scripts/frontier_tunnels.gd")
const Roadway := preload("res://scripts/frontier_road.gd")
const Landscape := preload("res://scripts/frontier_landscape.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, error: String) -> void:
	if not value:
		failures += 1
		printerr("CRACKSHOT FIELD ART FAIL: ",error)

func _check_open_promenade() -> void:
	var land := Landscape.new()
	land.build_hub(Vector3.ZERO)
	_check(land.solids.size()==1 and land.groups[0].size()==1 and land.groups[1].is_empty(),"only the straight roadway remains, without the six offshoots, lights or arrival frame")
	for piece: Array in land.solids:
		var center: Vector3 = piece[1]
		var size: Vector3 = piece[2]
		_check(is_zero_approx(center.x) and absf(center.y+size.y*.5-.01)<.0001
			and absf(size.x-10.8)<.001 and absf(size.y-.24)<.001,
			"central approach keeps the exact recessed drive height, thickness and paved width")
		_check(absf(center.z-size.z*.5+53.05)<.001 and absf(center.z+size.z*.5-69.01)<.001,
			"continuous apron extends 5 cm under the ramp while preserving the far road weld")

func _run() -> void:
	var level := Arena.new()
	root.add_child(level)
	level.build()
	var interior_key := level._key_light.light_energy
	var interior_fill := level._fill_light.light_energy
	var interior_exposure := level._atmosphere.tonemap_exposure
	level.set_outdoor_view(true)
	_check(level._key_light.light_energy > 0.9 and level._atmosphere.fog_height_density > 0.0,
		"exterior applies separate sun and low elevation haze")
	level.set_outdoor_view(false)
	_check(is_equal_approx(level._key_light.light_energy,interior_key)
		and is_equal_approx(level._fill_light.light_energy,interior_fill)
		and is_equal_approx(level._atmosphere.tonemap_exposure,interior_exposure)
		and not level._atmosphere.fog_enabled,"interior restores the shared room lighting and exposure")
	var world: Node3D = level.open_world
	_check_open_promenade()
	await _check_chapel_foundations(world)
	await _check_surveyed_outpost_foundations(world)
	var finish := level.mats["floor"] as ShaderMaterial
	var station_finish := world.base._materials[&"deck"] as ShaderMaterial
	_check(finish != null and station_finish != null and finish.shader==station_finish.shader and
		(level.mats["concrete"] as ShaderMaterial).shader==finish.shader,
		"Meridian atrium, room floors and walls share one architectural shader")
	for key in [&"stone_albedo",&"ash_albedo"]:
		var art := world._terrain_mat.get_shader_parameter(key) as Texture2D
		_check(art != null and art.get_width()==512 and art.get_image().has_mipmaps(),
			"terrain uses authored mipmapped %s at fixed Web budget"%key)
	var mesh := Geology.arch(108.0,86.0,23.0,0.0,0.0,7393,Color("#aa825e"))
	var data := mesh.surface_get_arrays(0)
	var arch_finish := Geology.finish()
	_check(arch_finish.shader==Geology.EROSION_FINISH and
		arch_finish.get_shader_parameter(&"mineral_scan")==world._terrain_mat.get_shader_parameter(&"stone_albedo"),
		"landmark strata reuse the existing mipmapped basalt art")
	_check(mesh.get_faces().size() == 1080 and mesh.get_aabb().size.y > 85.0,
		"authored arch has enough relief, with strictly bounded triangle count")
	var high_at := -INF
	var best := -1
	for i: int in data[Mesh.ARRAY_VERTEX].size():
		if data[Mesh.ARRAY_VERTEX][i].y > high_at:
			high_at = data[Mesh.ARRAY_VERTEX][i].y
			best = i
	_check(best>=0 and data[Mesh.ARRAY_NORMAL][best].y > 0.3, "summit normals face the sun, not the rock interior")
	for i in World.EROSION_LANDMARKS.size():
		var p: Vector2 = World.EROSION_LANDMARKS[i][0]
		if i==0:
			p+=World.HUB_MAP
		var key: Vector2i = world._cell(p)
		world._ensure_chunk(key)
		var node := (world.chunks[key] as Node3D).get_node_or_null("ErosionArch%02d"%i) as StaticBody3D
		_check(is_instance_valid(node), "arch %d is streamed at its intended site"%i)
		if not is_instance_valid(node):
			continue
		var geometry := node.get_child(0) as MeshInstance3D
		var collision := node.get_child(1) as CollisionShape3D
		var fitted := collision.shape as ConcavePolygonShape3D
		_check(geometry.material_override==arch_finish and fitted!=null and fitted.backface_collision
			and fitted.get_faces()==geometry.mesh.get_faces(),
			"arch shares its mineral finish and both mesh surfaces keep exact triangle collisions")
		if i==0:
			await physics_frame
			# The irregular arch has asymmetric terrain-adjusted footings.
			# Locate the actual opening by testing ground-height probes in the
			# middle third. The same probe must have clear fore/aft passage
			# through the rock and a real physics hit on the rock overhead.
			var bounds := geometry.mesh.get_aabb()
			var center_z := bounds.get_center().z
			var half_depth := bounds.size.z*.5+18.0
			var openings := 0
			var state: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
			for x: float in [-18.0,-9.0,0.0,9.0,18.0]:
				for dz: float in [-7.0,0.0,7.0]:
					var local := Vector3(x,0.0,center_z+dz)
					var inside := node.to_global(local)
					inside.y = world._rendered_height(world._map(inside))+1.72
					var endpoint := node.to_global(Vector3(local.x,bounds.end.y+3.0,local.z))
					if endpoint.y <= inside.y+2.0:
						continue
					var up := PhysicsRayQueryParameters3D.create(inside,endpoint,1)
					up.hit_back_faces = true
					var ceiling := state.intersect_ray(up)
					if ceiling.is_empty() or ceiling.collider!=node or ceiling.position.y<inside.y+1.0:
						continue
					var forward := node.global_basis.z*half_depth
					var through := PhysicsRayQueryParameters3D.create(inside-forward,inside+forward,1)
					through.hit_back_faces = true
					var gap := state.intersect_ray(through)
					openings += int(gap.is_empty() or gap.collider!=node)
			_check(openings>0,"arch has a genuine ground-level opening under real fitted crown collision")
	await _check_terrain_stitch(world)
	_check_soft_ground_transitions(world)
	_check_horizon_ownership(world)
	_check_horizon_corner_taps()
	_check_optic_proxy_and_road(world)
	_check_fort_road_throats(world)
	# Additional tunnel details remain instanced and don't add invisible constraints.
	var land := Landscape.new()
	var rock := SurfaceTool.new()
	rock.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tunnel := Tunnels.make(Vector2.ZERO,Vector2(0,160.0),0.0,0.0,func(_p: Vector2) -> float: return 73.0)
	Tunnels.append_segment(land,rock,Vector2.ZERO,tunnel,30.0,45.0,func(_p: Vector2) -> float: return 73.0,4)
	_check(land.groups[0].size() >= 20 and land.groups[1].size() >= 6 and land.solids.size() == 9,
		"tunnel dressing stays batched and leaves the original collision count unchanged")
	var bare := Landscape.new()
	var paving := SurfaceTool.new()
	paving.begin(Mesh.PRIMITIVE_TRIANGLES)
	Tunnels.append_segment(bare,rock,Vector2.ZERO,tunnel,-Tunnels.DECK_EXTENSION,-8.0,func(_p: Vector2) -> float: return 0.0,0,Callable(),paving)
	var under := Vector3(bare.solids[0][2]) if bare.solids.size()==1 else Vector3.ZERO
	var surface := paving.commit().surface_get_arrays(0)
	var colors: PackedColorArray = surface[Mesh.ARRAY_COLOR]
	var coords: PackedVector2Array = surface[Mesh.ARRAY_TEX_UV]
	var vertices: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var center_vertices := 0
	var lips := Vector2i.ZERO
	var max_lift := 0.0
	var min_lift := 0.0
	for i in coords.size():
		if colors[i].r>.5:
			center_vertices+=1
		else:
			_check(absf(coords[i].x)>Roadway.HALF_WIDTH-Roadway.EDGE_LIP_WIDTH-.002
				and absf(coords[i].x)<=Roadway.HALF_WIDTH+.002,"tapered tunnel lip stays within the asphalt shoulder")
			var crown_height := vertices[i].y-(Tunnels.deck(tunnel,-vertices[i].z)+Roadway.DRAW_BIAS)
			max_lift = maxf(max_lift,crown_height)
			min_lift = minf(min_lift,crown_height)
			if coords[i].x<0.0: lips.x+=1
			else: lips.y+=1
	# The exposed end uses the actual authored taper, not a full-height cap.
	var gain := maxf(Tunnels._edge_gain(tunnel,-Tunnels.DECK_EXTENSION),Tunnels._edge_gain(tunnel,-8.0))
	# Four visible triangles and a two-triangle outside skirt on each side.
	# Keep this exact mesh budget without changing the single collider.
	_check(bare.groups[0].is_empty() and bare.groups[1].is_empty() and absf(under.x-Roadway.HALF_WIDTH*2.0)<.001
		and center_vertices==6 and lips==Vector2i(18,18) and coords.size()==42
		and absf(max_lift-Roadway.EDGE_LIP_HEIGHT*gain)<.002
		and absf(min_lift-(-.012*gain))<.002,"real exposed approach retains exactly two shallow fitted lips and one pavement collider")
	level.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT FIELD ART PASS: fitted landforms, near haze, restored indoor light, flush road throats and batched tunnel detail")
	quit(0 if failures==0 else 1)

func _check_chapel_foundations(world: World) -> void:
	var at: Vector2 = World.POIS[7][1]
	var key := world._cell(at)
	world.update_view(world._world(at,world._rendered_height(at)),false)
	await physics_frame
	await physics_frame
	var site := (world.chunks[key] as Node3D).get_node_or_null("VERMILLION_CHAPEL") as Node3D
	_check(is_instance_valid(site),"Vermillion Chapel is loaded for a physical support check")
	if not is_instance_valid(site):
		return
	var old := site.get_node_or_null("FrontierCollision") as StaticBody3D
	var roof := site.get_node_or_null("FrontierGuardRoofBounds") as StaticBody3D
	var footings := site.get_node_or_null("ChapelFoundations") as StaticBody3D
	_check(is_instance_valid(old) and is_instance_valid(roof) and old.get_child_count()+roof.get_child_count()==181,
		"the foundry's original deck, wall, and roof collision still exists")
	_check(is_instance_valid(footings) and footings.get_child_count()==12,"four fitted Chapel piers have exactly three solid parts each")
	if not is_instance_valid(footings) or footings.get_child_count()!=12:
		return
	var space := world.get_world_3d().direct_space_state
	var long := 0
	for i in range(0,footings.get_child_count(),3):
		var shaft := footings.get_child(i) as CollisionShape3D
		var shoe := footings.get_child(i+2) as CollisionShape3D
		var shaft_size := (shaft.shape as BoxShape3D).size
		var shoe_size := (shoe.shape as BoxShape3D).size
		var bottom := shoe.global_position.y-shoe_size.y*.5
		var top := shaft.global_position.y+shaft_size.y*.5
		for x: float in [-1.0,1.0]:
			for z: float in [-1.0,1.0]:
				var edge := shoe.global_position+Vector3(x*shoe_size.x*.5,0,z*shoe_size.z*.5)
				_check(bottom<=world._rendered_height(world._map(edge))-.16,"each footing is embedded at all four corners")
		long += int(shaft_size.y>5.0)
		var probe := SphereShape3D.new()
		probe.radius = .12
		var at_pier := PhysicsShapeQueryParameters3D.new()
		at_pier.shape = probe
		at_pier.transform = Transform3D(Basis.IDENTITY,shaft.global_position)
		at_pier.collision_mask = 1
		var hit_foundation := false
		for body: Dictionary in space.intersect_shape(at_pier):
			hit_foundation = hit_foundation or body.collider==footings
		_check(hit_foundation,"new pier is physically solid, not decorative")
		var ray := PhysicsRayQueryParameters3D.create(Vector3(shaft.global_position.x,top+.7,shaft.global_position.z),
			Vector3(shaft.global_position.x,top+.08,shaft.global_position.z),1)
		var deck_hit := space.intersect_ray(ray)
		_check(not deck_hit.is_empty() and deck_hit.collider==old,"the pier head meets the original deck collider")
	_check(long>=2,"supports span the two measured downhill gaps")
	for z in range(24,49):
		for x: float in [-2.7,0.0,2.7]:
			var q := site.to_global(Vector3(x,0,z))
			var ground := world._rendered_height(world._map(q))
			var road_ray := PhysicsRayQueryParameters3D.create(Vector3(q.x,ground+4.25,q.z),
				Vector3(q.x,ground-.52,q.z),1)
			var hit := space.intersect_ray(road_ray)
			_check(not hit.is_empty() and absf(hit.position.y-ground)<.15,"original gate lane remains clear")
	for paths: Array in [[0.0,-37,-28],[-20.0,-24,-11]]:
		var route_x: float = paths[0]
		for z in range(paths[1],paths[2]+1):
			var q := site.to_global(Vector3(route_x,0,z))
			var floor_y := world._rendered_height(world._map(q))
			var path_ray := PhysicsRayQueryParameters3D.create(Vector3(q.x,floor_y+2.0,q.z),Vector3(q.x,floor_y+.25,q.z),1)
			var contact := space.intersect_ray(path_ray)
			_check(contact.is_empty() or contact.collider!=footings,"center undercroft isn't filled with a solid curtain")

func _check_surveyed_outpost_foundations(world: World) -> void:
	for row: Array in [
		[1,2,181,[Vector2(-20,-18)]],
		[3,2,182,[Vector2(22,-18)]],
		[5,3,169,[Vector2(-22,10),Vector2(-20,-18)]],
		[11,2,168,[Vector2(-22,10)]],
		[34,6,180,[Vector2(-22,10),Vector2(20,15),Vector2(-20,-18),Vector2(22,-18)]],
		[23,0,169,[]], # Farlight is deliberately untouched.
	]:
		var index: int = row[0]
		var count: int = row[1]
		var at: Vector2 = World.POIS[index][1]
		var title: String = World.POIS[index][0]
		var key := world._cell(at)
		world.update_view(world._world(at,world._rendered_height(at)),false)
		await physics_frame
		await physics_frame
		var site_name := title.replace(" ","_").replace("'","")
		var site := (world.chunks[key] as Node3D).get_node_or_null(site_name) as Node3D
		_check(is_instance_valid(site),"%s is loaded for its foundation regression"%title)
		if not is_instance_valid(site):
			continue
		var old := site.get_node_or_null("FrontierCollision") as StaticBody3D
		var roof := site.get_node_or_null("FrontierGuardRoofBounds") as StaticBody3D
		_check(is_instance_valid(old) and is_instance_valid(roof) and old.get_child_count()+roof.get_child_count()==row[2],
			"%s retains its expected structural shapes after surveyed road openings"%title)
		var footings := site.get_node_or_null("OutpostFoundations") as StaticBody3D
		if count==0:
			_check(not is_instance_valid(footings),"%s gets no unneeded collision changes"%title)
			continue
		_check(is_instance_valid(footings) and footings.get_child_count()==count*3,
			"%s has only the surveyed solid piers"%title)
		if not is_instance_valid(footings) or footings.get_child_count()!=count*3:
			continue
		var space := world.get_world_3d().direct_space_state
		var bays: Array = row[3]
		var supported := {}
		for j in range(0,footings.get_child_count(),3):
			var pier := footings.get_child(j) as CollisionShape3D
			var pad := footings.get_child(j+2) as CollisionShape3D
			var size := (pad.shape as BoxShape3D).size
			var foot := pad.global_position.y-size.y*.5
			var local := pier.position
			var served := -1
			for k in bays.size():
				var c: Vector2 = bays[k]
				if absf(local.x-c.x)<7.5 and absf(local.z-c.y)<8.5:
					served = k
					supported[k] = true
			_check(served>=0,"%s pier sits directly beneath a known bay"%title)
			for x: float in [-1.0,0.0,1.0]:
				for z: float in [-1.0,0.0,1.0]:
					var q := pad.global_position+Vector3(x*size.x*.5,0,z*size.z*.5)
					q.y = world._rendered_height(world._map(q))
					_check(foot<=q.y-.15 and not world.road_supports_travel(q),
						"%s footing meets terrain without overlapping paved roads"%title)
			var below_deck := pier.global_position
			var top := below_deck.y+(pier.shape as BoxShape3D).size.y*.5
			var roof_ray := PhysicsRayQueryParameters3D.create(Vector3(below_deck.x,top+.7,below_deck.z),
				Vector3(below_deck.x,top+.08,below_deck.z),1)
			var deck_hit := space.intersect_ray(roof_ray)
			_check(not deck_hit.is_empty() and deck_hit.collider==old,"%s pier meets the original deck"%title)
			var probe := SphereShape3D.new()
			probe.radius = .11
			var at_pier := PhysicsShapeQueryParameters3D.new()
			at_pier.shape = probe
			at_pier.transform = Transform3D(Basis.IDENTITY,pier.global_position)
			at_pier.collision_mask = 1
			var live := false
			for contact: Dictionary in space.intersect_shape(at_pier):
				live = live or contact.collider==footings
			_check(live,"%s footing is real collision"%title)
		_check(supported.size()==bays.size(),"%s addresses each measured unsupported floor"%title)
		# Two old gate shoulder samples at Cinder and Twin are already
		# above the flat clearance band; preserve the exact old count.
		var clear_gate := 0
		for z in range(24,49):
			for x: float in [-2.7,0.0,2.7]:
				var q := site.to_global(Vector3(x,0,z))
				var ground := world._rendered_height(world._map(q))
				var ray := PhysicsRayQueryParameters3D.create(Vector3(q.x,ground+4.25,q.z),Vector3(q.x,ground-.52,q.z),1)
				var hit := space.intersect_ray(ray)
				clear_gate += int(not hit.is_empty() and absf(hit.position.y-ground)<.15)
				_check(hit.is_empty() or hit.collider!=footings,"%s gate has no new support obstruction"%title)
		_check(clear_gate==(73 if index in [11,34] else 75),"%s gate retains its established ground clearance"%title)
		for x in range(-28,29):
			for z: float in [-1.7,1.0,3.7]:
				var q := site.to_global(Vector3(x,0,z))
				var ground := world._rendered_height(world._map(q))
				var ray := PhysicsRayQueryParameters3D.create(Vector3(q.x,ground+2.1,q.z),Vector3(q.x,ground+.15,q.z),1)
				var hit := space.intersect_ray(ray)
				_check(hit.is_empty() or hit.collider!=footings,"%s cross-yard lane has no new foundation obstacles"%title)

func _check_soft_ground_transitions(world: Node3D) -> void:
	for border: float in [600.0,2290.0,4240.0,6500.0,8500.0]:
		# X=0 has no warp, so this pair crosses each former hard color stop.
		var left := Vector2(0,border-.17)
		var right := Vector2(0,border+.17)
		var a: Color = world._ground_color(left,130.0,world._cell(left),true)
		var b: Color = world._ground_color(right,130.0,world._cell(right),false)
		_check(Vector3(a.r,a.g,a.b).distance_to(Vector3(b.r,b.g,b.b))<.035,"adjacent biomes feather at %0.1f m"%border)
		_check(a.is_equal_approx(world._ground_color(left,130.0,world._cell(left),false)),
			"the loaded and horizon meshes sample the same tint at a shared point")
	var fort: Vector2 = World.POIS[World.FORT_IDS[0]][1]
	var near_edge := fort+Vector2(World.FORT_HALF-.22,0)
	var beyond := fort+Vector2(World.FORT_HALF+.22,0)
	var wall_side: Color = world._ground_color(near_edge,100.0,world._cell(near_edge))
	var outer: Color = world._ground_color(beyond,100.0,world._cell(beyond))
	_check(Vector3(wall_side.r,wall_side.g,wall_side.b).distance_to(Vector3(outer.r,outer.g,outer.b))<.04,
		"the garrison's ground tint does not jump at its wall")

func _check_terrain_stitch(world: Node3D) -> void:
	var key: Vector2i = world._cell(World.HUB_MAP+Vector2(-415,214))
	var right := key+Vector2i(1,0)
	world._ensure_chunk(key)
	world._ensure_chunk(right)
	var left_mesh: Array = world.chunks[key].get_node("Terrain").mesh.surface_get_arrays(0)
	var right_mesh: Array = world.chunks[right].get_node("Terrain").mesh.surface_get_arrays(0)
	var width := World.SUBDIVISIONS+1
	for i in width:
		var lv: Vector3 = left_mesh[Mesh.ARRAY_VERTEX][i*width+width-1]
		var rv: Vector3 = right_mesh[Mesh.ARRAY_VERTEX][i*width]
		var ln: Vector3 = left_mesh[Mesh.ARRAY_NORMAL][i*width+width-1]
		var rn: Vector3 = right_mesh[Mesh.ARRAY_NORMAL][i*width]
		_check(absf(lv.y-rv.y)<.0007 and ln.dot(rn)>.9997,"fine terrain slope is seamless at shared sample %d"%i)
	var start: Vector2 = world._origin(right)
	var stitch := SurfaceTool.new()
	stitch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = world._stitch_coarse_cell(stitch,start,start,Vector2.ONE*World.CELL/World.COARSE_RESOLUTION,
		[true,false,false,false],0)
	var rim_arrays: Array = stitch.commit().surface_get_arrays(0)
	var rim: PackedVector3Array = rim_arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = rim_arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = rim_arrays[Mesh.ARRAY_INDEX]
	_check(indices.size()>96 and indices.size()<=192 and indices.size()%3==0,
		"stitched horizon costs only a bounded strip of triangles")
	_check(count==rim.size() and count*2<indices.size(),
		"stitched horizon shares vertices between neighboring triangles")
	for first in range(0,indices.size(),3):
		var a := rim[indices[first]]
		var b := rim[indices[first+1]]
		var c := rim[indices[first+2]]
		_check((b-a).cross(c-a).y<0.0,"stitched horizon retains clockwise triangle winding")
	for i in width:
		var expected: Vector3 = right_mesh[Mesh.ARRAY_VERTEX][i*width]
		var found := false
		for sample in rim.size():
			if rim[sample].distance_to(expected)<.001:
				found = normals[sample].dot(right_mesh[Mesh.ARRAY_NORMAL][i*width])>.999
				break
		_check(found,"horizon transition meets fine vertex and shading %d exactly"%i)

func _check_horizon_ownership(world: Node3D) -> void:
	var cell: Vector2i = world._cell(World.HUB_MAP+Vector2(2540.0,815.0))
	var group: Vector2i = world._coarse_key(cell)
	var start: Vector2 = world._origin(group*World.COARSE_GROUP_SIZE)
	var offset: Vector2 = world._origin(cell)-start
	_check(not world._prepare_coarse(group) and not world._coarse.has(group),
		"new horizon group bakes in slices without publishing a partial mesh")
	var passes := 1
	var prepared := false
	for attempt in World.COARSE_GROUP_SIZE*World.COARSE_GROUP_SIZE:
		passes += 1
		prepared = world._prepare_coarse(group)
		if prepared:
			break
	_check(prepared and passes>1,"every cold horizon tile finishes preparing")
	world._coarse_pending_steps.erase(group)
	world._build_coarse(group)
	_check(_horizon_faces_at(world._coarse[group].mesh,offset), "unloaded tile is painted by the horizon")
	var terrain_before: Array = world._coarse[group].mesh.surface_get_arrays(0)
	var road_before_node := world._coarse[group].get_node_or_null("HorizonRoadways") as MeshInstance3D
	var road_before := road_before_node.mesh.surface_get_arrays(0) if is_instance_valid(road_before_node) else []
	var unaffected := group*World.COARSE_GROUP_SIZE
	if maxi(absi(unaffected.x-cell.x),absi(unaffected.y-cell.y))<2:
		unaffected += Vector2i(World.COARSE_GROUP_SIZE-2,World.COARSE_GROUP_SIZE-2)
	var unmoved: Array = world._coarse_cell_cache[group][unaffected]
	world._ensure_chunk(cell)
	world._flush_detail_transitions()
	_check(not _horizon_faces_at(world._coarse[group].mesh,offset),
		"scope/detailed tile and horizon never own the same ground after the transition")
	_check(is_same(unmoved,world._coarse_cell_cache[group][unaffected]),
		"the ownership switch keeps immutable far terrain geometry cached")
	world._forget_chunk(cell)
	world._flush_detail_transitions()
	_check(_horizon_faces_at(world._coarse[group].mesh,offset), "unloading detail immediately restores the horizon")
	var road_after_node := world._coarse[group].get_node_or_null("HorizonRoadways") as MeshInstance3D
	var road_after := road_after_node.mesh.surface_get_arrays(0) if is_instance_valid(road_after_node) else []
	_check(world._coarse[group].mesh.surface_get_arrays(0)==terrain_before and road_after==road_before,
		"coarse terrain and road arrays round-trip exactly after cached fine handoff")

func _check_horizon_corner_taps() -> void:
	var probe := World.new()
	var mismatches := 0
	var tested := 0
	for key: Vector2i in [Vector2i.ZERO,Vector2i(1,1),Vector2i(21,43),Vector2i(World.CELLS-1,World.CELLS-1)]:
		var corner := probe._origin(key)
		for mask in range(16):
			probe.chunks.clear()
			for i in range(4):
				if mask & (1 << i):
					var cell := Vector2i(key.x - (i & 1),key.y - (i >> 1))
					if probe._valid_cell(cell):
						probe.chunks[cell] = true
			for dx: float in [-0.16,-0.14,-0.08,0.0,0.08,0.14,0.16,1.0]:
				for dy: float in [-0.16,-0.14,-0.08,0.0,0.08,0.14,0.16,1.0]:
					var q := corner+Vector2(dx,dy)
					var expected := false
					for tap: Vector2 in [Vector2(-.14,-.14),Vector2(-.14,.14),Vector2(.14,-.14),Vector2(.14,.14)]:
						expected = expected or probe.chunks.has(probe._cell(q+tap))
					mismatches += int(probe._horizon_shared(q)!=expected)
					tested += 1
	probe.free()
	_check(tested==4096 and mismatches==0,"horizon ownership matches all four taps at interiors, joins and clamped map edges")

func _horizon_faces_at(mesh: Mesh, offset: Vector2) -> bool:
	if mesh==null:
		return false
	for vertex: Vector3 in mesh.get_faces():
		var at := Vector2(vertex.x,-vertex.z)-offset
		if at.x>.05 and at.y>.05 and at.x<World.CELL-.05 and at.y<World.CELL-.05:
			return true
	return false

func _check_optic_proxy_and_road(world: Node3D) -> void:
	var key: Vector2i = world._cell(World.HUB_MAP+Vector2(-960.0,-58.0))
	var center := key-Vector2i(World.VIEW_RADIUS+1,0)
	var group: Vector2i = world._coarse_key(key)
	var origin: Vector2 = world._origin(key)
	var map_point := origin+Vector2(79.0,60.0)
	world._add_proxy(map_point,0,8,Vector4(23.0,9.0,1.04,0.0))
	var index: int = world._proxy_bins[group].size()-1
	world._refresh_proxies(center)
	_check(not index in world._proxy_exclusions[group],"remote wall proxy exists prior to scoped detail")
	world._refresh_proxies(key-Vector2i(1,0))
	_check(not index in world._proxy_exclusions[group],"a queued-but-unloaded near block retains its intact skyline")
	world._ensure_chunk(key)
	world._refresh_proxies(center,world._dirty_proxy_groups)
	_check(index in world._proxy_exclusions[group],"fine scoped wall suppresses its overlapping proxy")
	world._forget_chunk(key)
	world._refresh_proxies(center,world._dirty_proxy_groups)
	_check(not index in world._proxy_exclusions[group],"proxy returns after scoped detail unload")
	var ribbon := SurfaceTool.new()
	ribbon.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start := origin+Vector2(-3.0,35.0)
	var finish := origin+Vector2(15.0,52.0)
	var cross := start.direction_to(finish).orthogonal()
	var strips: Array[Dictionary] = [Roadway.footprint([start,finish,cross,cross,0.0])]
	var emitted: int = world._road_on_regular_cell(ribbon,key,origin,origin,strips,World.SUBDIVISIONS,false)
	_check(emitted>6,"canonical road clips into the real terrain triangles")
	var mesh := ribbon.commit()
	_check(mesh != null,"a road across a cell boundary yields a clipped surface")
	if mesh == null:
		return
	var surface := mesh.surface_get_arrays(0)
	var faces: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = surface[Mesh.ARRAY_COLOR]
	var coords: PackedVector2Array = surface[Mesh.ARRAY_TEX_UV]
	_check(faces.size()>6,"ribbon tessellates against the actual triangulated hill")
	var center_triangles := 0
	var rim_triangles := 0
	for i in range(0,faces.size(),3):
		var mid := (faces[i]+faces[i+1]+faces[i+2])/3.0
		var map := origin+Vector2(mid.x,-mid.z)
		var delta: float = mid.y-world._rendered_height(map)-Roadway.DRAW_BIAS
		_check(mid.x>=-.002,"road stays inside the clipped terrain cell")
		if colors[i].r>.5:
			center_triangles+=1
			_check(absf(delta)<.017,"drivable top stays on the triangulated terrain without hovering")
		else:
			rim_triangles+=1
			for k in range(i,i+3):
				_check(absf(coords[k].x) >= Roadway.HALF_WIDTH-Roadway.EDGE_LIP_WIDTH-.012
					and absf(coords[k].x) <= Roadway.HALF_WIDTH+.012,"visual lip remains in the original shoulder")
			_check(absf(delta)<.11,"shallow shoulder relief remains attached to the clipped terrain")
	_check(center_triangles>2 and rim_triangles>0,"the fixture sees both real top pavement and the new visual shoulder")


func _dash_phase(t: float) -> float:
	return absf(fposmod(t+Roadway.PAINT_PERIOD*.5,Roadway.PAINT_PERIOD)-Roadway.PAINT_PERIOD*.5)

func _check_fort_road_throats(world: Node3D) -> void:
	var gates := {}
	for route: Array in World.LINKS+World.HUB_LINKS:
		for end in 2:
			var site: int = route[end]
			if site in World.FORT_IDS:
				var neighbor: Vector2 = World.POIS[route[1-end]][1]
				var throat: Vector2 = world.route_endpoint(site,neighbor)
				gates[throat] = true
	_check(gates.size()>=20,"linked roads provision the fortress gate network")
	for gate: Vector2 in gates:
		var touching := 0
		var flush := false
		for line: Array in world._roads.get(world._cell(gate),[]):
			var a: Vector2 = line[0]
			var b: Vector2 = line[1]
			if minf(gate.distance_to(a),gate.distance_to(b))>.025:
				continue
			touching += 1
			var heading := a.direction_to(b)
			var edge := Roadway.uv_at(line,gate+heading.orthogonal()*Roadway.HALF_WIDTH)
			flush = absf(absf(edge.x)-Roadway.HALF_WIDTH)<.02 and absf(_dash_phase(edge.y)-_dash_phase(gate.dot(heading)))<.03
		_check(touching==1 and flush,"gate %s has one matching open-road throat even when several feeder roads branch nearby"%gate)
