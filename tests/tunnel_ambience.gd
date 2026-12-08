extends SceneTree
## Continue at a real mountain-bore approach and cross both ways on foot.
## For mixer capture, run at real speed with --audio-driver Dummy --max-fps 60
## and append -- --capture-pcm. The default gate also runs at --fixed-fps 60.
const Game := preload("res://scripts/main.gd")
const Save := preload("res://scripts/campaign_save.gd")
const Bed := preload("res://scripts/world_ambience.gd")
const Tunnel := preload("res://scripts/frontier_tunnels.gd")
const World := preload("res://scripts/open_world.gd")
const Hub := preload("res://scripts/meridian_twin_keels.gd")
var errors := 0

class LocalGame extends Game:
	func _install_playtest_stream() -> void:
		pass

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		errors += 1
		printerr("TUNNEL AMBIENCE FAIL: ",what)

func frame_count(frames: int) -> void:
	for _i in frames:
		await process_frame

func point(data: Dictionary, t: float, height := 0.0) -> Vector3:
	var pos: Vector2 = data.a + data.dir*t
	return Vector3(pos.x,Tunnel.deck(data,t)+height,World.NORTH-pos.y)

func bed_settled(bed: Bed, zone: int) -> bool:
	if bed._audible_scene!=zone:
		return false
	for lane: Dictionary in bed._lanes:
		if int(lane.scene)==zone:
			if not lane.voice.playing or float(lane.gain)<.99:
				return false
		elif lane.voice.playing:
			return false
	return true

func capture(witness: AudioEffectCapture, label: String) -> Vector3:
	if witness==null:
		return Vector3.ZERO
	witness.clear_buffer()
	await create_timer(.20,true,false,true).timeout
	var end:=Time.get_ticks_msec()+600
	while witness.get_frames_available()<512 and Time.get_ticks_msec()<end:
		await process_frame
	var count:=witness.get_frames_available()
	var pcm:=witness.get_buffer(count) if count>0 else PackedVector2Array()
	var power:=0.0
	var edge:=0.0
	var last:=Vector2.ZERO
	for i in pcm.size():
		power+=pcm[i].length_squared()*.5
		if i>0:
			edge+=(pcm[i]-last).length_squared()*.5
		last=pcm[i]
	var result:=Vector3(count,sqrt(power/float(maxi(1,count))),sqrt(edge/float(maxi(1,count-1))))
	print("Tunnel mixer ",label,": ",result)
	check(count>=512,label+" has actual mixer samples")
	return result

func walk(game: Game, data: Dictionary, destination: float, action: StringName) -> void:
	var start := Tunnel.coordinates(data,Vector2(game.player.global_position.x,World.NORTH-game.player.global_position.z)).x
	Input.action_press(action)
	for _i in 165:
		await physics_frame
		var x := Tunnel.coordinates(data,Vector2(game.player.global_position.x,World.NORTH-game.player.global_position.z)).x
		if (x-destination)*(destination-start)>=0.0:
			break
	Input.action_release(action)
	await frame_count(5)
	var end := Tunnel.coordinates(data,Vector2(game.player.global_position.x,World.NORTH-game.player.global_position.z)).x
	check(absf(end-destination)<1.7,"public movement reached station %.2f (%.2f)"%[destination,end])

