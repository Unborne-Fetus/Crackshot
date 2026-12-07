extends SceneTree
const Basin := preload("res://scripts/open_world.gd")
const MARKED := Vector3(53.16,14.59,-6321.17)
var failed := 0

func _initialize() -> void: call_deferred(&"_run")
func check(ok: bool, why: String) -> void:
	if not ok:
		failed += 1
		printerr("CRACKSHOT FOREST SURVEY FAIL: ",why)

func _find(world: Node3D,id: String) -> CharacterBody3D:
	for e in world.enemies:
		if is_instance_valid(e) and e.get_meta(&"encounter_id","")==id:
			return e
	return null

func _run() -> void:
	var world := Basin.new()
	world.expansion_mode=1
	world._frontier_patrol_seed=48101
	root.add_child(world)
	var key := world._cell(Basin.FOREST_SCOUT_MARKER)
	var plan: Array = world._frontier_patrol_for(key)
	check(plan.size()==3 and plan[0]==Basin.FOREST_SCOUT_ID and plan[1].size()==2 and plan[2]==&"survey","two fixed scout markers, not player-distance spawns")
	for t in 14:
		world.update_view(MARKED,true)
		await physics_frame
	var marker := world.chunks[key].get_node_or_null("ForestSurveyRelic") as Node3D
	check(is_instance_valid(marker) and marker.global_position.distance_to(MARKED)<40.0 and marker.get_child_count()==2,
		"a bounded visible survey wreck near the recorded walk")
	var first := _find(world,"31011:0")
	var next := _find(world,"31011:1")
	check(is_instance_valid(first) and is_instance_valid(next),"both patrol actors actually stream into the Windows-size world")
	if is_instance_valid(first) and is_instance_valid(next):
		check(first.global_position.distance_to(MARKED)<65.0 and next.global_position.distance_to(first.global_position)>12.0,
			"fixed spacing keeps the clearing from feeling empty or crowding the player")
		first.take_damage(20000.0)
		world._forget_chunk(key)
		await physics_frame
		world._ensure_chunk(key)
		world._set_collision(key,true)
		check(_find(world,"31011:0")==null and _find(world,"31011:1")!=null,"streaming does not resurrect defeated scout")
	world.free()
	if failed==0:print("CRACKSHOT FOREST SURVEY PASS: marked forest leg, visible landmark, two safe placed scouts and persistent defeat")
	quit(int(failed>0))
