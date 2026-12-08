extends SceneTree
## Real Start/deploy path, streamed promenade and Player foot/surface cues.
const Game := preload("res://main.tscn")
const Bank := preload("res://scripts/surface_acoustics.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures+=1
		printerr("PROMENADE FOLEY FAIL: ",reason)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _run() -> void:
	var game := Game.instantiate()
	var stub := "user://qa_promenade_foley_%d" % Time.get_ticks_usec()
	game.campaign_save_path=stub+".run"
	game.reward_save_path=stub+".rewards"
	game.graphics_settings_path=stub+".graphics"
	root.add_child(game)
	for i in 24:
		await process_frame
	# Same title-continue entry point as a saved campaign, no tutorial automation.
	game._start()
	await _frames(45)
	var world: Node3D=game.arena.open_world
	var carrier: Node3D=world.base
	var player: CharacterBody3D=game.player
	_check(game.playing and player.active,"actual campaign Start enables movement")
	var foot: Vector3=carrier.to_global(carrier.RAMP_FOOT)
	world.update_view(foot,false)
	await _frames(3)
	var asphalt:=Catalog.id(&"road_aggregate")
	for lateral: float in [0.0,3.5]:
		for setback: float in [.12,6.0,13.0]:
			var at:=foot+carrier.global_basis*Vector3(lateral,0.0,setback)
			var ray:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.6,at-Vector3.UP*.6,1)
			var hit:=carrier.get_world_3d().direct_space_state.intersect_ray(ray)
			var collider=hit.get("collider")
			_check(is_instance_valid(collider) and collider.name==&"MeridianPromenadeCollision","authored pavement has the intended collider")
			if is_instance_valid(collider):
				var resolved: int=player._contact_surface_id(collider,hit.position,hit.shape,hit.normal)
				print("MERIDIAN PAVEMENT CONTACT ",lateral,",",setback," ",Catalog.IDS[resolved] if resolved>=0 else &"unclassified")
				_check(resolved==asphalt,"same physical pavement plays asphalt regardless of road-support radius")
	var start:=foot+carrier.global_basis*Vector3(0.0,.10,12.0)
	var ahead:=carrier.global_basis*Vector3(0.0,0.0,1.0)
	player.reset_player(start)
	player.rotation.y=atan2(-ahead.x,-ahead.z)
	await _frames(14)
	Input.action_press(&"move_forward")
	await _frames(34)
	Input.action_release(&"move_forward")
	_check(player.global_position.distance_to(start)>1.40 and player.is_on_floor() and player._step_index>0,
		"real player has walked on the rendered pavement")
	_check(player._last_step_surface_id==asphalt and player._step_audio.stream==Bank.sample(asphalt,false,(player._step_index-1)%4),
		"walking emits asphalt, not rubber")
	var land: int=player._landing_take
	Input.action_press(&"jump")
	await _frames(2)
	Input.action_release(&"jump")
	await _frames(90)
	_check(player.is_on_floor() and player._landing_take==land+1 and player._last_landing_surface_id==asphalt
		and player._landing_audio.stream==Bank.landing(asphalt,player._landing_take-1),"jump touchdown emits matching pavement foley")
	var terrain_at:=foot+carrier.global_basis*Vector3(11.0,0.0,6.0)
	var terrain_test:=PhysicsRayQueryParameters3D.create(terrain_at+Vector3.UP*2.0,terrain_at-Vector3.UP*2.0,1)
	var terrain:=carrier.get_world_3d().direct_space_state.intersect_ray(terrain_test)
	var terrain_body=terrain.get("collider")
	_check(is_instance_valid(terrain_body) and terrain_body.name==&"TerrainCollision"
		and player._contact_surface_id(terrain_body,terrain.position,terrain.shape,terrain.normal)==Catalog.id(&"dry_clay"),
		"adjacent soil keeps its own acoustic material")
	game.queue_free()
	await process_frame
	if failures==0:
		print("MERIDIAN PROMENADE FOLEY PASS: campaign entry, six pavement contacts, actual walking/landing, adjacent soil")
	quit(int(failures>0))
