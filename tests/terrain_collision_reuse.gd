extends SceneTree

const WORLD := preload("res://scripts/open_world.gd")
const MARKED := Vector3(-819.6,5.09,-5608.67)
var failures := 0

class CountedWorld extends WORLD:
	var height_calls := 0
	func _height_sample(p: Vector2,key: Vector2i) -> float:
		height_calls += 1
		return super(p,key)

func _initialize() -> void:
	call_deferred("_run")

func check(yes: bool, label: String) -> void:
	if not yes:
		failures += 1
		printerr("TERRAIN COLLISION REUSE FAIL: ",label)

func _fitted(body: StaticBody3D) -> ConcavePolygonShape3D:
	return (body.get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D

func _ray(world: Node3D, at: Vector3) -> Dictionary:
	return world.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(at+Vector3.UP*.6,at-Vector3.UP*.6,1))

func _run() -> void:
	var world := CountedWorld.new()
	world.expansion_mode = int("--standard" not in OS.get_cmdline_user_args())
	root.add_child(world)
	world.update_view(MARKED,false,true)
	var center: Vector2i = world._cell(world._map(MARKED))
	var witness := center+Vector2i(-WORLD.SHOT_RADIUS,0)
	world._ensure_chunk(witness)
	world._set_collision(witness,true)
	var holder: Node3D = world.chunks[witness]
	var terrain := holder.get_node("Terrain") as MeshInstance3D
	var layout: Array = terrain.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = layout[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = layout[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = layout[Mesh.ARRAY_COLOR]
	var wet: PackedVector2Array = layout[Mesh.ARRAY_TEX_UV2]
	var indices: PackedInt32Array = layout[Mesh.ARRAY_INDEX]
	var row := WORLD.SUBDIVISIONS+1
	check(vertices.size()==row*row and normals.size()==vertices.size() and colors.size()==vertices.size()
		and wet.size()==vertices.size() and indices.size()==WORLD.SUBDIVISIONS*WORLD.SUBDIVISIONS*6,
		"one typed grid contains all existing surface attributes and triangle records")
	check(indices.slice(0,6)==PackedInt32Array([0,row,1,row,row+1,1])
		and indices[-2]==row*row-1 and vertices[0].x==0.0 and vertices[0].z==0.0,
		"fine terrain keeps the original diagonal and winding at every tile corner")
	var neighbor := witness+Vector2i.RIGHT
	world._ensure_chunk(neighbor)
	var other: Node3D = world.chunks[neighbor]
	var other_geometry: Array = (other.get_node("Terrain") as MeshInstance3D).mesh.surface_get_arrays(0)
	var other_vertices: PackedVector3Array = other_geometry[Mesh.ARRAY_VERTEX]
	var other_normals: PackedVector3Array = other_geometry[Mesh.ARRAY_NORMAL]
	var other_wet: PackedVector2Array = other_geometry[Mesh.ARRAY_TEX_UV2]
	var compatible: bool = other_geometry[Mesh.ARRAY_INDEX]==indices
	for y in row:
		var edge := y*row+row-1
		var next := y*row
		compatible = compatible and normals[edge].distance_to(other_normals[next])<.0005 \
			and holder.to_global(vertices[edge]).distance_to(other.to_global(other_vertices[next]))<.0001 \
			and wet[edge].distance_to(other_wet[next])<.0005
	check(compatible,"neighbor tiles share indices and exact normal, height, and rain data across the seam")
	var before: StaticBody3D = world.colliders[witness]
	var stable := _fitted(before)
	var old_rid := before.get_rid()
	await physics_frame
	var map: Vector2 = world._origin(witness)+Vector2(63.25,59.75)
	var at: Vector3 = world._world(map,world._rendered_height(map))
	var old_hit := _ray(world,at)
	check(old_hit.get("collider",null)==before,"archived crossing fixture hits the real active terrain surface")

	world.update_view(MARKED+Vector3(128.0,0,0),false,true)
	check(world.chunks.get(witness)==holder and not world.colliders.has(witness) and before.collision_layer==0,
		"one-cell crossing keeps visible terrain but synchronously removes its distant solid")
	await process_frame
	await physics_frame
	check(_ray(world,at).get("rid",RID())!=old_rid,"disabled terrain is no longer ray-active")
	world.update_view(MARKED,false,true)
	for i in 25:
		if world.colliders.has(witness):
			break
		await process_frame
		await physics_frame
		world.update_view(MARKED,false)
	var resumed := world.colliders.get(witness) as StaticBody3D
	check(resumed!=null,"returning across the same boundary streams terrain collision back")
	if resumed==null:
		quit(1)
		return
	check(_fitted(resumed)==stable and _fitted(resumed).get_faces()==stable.get_faces()
		and terrain==holder.get_node("Terrain"),"returning tile reuses the exact fitted resource and every face")
	await process_frame
	await physics_frame
	var new_hit := _ray(world,at)
	check(new_hit.get("collider",null)==resumed and old_hit.has("position") and new_hit.has("position")
		and Vector3(old_hit.get("position",Vector3.ZERO)).distance_to(Vector3(new_hit.get("position",Vector3.ONE)))<.0001,
		"the restored collider returns the identical surface height")

	var budget_total := 0
	var cold := PackedInt32Array()
	var warm := PackedInt32Array()
	for i in 16:
		var start := Time.get_ticks_usec()
		var sample := terrain.mesh.create_trimesh_shape()
		cold.append(Time.get_ticks_usec()-start)
		check(sample!=null,"cold reference is the normal terrain shape")
		world._set_collision(witness,false)
		start=Time.get_ticks_usec()
		world._set_collision(witness,true)
		warm.append(Time.get_ticks_usec()-start)
		check(_fitted(world.colliders[witness])==stable,"all 16 repeated activations avoid a new shape")
	cold.sort()
	warm.sort()
	check("_dormant_terrain" in world,"the warmed resource belongs to a bounded dormant pool")
	if "_dormant_terrain" in world:
		var pool: Dictionary = world.get("_dormant_terrain")
		world._set_collision(witness,false)
		check(pool.has(witness),"dormant pool records the previously loaded tile")
		world._forget_chunk(witness)
		check(not pool.has(witness),"fully unloading a fine tile invalidates its dormant resource")
		for key: Vector2i in world.colliders.keys().slice(0,13):
			world._set_collision(key,false)
			budget_total+=1
		check(budget_total>9 and pool.size()==9,"only the latest nine dormant tiles survive a larger release batch")
	# Adjacent standalone streamed tiles reuse some actual expensive
	# height probes, without altering berth, wetness or collision geometry.
	var probe_tile: Vector2i = center+Vector2i(2,2)
	var next_tile := probe_tile+Vector2i.RIGHT
	world._fine_edge_heights.clear()
	world._ensure_chunk(probe_tile)
	world.height_calls = 0
	world._ensure_chunk(next_tile)
	var reusable_calls := world.height_calls
	var reused_holder: Node3D = world.chunks[next_tile]
	var reused_layout: Array = reused_holder.get_node("Terrain").mesh.surface_get_arrays(0)
	world._set_collision(next_tile,true)
	var reused_faces := _fitted(world.colliders[next_tile]).get_faces()
	world._forget_chunk(next_tile)
	world._fine_edge_heights.clear()
	world.height_calls = 0
	world._ensure_chunk(next_tile)
	var direct_calls := world.height_calls
	var direct_holder: Node3D = world.chunks[next_tile]
	world._set_collision(next_tile,true)
	check(reusable_calls<direct_calls and reused_layout==direct_holder.get_node("Terrain").mesh.surface_get_arrays(0)
		and reused_faces==_fitted(world.colliders[next_tile]).get_faces(),
		"cold neighboring tile evaluates fewer height samples with identical complete mesh and collision faces")
	for i in WORLD.FINE_EDGE_CACHE_TILES+2:
		world._recent_fine_edge_height_bin(Vector2i(900+i,900))
	check(world._fine_edge_heights.size()==WORLD.FINE_EDGE_CACHE_TILES,
		"the recent edge cache evicts old entries independently of the resident collision pool")
	# The cached axes must match individual map-to-cell conversion at both
	# authored seams and clipped outer corners, even with padded normals.
	var lo := world._grid_min()
	var hi := world._grid_max()
	var verified := 0
	for key: Vector2i in [Vector2i(0,0),Vector2i(hi,hi),Vector2i(lo,hi),Vector2i(hi,lo)]:
		world._fine_edge_heights.clear()
		world._ensure_chunk(key)
		var origin := world._origin(key)
		var step := world._cell_extent(key)/WORLD.SUBDIVISIONS
		var samples: PackedFloat32Array = world._terrain_samples[key]
		var original := PackedFloat32Array()
		for y in row:
			for x in row:
				var sample := origin+Vector2(x*step.x,y*step.y)
				original.append(world.height_at(sample))
		check(samples==original,"boundary grid heights match the direct sampler")
		verified+=original.size()
	print("TERRAIN AXIS REUSE: %d boundary vertices match direct sampling"%verified)
	print("TERRAIN EDGE HEAT: direct %d height queries; neighboring tile %d; immutable mesh and collision"%[direct_calls,reusable_calls])
	print("TERRAIN COLLISION REUSE tile samples: raw shape median %d us; warm full activation median %d us; %d release candidates" % [
		cold[8],warm[8],budget_total])
	if failures==0:
		print("CRACKSHOT TERRAIN COLLISION REUSE PASS")
	quit(0 if failures==0 else 1)
