extends SceneTree
## Start a normal campaign and sprint-slide across the physical pavement/clay seam.
const GAME := preload("res://main.tscn")
const BANK := preload("res://scripts/surface_acoustics.gd")
const CATALOG := preload("res://scripts/surface_catalog.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await physics_frame

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures+=1
		printerr("PROMENADE SLIDE FOLEY FAIL: ",what)

func _voice(player: Node, stream: AudioStream, alternate: AudioStreamPlayer3D) -> AudioStreamPlayer3D:
	for voice: AudioStreamPlayer3D in [player.get_node("SlideFoley"),alternate]:
		if is_instance_valid(voice) and voice.playing and voice.stream==stream:
			return voice
	return null

func _run() -> void:
	var game := GAME.instantiate()
	var stub := "user://qa_slide_foley_%d"%Time.get_ticks_usec()
	game.campaign_save_path=stub+".run"
	game.reward_save_path=stub+".rewards"
	game.graphics_settings_path=stub+".graphics"
	root.add_child(game)
	for i in 24:
		await process_frame
	game._start()
	await _frames(45)
	var world: Node3D=game.arena.open_world
	var carrier: Node3D=world.base
	var player: CharacterBody3D=game.player
	_check(game.playing and player.active,"campaign title-continue entry permits normal input")
	var foot: Vector3=carrier.to_global(carrier.RAMP_FOOT)
	world.update_view(foot,false)
	await _frames(3)
	await _begin_slide(player,carrier,foot,-1.6,1.0)
	var asphalt:=BANK.slide_loop(CATALOG.id(&"road_aggregate"))
	var clay:=BANK.slide_loop(CATALOG.id(&"dry_clay"))
	var generic:=BANK.slide_loop()
	var alt:=player.get_node_or_null("SlideFoleyAlternate") as AudioStreamPlayer3D
	var old_played:=false
	var settled:=false
	var overlapped:=0
	var false_surface:=0
	var worst_energy:=0.0
	var first_in:=0.0
	for i in 56:
		await _frames(1)
		var old:=_voice(player,asphalt,alt)
		var incoming:=_voice(player,clay,alt)
		if player.is_sliding:
			old_played=old_played or old!=null
			false_surface+=int(_voice(player,generic,alt)!=null)
			settled=settled or (incoming!=null and old==null)
			if old!=null and incoming!=null:
				overlapped+=1
				var speed:=Vector2(player.velocity.x,player.velocity.z).length()
				var gain:=db_to_linear(lerpf(-28.0,-13.0,clampf(speed/18.0,0.0,1.0)))
				var in_gain:=db_to_linear(incoming.volume_db)/gain
				if overlapped==1:
					first_in=in_gain
				worst_energy=maxf(worst_energy,absf(in_gain*in_gain+pow(db_to_linear(old.volume_db)/gain,2.0)-1.0))
	_release_input()
	_check(old_played and settled,"a single real slide plays asphalt, then settles on physical clay")
	_check(false_surface==0,"one-frame contact gap never plays the generic third loop")
	_check(overlapped>=2 and first_in<.70 and worst_energy<.085,
		"measured playback overlaps both surfaces without a full-gain replacement or mixer boost")
	await _frames(12)
	# The curb blocks a normal reverse slide onto the raised promenade.
	# Stress a fast previous-surface return in the mixer with the two
	# actual live voices, without altering traversal rules or geometry.
	await _begin_slide(player,carrier,foot,-1.6,1.0)
	var retargeted:=false
	for i in 56:
		await _frames(1)
		var old:=_voice(player,asphalt,alt)
		var incoming:=_voice(player,clay,alt)
		if old==null or incoming==null or absf(old.volume_db-incoming.volume_db)>16.0:
			continue
		var old_gain: float=old.volume_db
		var incoming_gain: float=incoming.volume_db
		var master:=linear_to_db(sqrt(pow(db_to_linear(old_gain),2.0)+pow(db_to_linear(incoming_gain),2.0)))
		player._mix_slide_surface(asphalt,master,old.pitch_scale,0.0)
		retargeted=_voice(player,asphalt,alt)==old and _voice(player,clay,alt)==incoming \
			and absf(old.volume_db-old_gain)<.02 and absf(incoming.volume_db-incoming_gain)<.02
		break
	_check(retargeted,"returning to the previous surface reuses both playheads at the same gains")
	Input.action_press(&"jump")
	await _frames(2)
	Input.action_release(&"jump")
	_release_input()
	await _frames(12)
	_check(not player.is_on_floor() and _voice(player,asphalt,alt)==null and _voice(player,clay,alt)==null,
		"genuine airborne slide exit fades both voices to silence")
	await _begin_slide(player,carrier,foot,-1.6,1.0)
	var paused_overlap:=false
	for i in 56:
		await _frames(1)
		if _voice(player,clay,alt)!=null and _voice(player,asphalt,alt)!=null:
			paused_overlap=true
			break
	_check(paused_overlap,"both voices are actually active before pausing")
	game._pause(false)
	await _frames(2)
	_release_input()
	_check(not game.playing and _voice(player,asphalt,alt)==null and _voice(player,clay,alt)==null,
		"the actual Pause entry stops both voices immediately")
	print("PROMENADE SLIDE MIX: overlap=",overlapped," false material frames=",false_surface,
		" entry gain ratio=",first_in," max normalized power error=",worst_energy)
	game.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT PROMENADE SLIDE FOLEY PASS")
	quit(int(failures>0))


func _begin_slide(player: CharacterBody3D,carrier: Node3D,foot: Vector3,lateral: float,direction: float) -> void:
	player.reset_player(foot+carrier.global_basis*Vector3(lateral,.10,13.0))
	var forward:=carrier.global_basis.x*direction
	player.rotation.y=atan2(-forward.x,-forward.z)
	await _frames(12)
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await _frames(15)
	Input.action_press(&"crouch")

func _release_input() -> void:
	for action in [&"move_forward",&"sprint",&"crouch"]:
		Input.action_release(action)
