extends SceneTree

const Basin := preload("res://scripts/open_world.gd")
const District := preload("res://scripts/fortress_district.gd")
const Guard := preload("res://scripts/enemy.gd")
var failures := 0

class Observer extends CharacterBody3D:
	var active := true
	var health := 100.0
	var is_crouched := false
	var is_sprinting := false
	var is_sliding := false

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool,note:String) -> void:
	if not ok:
		failures+=1
		printerr("GHOSTLIGHT FIXED PATROL FAIL: ",note)

func _run() -> void:
	for mode in 2:
		var world := Basin.new()
		world.expansion_mode=mode
		root.add_child(world)
		var observer := Observer.new()
		root.add_child(observer)
		observer.position=Vector3(0,400,0)
		var site := Basin.GHOSTLIGHT_SITE
		var at := world.site_map(site)
		# Use the street in the report on Windows, translated to the same
		# authored district when testing the compact Web layout.
		var marked := world._map(Vector3(-374.86,14.86,-7027.47))-Basin.GHOSTLIGHT_WINDOWS_CENTER+at
		var keys: Array[Vector2i] = []
		for key:Vector2i in world._fort_cells:
			if world._fort_cells[key][0]==site and int(world._fort_tile_counts.get(key,0))>=3:
				keys.append(key)
		keys.sort_custom(func(a:Vector2i,b:Vector2i) -> bool:
			return (world._origin(a)+world._cell_extent(a)*.5).distance_squared_to(marked) \
				< (world._origin(b)+world._cell_extent(b)*.5).distance_squared_to(marked))
		keys.resize(mini(6,keys.size()))
		for key in keys:
			world._ensure_chunk(key)
			world._set_collision(key,true)
		await physics_frame
		var checked: int = 0
		for key: Vector2i in world._fort_cells:
			if world._fort_cells[key][0]!=site:
				continue
			var origin := world._origin(key)
			var extent := world._cell_extent(key)
			var area := District.build_bounds(origin,extent,at)
			if area.size.x<16.0 or area.size.y<16.0:
				continue
			for socket:Vector2 in District._garrison_street(area,at):
				var point := District.street_patrol_end(origin,extent,at,socket)
				check(point.is_finite() and socket.distance_to(point)>=1.59
					and socket.distance_to(point)<=3.61,"each authored street spawn has a bounded, separate waypoint")
				var is_vertical := absf(absf(socket.x-area.get_center().x)-2.1)<.002
				check(absf(point.x-socket.x)<.002 if is_vertical else absf(point.y-socket.y)<.002,
					"each turnaround stays on the spawn lane axis")
				checked+=1
		check(checked>=12,"both layouts have an authored route roster")
		var tested := 0
		for key in keys:
			var origin := world._origin(key)
			var marks := world._fort_slots(key,site).duplicate()
			world._fort_sockets.erase(key)
			check(marks==world._fort_slots(key,site),"rebuilding preserves permanent spawn coordinates and ordinals")
			var unit := world._fort_unit_id(site,key)
			for slot in mini(marks.size(),4):
				var bucket: Array[CharacterBody3D] = []
				var point:Vector3=marks[slot]
				var map_at:=Vector2(point.x,point.z)
				var endpoint:=District.street_patrol_end(origin,world._cell_extent(key),at,map_at)
				var guard:=world._spawn_guard(world.chunks[key],unit,slot,map_at,origin,bucket,point.y) as Guard
				if not is_instance_valid(guard):
					check(false,"ordinary fixed spawn produced a live actor")
					continue
				var home:Vector3=guard.spawn_pos
				var turn:Vector3=guard.fixed_street_turnaround
				check(home.is_equal_approx(world._world(map_at,point.y+.11)),"spawn anchor keeps its map coordinate")
				check(turn.is_finite()==endpoint.is_finite(),"only street slots receive the fixed loop")
				if turn.is_finite() and tested<3:
					guard.player=observer
					guard.active=true
					var outward := false
					var returned := false
					var legal := true
					var reach := home.distance_to(turn)
					for frame in 360:
						await physics_frame
						var goal:Vector3=guard._roam_goal
						legal=legal and (goal==home or goal==turn)
						var walked := Vector2(home.x-guard.global_position.x,home.z-guard.global_position.z).length()
						outward=outward or (guard.is_on_floor() and goal==home and walked>maxf(.8,reach-.95))
						returned=returned or (outward and guard.is_on_floor() and walked<.85)
						if returned:
							break
					check(legal and outward and returned,
						"layout %d key %s slot %d walks and returns on two fixed marks; final %.2fm from home (reach %.1f)"%[mode,key,slot,home.distance_to(guard.global_position),reach])
					tested+=1
				world.enemies.erase(guard)
				guard.free()
				var rebuilt:=world._spawn_guard(world.chunks[key],unit,slot,map_at,origin,bucket,point.y) as Guard
				check(is_instance_valid(rebuilt) and rebuilt.spawn_pos==home and rebuilt.fixed_street_turnaround==turn,
					"stream replacement retains spawn and turnaround for the same save ID")
				if is_instance_valid(rebuilt):
					world.enemies.erase(rebuilt)
					rebuilt.free()
		check(tested>=2,"each real layout exercises multiple street guards")
		observer.free()
		world.free()
	if failures==0:
		print("CRACKSHOT GHOSTLIGHT FIXED PATROLS PASS: both layouts, real walking, fixed spawns and identical replacement")
	quit(int(failures>0))
