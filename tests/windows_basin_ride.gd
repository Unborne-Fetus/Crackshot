extends SceneTree
## Post-restart reliability coverage for the reported Basin stretch. The
## archived footage starts after the reported crash; this is not a crash repro.
const Game := preload("res://scripts/main.gd")
const Save := preload("res://scripts/campaign_save.gd")
const Rider := preload("res://scripts/player.gd")
const World := preload("res://scripts/open_world.gd")
const RESTART_POSE := Vector3(1517.74,9.19,-5789.66)
const RIDE_CHECKPOINT := Vector3(859.39,8.67,-6187.29)
const MAX_RIDE_TICKS := 840
const COLONY_ID := 23
const STRESS_ROUTE := [
	Vector2(859.39,-6187.29),Vector2(873.55,-6181.94),Vector2(901.96,-6165.69),
	Vector2(936.32,-6145.72),Vector2(982.82,-6112.31),Vector2(1044.83,-6078.05),
	Vector2(1108.63,-6039.66),Vector2(1168.73,-6000.89),Vector2(1230.61,-5959.11),
	Vector2(1274.33,-5938.87),
]

class LocalGame extends Game:
	# Never restore a real pairing or upload when a developer runs this test.
	func _install_playtest_stream() -> void:
		pass

var failures := 0
const FIXTURE_DIRECTORY := "user://qa_windows_basin_ride"
var prefix := FIXTURE_DIRECTORY.path_join("checkpoint")

