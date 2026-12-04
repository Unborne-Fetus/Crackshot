extends SceneTree

const Basin := preload("res://scripts/open_world.gd")
# A repeatable fast travel line through Ghostlight's different districts.
# Stops and turns exercise the queue around chunk edges as well as its gate.
const PATH := [Vector2(0,5870),Vector2(0,6205),Vector2(0,6255),
	Vector2(-158,6285),Vector2(-278,6350),Vector2(-272,6467),
	Vector2(-165,6467),Vector2(-45,6294)]
const CRUISE := 67.0
var failures := 0

func _initialize() -> void: call_deferred(&"_run")

func check(ok: bool, note: String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT FORTRESS STREAMING FAIL: ",note)

func _run() -> void:
	var world := Basin.new()
	root.add_child(world)
	var observed := {}
	var closest_spawn := INF
	var prewarmed := false
	var max_active := 0
	var max_live := 0
	for index in range(PATH.size()-1):
		var from: Vector2 = PATH[index]
		var to: Vector2 = PATH[index+1]
		var ticks := ceili(from.distance_to(to)*60.0/CRUISE)
		for tick in ticks:
			var at := from.lerp(to,float(tick)/float(ticks))
			var player: Vector3 = world._world(at,world._rendered_height(at)+0.07)
			world.update_view(player,true)
			var active := 0
			for id: String in world._fort_live:
				var guard: CharacterBody3D = world._fort_live[id]
				if not is_instance_valid(guard):
					continue
				active+=int(guard.active)
				if observed.get(id,-1)!=guard.get_instance_id():
					# A reloaded socket counts as a new visual appearance.
					var point: Vector2 = world._map(guard.global_position)
					var dist := at.distance_to(point)
					observed[id] = guard.get_instance_id()
					closest_spawn = minf(closest_spawn,dist)
					prewarmed = prewarmed or (dist>155.0 and guard.visible and not guard.active)
			max_active = maxi(max_active,active)
			max_live = maxi(max_live,world._fort_live.size())
			await physics_frame
	check(prewarmed,"the actual approach shows dormant defenders beyond engagement distance")
	check(closest_spawn>=41.98,"no defender materializes alongside the player (closest %.2f m)"%closest_spawn)
	check(max_active>=30 and max_active<=Basin.FORT_ACTIVE_MAX and max_live<=Basin.FORT_VISIBLE_MAX,
		"real district stays defended without increasing the live or active limits")
	check(world.fort_garrison_size(16)==Basin.FORT_DEFENDER_MULTIPLIER*world._fort_original_counts[16],
		"authored Ghostlight garrison size is unchanged")
	check(is_instance_valid(world._commander) and world._commander.get_meta(&"encounter_id", "")=="900016:0",
		"Ghostlight commander still streams through the separate existing path")
	if failures==0:
		print("CRACKSHOT FORTRESS STREAMING PASS: fast Ghostlight approach, closest spawn %.2f m, peak active %d, peak visible %d"%[closest_spawn,max_active,max_live])
	quit(int(failures>0))