func _run() -> void:
	var realtime := OS.get_cmdline_user_args().has("--capture-pcm")
	var fixture:="user://tunnel_ambience_"+str(Time.get_ticks_usec())
	var game := LocalGame.new()
	game._world_layout_override=1
	game.campaign_save_path=fixture
	game.reward_save_path=fixture+".rewards"
	game.audio_settings_path=fixture+".audio"
	game.graphics_settings_path=fixture+".graphics"
	const ENTRY := Vector3(-530.9985,33.2751,-1250.525)
	check(Save.write(fixture,{"position":ENTRY}),"isolated real approach save")
	root.add_child(game)
	var world: World = game.arena.open_world
	var data: Dictionary = world._tunnels[0]
	for possible: Dictionary in world._tunnels:
		if float(possible.roof_last)-float(possible.roof_first)<float(data.roof_last)-float(data.roof_first):
			data=possible
	var first := float(data.roof_first)
	var middle := (first+float(data.roof_last))*.5
	var entry:=point(data,first-4.0,.25)
	check(entry.distance_to(ENTRY)<.02,"fixture matches the selected authored bore portal")
	if game.ambience==null:
		game.ambience=Bed.new()
		game.add_child(game.ambience)
	var bed: Bed=game.ambience
	var witness: AudioEffectCapture
	var bus := -1
	if realtime:
		bus = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(bus,&"TunnelWitness")
		witness=AudioEffectCapture.new()
		witness.buffer_length=.50
		AudioServer.add_bus_effect(bus,witness)
		for lane: Dictionary in bed._lanes:
			lane.voice.bus=&"TunnelWitness"
	game._title_screen.buttons["PlayCampaign"].pressed.emit()
	game._apply_capture_state(1.0,true)
	check(game.playing and game.player.global_position.distance_to(entry)<.6,"normal title Continue started at authored approach")
	var heading := point(data,first+1.0)-point(data,first)
	game.player.rotation.y=atan2(-heading.x,-heading.z)
	# Choose the real natural shower plateau (no radio or soundtrack).
	game.arena._basin_clock=374.0
	await frame_count(85)
	var weather = game._basin_weather
	check(weather.visible and is_instance_valid(weather._rain_voice) and weather._rain_voice.playing
		and weather.intensity>.3 and weather.ground_wetness>0.0,"open approach presents a natural shower and audible rain")
	var weather_clip: AudioStreamWAV = weather._rain_clip
	var initial_wetness: float = weather.ground_wetness
	check(game.current_range==game.ARENA.RangeId.WORLD and bed_settled(bed,Bed.Zone.BASIN),"open approach plays full Basin")
	var outside := await capture(witness,"approach")
	await walk(game,data,first+10.0,&"move_forward")
	await frame_count(65)
	var eye:Vector3=game.player.camera.global_position
	var query:=PhysicsRayQueryParameters3D.create(eye,eye+Vector3.UP*10,1,[game.player.get_rid()])
	var ceiling:Dictionary=game.player.get_world_3d().direct_space_state.intersect_ray(query)
	check(not ceiling.is_empty() and "MountainBore" in String(ceiling.collider.name),"solid authored roof covers actual listener")
	check(game.current_range==game.ARENA.RangeId.WORLD and bed_settled(bed,Bed.Zone.BASIN_RADIO),"walking under the roof keeps only existing quiet Basin cavity")
	check(not weather.visible and not weather._rain_voice.playing,"a real roof excludes local rain spray and rain audio")
	check(weather.intensity>.3 and weather.ground_wetness>=initial_wetness,
		"the exterior shower and wet ground continue under cover")
	var sheltered := await capture(witness,"inside after crossing")
	await walk(game,data,first-4.0,&"move_back")
	await frame_count(65)
	check(bed_settled(bed,Bed.Zone.BASIN),"walking out restores outdoor wind")
	check(weather.visible and weather._rain_voice.playing and weather._rain_voice.stream==weather_clip,
		"emerging under the same shower restores the original rain loop")
	# Cover the exact geometric midpoint independently of the portal crossing.
	game.player.relocate_player(point(data,middle,.8))
	world.update_view(game.player.global_position,false,true)
	await frame_count(65)
	check(bed_settled(bed,Bed.Zone.BASIN_RADIO),"middle of the real covered structure remains quiet")
	check(not weather.visible and not weather._rain_voice.playing,"saved relocation deep into a bore also excludes rain")
	var deep := await capture(witness,"literal midpoint")
	var mid_point := point(data,middle,1.6)
	var shoulder_offset: Vector2 = data.cross*(Tunnel.WIDTH*.5+2.0)
	var shoulder := mid_point+Vector3(shoulder_offset.x,0,-shoulder_offset.y)
	check(not world.listener_under_bore_roof(mid_point+Vector3.UP*Tunnel.ROOF_HEIGHT)
		and not world.listener_under_bore_roof(shoulder) and not world.listener_under_bore_roof(entry),
		"only the liner counts, not terrain over the bore, shoulders within the cut or open approach")
	var hub: Node3D=world.base._new_hub
	var ring := hub.to_global(Vector3((Hub.ROAD_INNER+Hub.ROAD_OUTER)*.5,Hub.TRACK_Y+.35,0.0))
	check(game.arena.zone_at(ring)==game.ARENA.RangeId.RACETRACK and not world.listener_under_bore_roof(ring),
		"the elevated open race deck is not a bore")
	check(not world.listener_under_bore_roof(Vector3(859.39,10.27,-6187.29)),
		"ordinary expanded Basin Continue route is not sheltered")
	# Explicit jukebox selections still override automatic zone routing,
	# including intentionally previewing the normal Basin ambience indoors.
	game._jukebox_ambience=Bed.Zone.BASIN
	await frame_count(65)
	check(bed_settled(bed,Bed.Zone.BASIN),"tunnel never overrides explicit preview selection")
	game._jukebox_ambience=-1
	var restored := await capture(witness,"return")
	if realtime:
		check(minf(sheltered.y,deep.y)>.00015 and maxf(sheltered.z,deep.z) < minf(outside.z,restored.z)*.25,
			"mixer retains a cavity bed but removes high frequency outdoor weather under the roof")
	game.queue_free()
	await frame_count(2)
	if bus>=0:
		AudioServer.remove_bus(bus)
	Save.clear([fixture,fixture+".rewards",fixture+".audio",fixture+".graphics"])
	if errors==0:
		print("CRACKSHOT TUNNEL AMBIENCE PASS")
	quit(int(errors>0))