func _initialize() -> void:
	call_deferred(&"_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		failures += 1
		printerr("WINDOWS BASIN RIDE FAIL: ",label)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var fixture := ""
	for arg: String in args:
		if arg=="--fixture" or arg.begins_with("--fixture="):
			var requested := arg.trim_prefix("--fixture=")
			if not fixture.is_empty() or requested not in ["moving","parked"]:
				check(false,"specify a single --fixture=moving or --fixture=parked")
				quit(1)
				return
			fixture=requested
		if arg.begins_with("--expected-version="):
			var expected := arg.trim_prefix("--expected-version=")
			var packaged := str(ProjectSettings.get_setting("application/config/version",""))
			if packaged!=expected:
				check(false,"embedded version %s does not match %s"%[packaged,expected])
				quit(1)
				return
	if args.has("--seed-riding-checkpoint"):
		if not fixture.is_empty():
			check(false,"--fixture selects continuation only; seed without it")
			quit(1)
			return
		var err := DirAccess.make_dir_recursive_absolute(FIXTURE_DIRECTORY)
		check(err==OK and _seed_checkpoint("ride",RIDE_CHECKPOINT) and _seed_checkpoint("parked",RESTART_POSE),
			"real save helper writes isolated fixtures for the next process")
		if failures==0:
			print("CRACKSHOT RIDING CHECKPOINT SEEDED")
		quit(int(failures>0))
		return
	if fixture!="parked":
		var game := await _resume_checkpoint("ride",RIDE_CHECKPOINT)
		if game!=null:
			await _ride(game)
			_release_scene(game)
			await process_frame
	if fixture!="moving":
		var game := await _resume_checkpoint("parked",RESTART_POSE)
		if game!=null:
			for frame in 60:
				await physics_frame
			check(game.player.is_on_floor() and not game.dead and game.player.global_position.distance_to(RESTART_POSE)<.15,
				"the second recorded restart position remains stable for 60 live physics ticks")
			_release_scene(game)
			await process_frame
	for tag: String in ["ride","parked"]:
		var profile := prefix+"-"+tag
		Save.clear([profile+".run.cfg",profile+".reward.cfg",profile+".audio.cfg",profile+".graphics.cfg"])
	DirAccess.remove_absolute(FIXTURE_DIRECTORY)
	if failures==0:
		if fixture=="moving":
			print("CRACKSHOT COLD RIDING MOVING PASS: live mounted ride, wide horizon and bounded streaming")
		elif fixture=="parked":
			print("CRACKSHOT COLD RIDING PARKED PASS: older checkpoint stable for 60 live physics ticks")
		else:
			print("CRACKSHOT COLD RIDING PASS: two cold checkpoint loads, live mounted ride, wide horizon and bounded streaming")
	quit(int(failures>0))

func _seed_checkpoint(tag: String,at: Vector3) -> bool:
	var profile := prefix+"-"+tag
	var reward := ConfigFile.new()
	reward.set_value("meta","layout",Game.REWARD_LAYOUT)
	reward.set_value("unlock","motorcycle",true)
	reward.set_value("loadout","reward","motorcycle")
	var data := {"position":at}
	if tag=="ride":
		data["atlas_pin"] = {"map":World.POIS[COLONY_ID][1],"site":COLONY_ID,"waypoint":&""}
	return Save.write(profile+".run.cfg",data) and reward.save(profile+".reward.cfg")==OK

func _resume_checkpoint(tag: String,at: Vector3) -> LocalGame:
	var profile := prefix+"-"+tag
	var game := LocalGame.new()
	game.campaign_save_path = profile+".run.cfg"
	game.reward_save_path = profile+".reward.cfg"
	game.audio_settings_path = profile+".audio.cfg"
	game.graphics_settings_path = profile+".graphics.cfg"
	var seeded: bool = Save.read(game.campaign_save_path).get("position")==at and FileAccess.file_exists(game.reward_save_path)
	check(seeded,"fresh process reads the fixture from --seed-riding-checkpoint")
	if not seeded:
		game.free()
		return null
	root.add_child(game)
	var world := game.arena.open_world as World
	# Apply the same radius used by Windows' Field default on other
	# desktop hosts too. Do not alter the user's saved graphics settings.
	world.set_graphics_horizon(World.horizon_group_radius(true))
	var key := world._cell(world._map(at))
	var base_key := world._cell(world._map(world.spawn_at_base()))
	for frame in 8:
		await physics_frame
	var staged: Node = world.colliders.get(key)
	check(game.play_button.text=="CONTINUE" and is_instance_valid(staged)
		and world._focus==key and not world.chunks.has(base_key),
		"cold title warms only the far saved checkpoint")
	game.play_button.pressed.emit()
	game._apply_capture_state(1.0,true)
	check(game.player.global_position.distance_to(at)<.09 and world.colliders.get(key)==staged,
		"Continue restores the checkpoint and reuses the staged terrain body")
	if tag=="ride":
		check(game.atlas._pinned_site==COLONY_ID and game.atlas.navigation_pin_title=="Farlight Colony",
			"named navigation pin survives cold packaged Continue")
	else:
		check(not game.atlas.navigation_pin.is_finite(),"an older checkpoint without a pin still resumes")
	for frame in 10:
		await physics_frame
	check(game.player.is_on_floor() and game.player.active and game.arena.is_physics_processing(),
		"live arena and player are active and grounded after Continue")
	check(game.reward_mode==&"motorcycle" and game.commander_rewards.has(&"motorcycle"),
		"restart restores the already-earned motorcycle from the isolated reward file")
	return game

func _ride(game: LocalGame) -> void:
	var rider := game.player as Rider
	var world := game.arena.open_world as World
	var path := PackedVector2Array(STRESS_ROUTE)
	var cumulative := PackedFloat32Array([0.0])
	for i in range(1,path.size()):
		cumulative.append(cumulative[-1]+path[i].distance_to(path[i-1]))
	var direction := path[0].direction_to(path[1])
	rider.rotation.y = atan2(-direction.x,-direction.y)
	var use := InputEventAction.new()
	use.action = &"reward_use"
	use.pressed = true
	game._input(use)
	check(rider.motorcycle_active,"mounted through the production gear action")
	if not rider.motorcycle_active:
		return
	Input.action_press(&"move_forward")
	var progress := 0.0
	var peak_speed := 0.0
	var grounded := 0
	var ticks := 0
	var max_tiles := 0
	var max_horizon := 0
	var contacts_crossed: Dictionary = {}
	var finished := false
	for tick in MAX_RIDE_TICKS:
		var p := Vector2(rider.global_position.x,rider.global_position.z)
		if not rider.global_position.is_finite() or not rider.velocity.is_finite() or not rider.motorcycle_active or game.dead:
			break
		var near_distance := INF
		var along := progress
		for i in path.size()-1:
			if cumulative[i]>progress+45.0 or cumulative[i+1]<progress-20.0:
				continue
			var near := Geometry2D.get_closest_point_to_segment(p,path[i],path[i+1])
			if near.distance_squared_to(p)<near_distance:
				near_distance = near.distance_squared_to(p)
				along = cumulative[i]+path[i].distance_to(near)
		progress = maxf(progress,along)
		peak_speed = maxf(peak_speed,rider.motorcycle_speed())
		grounded += int(rider.is_on_floor())
		ticks += 1
		max_tiles = maxi(max_tiles,world.chunks.size())
		max_horizon = maxi(max_horizon,world._coarse.size())
		var key := world._cell(world._map(rider.global_position))
		if world.colliders.has(key):
			contacts_crossed[key] = true
		if progress>=cumulative[-1]-9.0 and p.distance_to(path[-1])<14.0:
			finished = true
			break
		var destination := _point(path,cumulative,minf(cumulative[-1],progress+12.5))
		var heading := p.direction_to(destination)
		var yaw := atan2(-heading.x,-heading.y)
		var steer := clampf(wrapf(yaw-rider.rotation.y,-PI,PI)*4.3,-1.0,1.0)
		Input.action_press(&"move_left",maxf(0.0,steer))
		Input.action_press(&"move_right",maxf(0.0,-steer))
		await physics_frame
	for action: StringName in [&"move_forward",&"move_left",&"move_right"]:
		Input.action_release(action)
	print("BASIN RIDE path=%.1f/%.1f m, %d ticks, top %.1f m/s, floor %d, detail %d, horizon %d, collision cells %d at %s"%[
		progress,cumulative[-1],ticks,peak_speed,grounded,max_tiles,max_horizon,contacts_crossed.size(),rider.global_position])
	check(finished and rider.motorcycle_active and not game.dead,
		"motorcycle drives the recorded post-restart route using live physics under the tick bound")
	check(peak_speed>64.0 and grounded>=floori(ticks*.75) and contacts_crossed.size()>=4,
		"ride uses speed, real footing and several streamed terrain collision cells")
	check(world._effective_horizon_radius()==World.WINDOWS_COARSE_RADIUS and max_horizon>25
		and max_horizon<=World.COARSE_CELLS*World.COARSE_CELLS and max_tiles<=81,
		"wide desktop horizon runs while streamed coarse and fine allocations stay bounded")
	if finished:
		var end := rider.global_position
		game._pause(false)
		var result := Save.read(game.campaign_save_path)
		var updated: Vector3 = result.get("position",Vector3.INF)
		check(updated.distance_to(end)<.18,"the ride can pause and save its live new checkpoint")
		check(result.get("atlas_pin",{}).get("site")==COLONY_ID,"saving the ridden checkpoint retains its pinned destination")

func _point(path: PackedVector2Array,cumulative: PackedFloat32Array,at: float) -> Vector2:
	for i in range(1,path.size()):
		if at<=cumulative[i]:
			return path[i-1].lerp(path[i],inverse_lerp(cumulative[i-1],cumulative[i],at))
	return path[-1]

func _release_scene(game: LocalGame) -> void:
	game.queue_free()
