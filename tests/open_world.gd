extends SceneTree

const WORLD = preload("res://scripts/open_world.gd")
const PLAYER = preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(yes: bool, description: String) -> void:
	if not yes:
		failures += 1
		printerr("CRACKSHOT OPEN WORLD FAIL: ", description)

func _settle() -> void:
	for i in 3:
		await physics_frame

# The garrison queue is paced by presented frames. Running the whole
# fixture inside a single physics callback cannot repopulate a fortress.
func _stream_fortress(world: Node3D, at: Vector3, frame_budget: int) -> void:
	for frame in frame_budget:
		await process_frame
		await physics_frame
		world.update_view(at,false)

func _ray(world: Node3D, pos: Vector3) -> Dictionary:
	var space := world.get_world_3d().direct_space_state
	var excluded: Array[RID] = []
	for _i in 14:
		var query := PhysicsRayQueryParameters3D.create(pos+Vector3.UP*70.0,pos-Vector3.UP*70.0,1,excluded)
		var hit := space.intersect_ray(query)
		if hit.is_empty() or String(hit.collider.name)=="TerrainCollision":
			return hit
		excluded.append(hit.rid)
	return {}

func _run() -> void:
	var world := WORLD.new()
	root.add_child(world)
	var world_area: float = pow(WORLD.SIDE_METERS / 1609.344, 2)
	expect(absf(world_area-40.0)<0.0001,"world contains forty square miles")
	expect(world.contains_position(Vector3(WORLD.HALF-1,0,WORLD.NORTH-WORLD.SIDE_METERS+1)) and not world.contains_position(Vector3(WORLD.HALF+1,0,WORLD.NORTH-2)), "width and base traversal anchors span full world")
	expect(is_equal_approx(world.height_at(Vector2.ZERO), WORLD.ENTRY_HEIGHT), "elevation meets the garage exit")
	expect(world.height_at(Vector2(1180,615)) < WORLD.WATER_LEVEL and world.height_at(Vector2(2440,3020)) > 130.0, "lake terrain lower than water; skyline has genuine mountain elevation")
	expect(WORLD.POIS.size()==37 and WORLD.BASINS.size()==8, "authored settlements, anomalies and brine occupy the expanded world")
	var palette: Dictionary = {}
	for offset: float in [0.0,760.0,3000.0,4600.0,7300.0,9400.0]:
		palette[world.biome_at(Vector2(0,offset))] = true
	expect(palette.size()==6,"six distinct region palettes across the playfield")
	var stamp := Time.get_ticks_msec()
	world.update_view(Vector3(0,0.1,WORLD.NORTH-0.5),false)
	var initial_time := Time.get_ticks_msec()-stamp
	await _settle()
	expect(not _ray(world,Vector3(0,0,WORLD.NORTH-0.5)).is_empty(), "terrain collision faces upwards at the exit")
	var fort: Vector2 = WORLD.POIS[16][1]
	var guard_h := world.height_at(fort)
	var fort_at := Vector3(fort.x,guard_h,WORLD.NORTH-fort.y)
	await _stream_fortress(world,fort_at,36)
	await _settle()
	expect(world._fort_live.size() >= 28 and world._fort_live.size() <= WORLD.FORT_VISIBLE_MAX, "densely populated playable fortress has a bounded live crowd")
	if world.enemies.is_empty() or world._fort_live.is_empty():
		quit(1)
		return
	expect(world.enemies[0].exterior_creature, "fortress defenders have nonliving Remnant forms")
	expect(WORLD.FORT_IDS.size()==11,"eleven original outpost sites expanded to fortresses")
	var total_area_miles := 0.0
	for id: int in WORLD.FORT_IDS:
		var bounds := world.fort_bounds(id)
		total_area_miles += bounds.get_area()/pow(1609.344,2)
		expect(world.fort_garrison_size(id)==4*int(world._fort_original_counts[id]),"fortress %d has exactly 4× the FT13 roster"%id)
		expect(bounds.position.x>=-WORLD.HALF and bounds.end.x<=WORLD.HALF and bounds.position.y>=0 and bounds.end.y<=WORLD.SIDE_METERS,
			"exact fortress footprint %d is wholly inside the basin" %id)
		for other: int in WORLD.FORT_IDS:
			if id != other:
				expect(not bounds.intersects(world.fort_bounds(other)),"nonoverlapping mile-square fortress yards")
	expect(absf(total_area_miles-1.375)<0.0001,"every fortress fills one eighth square mile")
	var center_chunk: Node3D = world.chunks[world._cell(fort)]
	expect(center_chunk.get_node_or_null("FortressDistrict")!=null and world.fort_index_at(fort)==16,
		"actual streamed district architecture present at the fortress command grid")
	var gate: Vector2 = world.route_endpoint(16,WORLD.HUB_MAP)
	expect(absf(gate.distance_to(fort)-WORLD.FORT_HALF)<0.01,"roads run to the nearest physical perimeter gate")
	var elevated := 0
	var slots := world._fort_slots(world._cell(fort),16)
	var reserved: int = world._fort_tile_counts[world._cell(fort)]
	for j in reserved:
		var point: Vector3 = slots[j]
		if point.y-world.height_at(Vector2(point.x,point.z))>3.0:
			elevated += 1
	expect(elevated>=3,"fortress also places guards on accessible upper-level sockets")
	var original_guard: CharacterBody3D = world._fort_live.values().front()
	var encounter_id: String = original_guard.get_meta("encounter_id")
	original_guard.take_damage(10000)
	expect(not original_guard.enabled, "world enemies can be defeated")
	var player: CharacterBody3D = PLAYER.new()
	for action: String in ["move_left","move_right","move_forward","move_back","sprint","crouch","jump","dash"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var route_start: Vector2 = WORLD.HUB_MAP+Vector2(33.0,59.0)
	var start := Vector3(route_start.x,world.height_at(route_start)+0.10,WORLD.NORTH-route_start.y)
	world.update_view(start,false)
	root.add_child(player)
	player.position = start
	await _settle()
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 194:
		world.update_view(player.global_position,false)
		await physics_frame
	Input.action_release("move_forward")
	Input.action_release("sprint")
	var expected_ground: float = world.height_at(Vector2(player.global_position.x,WORLD.NORTH-player.global_position.z))
	expect(player.global_position.z < start.z-34.0 and absf(player.global_position.y-expected_ground)<1.2, "real player sprints beyond the new north exit and stays on terrain: %s" % player.global_position)
	var coarse_has_mesh := false
	for tile: MeshInstance3D in world._coarse.values():
		coarse_has_mesh = coarse_has_mesh or tile.mesh != null
	expect(coarse_has_mesh and world._coarse.size() <= 25, "coarse horizon covers beyond detail with a bounded visual-only mesh budget")
	var far := route_start+Vector2(0,220.0)
	var distant_ray := _ray(world,Vector3(far.x,world.height_at(far),WORLD.NORTH-far.y))
	expect(not distant_ray.is_empty(),"terrain past normal close range still blocks long rifle shots")
	var origin: Vector3 = world.spawn_at_base()
	expect(absf(origin.x)<30.0 and absf((WORLD.NORTH-origin.z)-WORLD.SIDE_METERS/2.0)<30.0, "default spawn deck is central rather than on edge")
	expect(world._route_feature_positions.size()>=75 and world._roads.size()>=250, "authored roads and four interstitial feature types bridge distant settlements")
	var post: Vector2 = WORLD.POIS[11][1]
	var post_center := Vector3(post.x,world.height_at(post),WORLD.NORTH-post.y)
	world.update_view(post_center,false)
	await _settle()
	var post_node := root.find_child("CINDER_NEST",true,false) as Node3D
	expect(is_instance_valid(post_node) and post_node.has_meta(&"frontier_spawn_offsets"), "nearby settlement has the traversable dense compound, not the old huts")
	var console := post_center+Vector3(0,0,30)
	expect(not world.try_survey(console), "living guards prevent bringing the dispatch relay online")
	for e in world.enemies:
		if e.get_meta(&"encounter_id","").begins_with("11:"):
			e.take_damage(10000.0)
	expect(world.try_survey(console) and world.is_secured(11), "clear the compound and activate the dispatch relay")
	var terrain_windows := [Vector2(242,352), Vector2(1180,615), Vector2(890,1615), Vector2(-920,3400), Vector2(1540,5650), Vector2(-2900,7290), Vector2(3960,9300), Vector2(WORLD.HALF-4,WORLD.SIDE_METERS-4)]
	for p: Vector2 in terrain_windows:
		var height := world.height_at(p)
		var at := Vector3(p.x,height,WORLD.NORTH-p.y)
		world.update_view(at,false)
		await _settle()
		var hit := _ray(world,at)
		expect(not hit.is_empty() and absf(hit["position"].y-height)<13.0, "terrain has real loaded collisions near %s" % str(p))
		expect(world.colliders.size()<=25 and world._flora_collision.size()<=9 and world.chunks.size()<=81 and world._proxy_nodes.size()<=25,"active streaming budgets remain bounded")
	await _stream_fortress(world,fort_at,38)
	expect(world._defeated.has(encounter_id) and not world._fort_live.has(encounter_id), "defeated fortress guard stays defeated across unload/reload")
	world.reset_encounters()
	await _stream_fortress(world,fort_at,38)
	var restored: CharacterBody3D = world._fort_live.get(encounter_id)
	expect(is_instance_valid(restored) and restored.enabled and restored.health == restored.max_health, "manual encounter reset restores recorded fortress guard")
	if failures == 0:
		print("CRACKSHOT OPEN WORLD PASS: verified area, one-eighth-mile footprints, exact 4x forces, streamed crowd, floor spawns, and encounter persistence; initial stream %s ms" % initial_time)
	quit(0 if failures == 0 else 1)
