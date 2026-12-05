extends SceneTree

const Mosaic := preload("res://scripts/meridian_plant_mosaic.gd")
const View := Vector3(310.56,90.83,-5212.2)

class AuditedWorld extends "res://scripts/open_world.gd":
	var added: Dictionary
	var mosaic_usec := 0
	var peak_mosaic_usec := 0
	func _meridian_meadow(holder: Node3D,p: Vector2,extent: Vector2) -> void:
		var started := Time.get_ticks_usec()
		super._meridian_meadow(holder,p,extent)
		var elapsed := Time.get_ticks_usec()-started
		mosaic_usec += elapsed
		peak_mosaic_usec = maxi(peak_mosaic_usec,elapsed)
	func _batch(holder: Node3D,label: String,mesh: Mesh,instances: Array,colors: Array=[]) -> void:
		super._batch(holder,label,mesh,instances,colors)
		if StringName(label) in Mosaic.LABELS:
			var booked: Dictionary = added.get_or_add(holder,{})
			booked[label] = instances.duplicate()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world := AuditedWorld.new()
	root.add_child(world)
	var point: Vector2 = world._map(View)
	assert(point.is_equal_approx(Vector2(310.56,5020.7)))
	assert(absf(world._rendered_height(point)-View.y)<.015)
	var lower: Vector2i = world._cell(Mosaic.PATCH.position)
	var upper: Vector2i = world._cell(Mosaic.PATCH.end)
	var by_species := {}
	var total := 0
	var triangles := 0
	var close_count := 0
	var frames_cost := 0
	var collisions := {}
	var every_node: Array[MultiMeshInstance3D] = []
	for y: int in range(lower.y,upper.y+1):
		for x: int in range(lower.x,upper.x+1):
			var key := Vector2i(x,y)
			var started := Time.get_ticks_usec()
			world._ensure_chunk(key)
			frames_cost+=Time.get_ticks_usec()-started
			var tile: Node3D = world.chunks[key]
			var expected: Array = Mosaic.sample(Rect2(world._origin(key),Vector2.ONE*world.CELL),world._growth_clearance,world._rendered_height,world.WATER_LEVEL)
			collisions[tile] = hash(tile.get_meta(&"growth_collision"))
			var in_tile := 0
			for species: StringName in Mosaic.LABELS:
				var name_as_string := String(species)
				var plants: Array = world.added.get(tile,{}).get(name_as_string,[])
				var batch := tile.get_node_or_null(NodePath(species)) as MultiMeshInstance3D
				if plants.is_empty():
					assert(batch==null)
					continue
				var authentic: Array = expected[Mosaic.LABELS.find(species)]
				assert(plants.size()==authentic.size() and not plants.is_empty())
				assert(batch.multimesh.instance_count==plants.size() and batch.get_child_count()==0)
				assert(batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
				assert(batch.multimesh.mesh.get_faces().size()<=120)
				every_node.append(batch)
				triangles+=roundi(float(batch.multimesh.mesh.get_faces().size())/3.)*plants.size()
				in_tile += plants.size()
				total += plants.size()
				by_species[species] = int(by_species.get(species,0))+plants.size()
				for i: int in range(plants.size()):
					var pose: Transform3D = plants[i]
					assert(pose==authentic[i][1],"same deterministic sample and prefixes when tile is streamed")
					var local := pose.origin
					var map := world._origin(key)+Vector2(local.x,-local.z)
					assert(world._cell(map)==key and Mosaic.PATCH.has_point(map))
					assert(world._growth_clearance(map,9.5) and not world.road_supports_travel(world._world(map,local.y)))
					assert(absf(local.y+.025-world._rendered_height(map))<.002 and local.y>world.WATER_LEVEL)
					assert(pose.basis.y.normalized().y>.65,"roots oriented with gentle terrain slopes")
					close_count+=int(point.distance_squared_to(map)<31.*31.)
			assert(in_tile<=Mosaic.TILE_CAP)
	assert(total>=1100 and total<2000 and close_count>275 and triangles<48000 and every_node.size()<=20)
	assert(by_species.size()==5 and by_species.values().min()>100)
	var near_key: Vector2i = world._cell(point)
	world._set_collision(near_key,true)
	await physics_frame
	await physics_frame
	var ray:=PhysicsRayQueryParameters3D.create(View+Vector3.UP,View-Vector3.UP,1)
	var contact:=world.get_world_3d().direct_space_state.intersect_ray(ray)
	assert(not contact.is_empty() and String(contact.collider.name)=="TerrainCollision" and absf(contact.position.y-View.y)<.02)
	for preset: int in [2,1,0]:
		world.set_graphics_ground_foliage(preset)
		for batch: MultiMeshInstance3D in every_node:
			var inds := batch.multimesh.instance_count
			assert(batch.multimesh.visible_instance_count==(-1 if preset==0 else ceili(inds*world.UNDERGROWTH_RATIOS[preset])))
			assert(batch.visibility_range_end==world.UNDERGROWTH_RANGES[preset])
		for tile: Node3D in collisions:
			assert(hash(tile.get_meta(&"growth_collision"))==collisions[tile],"visual preset never regenerates collision")
	var elsewhere: Vector2i = world._cell(Vector2(660.,4970.))
	world._ensure_chunk(elsewhere)
	assert(not world.added.has(world.chunks[elsewhere]),"no additional meadow budget elsewhere")
	print("CRACKSHOT MERIDIAN MEADOW PASS: ",total," new plants, ",close_count," within 31m, ",triangles," triangles, ",every_node.size()," batches, ",by_species,"; added meadow CPU ",world.mosaic_usec," µs across tiles, peak ",world.peak_mosaic_usec," µs / four full tile builds ",frames_cost," µs")
	quit(0)
