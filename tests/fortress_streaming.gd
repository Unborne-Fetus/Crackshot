extends SceneTree

const Basin := preload("res://scripts/open_world.gd")
# A repeatable fast travel line through Ghostlight's different districts.
# Stops and turns exercise the queue around chunk edges as well as its gate.
const PATH := [Vector2(0,5870),Vector2(0,6205),Vector2(0,6255),
	Vector2(-158,6285),Vector2(-278,6350),Vector2(-272,6467),
	Vector2(-165,6467),Vector2(-45,6294)]
const CRUISE := 67.0
# A synthetic north-to-south Ghostlight drive along the same roadway,
# where an earlier build repeatedly replaced nearby guards with new slots.
const SOUTHBOUND := [Vector2(-5,5810),Vector2(-5,5980),Vector2(-5,6140),
	Vector2(-4,6200),Vector2(-4,6300),Vector2(-2,6380),Vector2(6,6455)]
class AuditedBasin extends Basin:
	var sample := Vector3.INF
	var nearest_live_retirement := INF
	func _drop_fort_guard(id: String,preserve: bool=true) -> void:
		var guard: CharacterBody3D = _fort_live.get(id)
		if is_instance_valid(guard) and guard.enabled and not guard.is_pursuing():
			nearest_live_retirement = minf(nearest_live_retirement,guard.global_position.distance_to(sample))
		super._drop_fort_guard(id,preserve)

var failures := 0

func _initialize() -> void: call_deferred(&"_run")

func check(ok: bool, note: String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT FORTRESS STREAMING FAIL: ",note)

func _check_southbound() -> void:
	var world := AuditedBasin.new()
	world._frontier_patrol_seed = 64011
	root.add_child(world)
	var peak := 0
	for i in range(1,SOUTHBOUND.size()):
		var a: Vector2 = SOUTHBOUND[i-1]
		var b: Vector2 = SOUTHBOUND[i]
		for frame in range(ceili(a.distance_to(b)/3.8)):
			var p := a.lerp(b,float(frame)*3.8/a.distance_to(b))
			world.sample = world._world(p,world._rendered_height(p)+.12)
			world.update_view(world.sample,true)
			peak = maxi(peak,world._fort_live.size())
			await physics_frame
	check(peak>=30 and peak<=Basin.FORT_VISIBLE_MAX,"fast southbound approach still fills its defender budget")
	check(world.nearest_live_retirement>=Basin.PATROL_APPEARANCE_RADIUS,
		"movement never swaps a nearby living defender for a new slot (nearest retirement %.2f m)"%world.nearest_live_retirement)
	world.queue_free()
	await physics_frame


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
	check(not is_instance_valid(world._commander),"Ghostlight never joins the streamed street garrison")
	var entry: Vector3 = world.command_lift_target(world.command_lift_position(16))
	check(entry.is_finite() and is_instance_valid(world._commander) and world._commander.get_meta(&"encounter_id", "")=="900016:0",
		"Ghostlight still owns its original encounter ID behind the command lift")
	world.queue_free()
	await physics_frame
	await _check_southbound()
	if failures==0:
		print("CRACKSHOT FORTRESS STREAMING PASS: fast Ghostlight approach, closest spawn %.2f m, peak active %d, peak visible %d"%[closest_spawn,max_active,max_live])
	quit(int(failures>0))
