extends SceneTree
const World := preload("res://scripts/open_world.gd")
const Towers := preload("res://scripts/waypoint_towers.gd")
const Settlements := preload("res://scripts/friendly_frontier.gd")
const Minimap := preload("res://scripts/hud_minimap.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT RETIRED OVERWORLD FAIL: ",label)

func _run() -> void:
	# Explicitly exercise the new production path, also when this method is
	# run by a CI matrix that opts other scripts into historical layouts.
	var world := World.new()
	world.legacy_overworld_structures = false
	world.expansion_mode = 1
	root.add_child(world)
	check(world.initialized and is_instance_valid(world.base),"carrier remains")
	check(not world._roads.is_empty() and not world._tunnels.is_empty(),"roads and bore tunnels remain")
	check(world.overworld_site_visible(World.HUB_SITE) and not world.overworld_site_visible(World.GHOSTLIGHT_SITE),"retired site is no longer advertised")
	check(world._settlement_party_beacons.meridian_celebrations.size()>0,"Meridian celebrations still have their physical origins")
	var towers := Towers.new()
	root.add_child(towers)
	towers.setup(world)
	check(towers.records().is_empty(),"no old relay waypoint was registered")
	check(world.command_tower_records().is_empty(),"no old command tower is advertised")
	for bucket: Array in world._proxy_bins.values():
		for row: Array in bucket:
			check(int(row[1])==World.HUB_SITE and int(row[2])==0,"distant skyline keeps just the carrier")
	var pos := world.command_lift_position(World.GHOSTLIGHT_SITE)
	world.update_view(pos,false,true)
	var place: Vector2 = world.site_map(World.GHOSTLIGHT_SITE)
	var key: Vector2i = world._cell(place)
	var chunk: Node3D = world.chunks[key]
	check(chunk.get_node_or_null("FortressDistrict")==null and chunk.get_node_or_null("GHOSTLIGHT_STOOP")==null,"former outpost does not render or spawn colliders")
	check(world._outpost_lift==null and world.command_lift_site(pos)==-1 and world.command_lift_prompt(pos).is_empty(),"removed lift has no interaction")
	check(world._fort_live.is_empty() and world._fort_counts.is_empty(),"old garrisons are neither indexed nor active")
	var ground: float = world._rendered_height(place)
	var level: Vector3 = world._world(place,ground+.10)
	check(world.recover_retired_overworld_checkpoint(level).is_equal_approx(level),"road-level saves are preserved")
	var recovered: Vector3 = world.recover_retired_overworld_checkpoint(level+Vector3.UP*30.0)
	check(recovered.is_equal_approx(level) or recovered.is_equal_approx(world.spawn_at_base()),"vanished elevated platform has safe footing")
	var base_save: Vector3 = world.spawn_at_base()
	check(world.recover_retired_overworld_checkpoint(base_save).is_equal_approx(base_save),"Meridian saves stay at their previous location")
	var minimap := Minimap.new()
	minimap.terrain = world
	minimap._cache_roads(place)
	check(minimap._district_lines.is_empty() and not minimap._road_lines.is_empty(),"minimap retains traversable roads but not old district borders")
	minimap.free()
	var friendly: Dictionary = Settlements.sites().front()
	var friendly_cell: Vector2i = world._cell(friendly.position)
	world._ensure_chunk(friendly_cell)
	check(world.chunks[friendly_cell].get_node_or_null(String(friendly.id))==null
		and get_nodes_in_group(&"friendly_frontier_citizen").is_empty(),"no old settlement or citizen streams")
	var at: Vector2 = world._route_feature_positions[11]
	var roadside_cell: Vector2i = world._cell(at)
	var origin: Vector2 = world._origin(roadside_cell)
	var roadside := Node3D.new()
	roadside.position=world._world(origin)
	world.add_child(roadside)
	world._build_corridor(roadside,roadside_cell,origin)
	check(roadside.get_node_or_null("CorridorInfrastructureCollision")==null and roadside.get_node_or_null("CorridorInfrastructure")==null,"roadside structures leave no collision")
	towers.free()
	world.free()
	if failures==0:
		print("CRACKSHOT RETIRED OVERWORLD PASS: carrier and roads kept; legacy architecture absent")
	quit(0 if failures==0 else 1)
