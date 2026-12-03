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

func _ray(world: Node3D, pos: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(pos+Vector3.UP*70.0,pos-Vector3.UP*70.0,1)
	return world.get_world_3d().direct_space_state.intersect_ray(query)

func _run() -> void:
	var world := WORLD.new()
	root.add_child(world)
	var world_area: float = pow(WORLD.SIDE_METERS / 1609.344, 2)
	expect(absf(world_area-40.0)<0.0001,"world contains forty square miles")
	expect(world.contains_position(Vector3(WORLD.HALF-1,0,WORLD.NORTH-WORLD.SIDE_METERS+1)) and not world.contains_position(Vector3(WORLD.HALF+1,0,WORLD.NORTH-2)), "width and base traversal anchors span full world")
	expect(is_equal_approx(world.height_at(Vector2.ZERO), WORLD.ENTRY_HEIGHT), "elevation meets the garage exit")
	expect(world.height_at(Vector2(120,745)) < WORLD.WATER_LEVEL and world.height_at(Vector2(2440,3020)) > 130.0, "lake terrain lower than water; skyline has genuine mountain elevation")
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
	expect(world.enemies.size() >= 4 and world.enemies[0].exterior_creature, "first outpost spawns world-only supernatural enemies")
	var original_guard: CharacterBody3D = world.enemies.front()
	var encounter_id: String = original_guard.get_meta("encounter_id")
	original_guard.take_damage(10000)
	expect(not original_guard.enabled, "world enemies can be defeated")
	var player: CharacterBody3D = PLAYER.new()
	for action: String in ["move_left","move_right","move_forward","move_back","sprint","crouch","jump","dash"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	root.add_child(player)
	player.position = Vector3(0,0.06,WORLD.NORTH-0.7)
	await _settle()
	Input.action_press("move_forward")
	Input.action_press("sprint")
	for i in 194:
		world.update_view(player.global_position,false)
		await physics_frame
	Input.action_release("move_forward")
	Input.action_release("sprint")
	expect(player.global_position.z < WORLD.NORTH-35.0 and player.global_position.y > -0.2,"real player sprints from the exit and stays on terrain")
	var coarse_has_mesh := false
	for tile: MeshInstance3D in world._coarse.values():
		coarse_has_mesh = coarse_has_mesh or tile.mesh != null
	expect(coarse_has_mesh and world._coarse.size() <= 25, "coarse horizon covers beyond detail with a bounded visual-only mesh budget")
	var distant_ray := _ray(world,Vector3(0,world.height_at(Vector2(0,240.0)),WORLD.NORTH-240.0))
	expect(not distant_ray.is_empty(),"terrain past normal close range still blocks long rifle shots")
	var origin: Vector3 = world.spawn_at_base()
	expect(absf(origin.x)<30.0 and absf((WORLD.NORTH-origin.z)-WORLD.SIDE_METERS/2.0)<30.0, "default spawn deck is central rather than on edge")
	expect(world._route_feature_positions.size()>=90 and world._roads.size()>=300, "authored roads and four interstitial feature types bridge distant settlements")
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
	var terrain_windows := [Vector2(242,352), Vector2(120,745), Vector2(890,1615), Vector2(-920,3400), Vector2(1540,5650), Vector2(-2900,7290), Vector2(3960,9300), Vector2(WORLD.HALF-4,WORLD.SIDE_METERS-4)]
	for p: Vector2 in terrain_windows:
		var height := world.height_at(p)
		var at := Vector3(p.x,height,WORLD.NORTH-p.y)
		world.update_view(at,false)
		await _settle()
		var hit := _ray(world,at)
		expect(not hit.is_empty() and absf(hit["position"].y-height)<13.0, "terrain has real loaded collisions near %s" % str(p))
		expect(world.colliders.size()<=25 and world._flora_collision.size()<=9 and world.chunks.size()<=81 and world._proxy_nodes.size()<=25,"active streaming budgets remain bounded")
	world.update_view(Vector3(0,0.1,WORLD.NORTH-0.5),false)
	var restored: CharacterBody3D
	for e: CharacterBody3D in world.enemies:
		if e.get_meta("encounter_id") == encounter_id:
			restored = e
			break
	expect(is_instance_valid(restored) and not restored.enabled, "defeated encounter stays defeated across unload/reload")
	world.reset_encounters()
	expect(restored.enabled and restored.health == restored.max_health, "manual encounter reset restores health")
	if failures == 0:
		print("CRACKSHOT OPEN WORLD PASS: verified area, entry collision, sprint, far-edge terrain, encounter persistence; initial stream %s ms" % initial_time)
	quit(0 if failures == 0 else 1)
