extends SceneTree

const Bank = preload("res://scripts/surface_acoustics.gd")
const Catalog = preload("res://scripts/surface_catalog.gd")
const Field = preload("res://scripts/field_audio.gd")
const Recipe = preload("res://tools/surface_foley_recipe.gd")
const SlideRecipe = preload("res://tools/slide_foley_recipe.gd")
const Player = preload("res://scripts/player.gd")
const Arsenal = preload("res://scripts/arsenal.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT SURFACE ACOUSTICS FAIL: ",message)

func _body(at: Vector3, size: Vector3, id: int = -1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	if id>=0:
		shape.set_meta(&"crackshot_surface_id",id)
	body.add_child(shape)
	root.add_child(body)
	return body

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _walk(player: CharacterBody3D, at: Vector3) -> void:
	player.reset_player(at)
	await _frames(20)
	Input.action_press(&"move_forward")
	await _frames(27)
	Input.action_release(&"move_forward")

func _climb(player: CharacterBody3D, start: Vector3) -> void:
	player.reset_player(start)
	await _frames(20)
	Input.action_press(&"jump")
	await _frames(53)
	check(player.is_wall_climbing and player.global_position.y>3.0,"physical wall climb remains active")
	Input.action_release(&"jump")

func _jump_and_land(player: CharacterBody3D, start: Vector3) -> void:
	player.reset_player(start)
	await _frames(23)
	var prior_take: int = player._landing_take
	Input.action_press(&"jump")
	await _frames(2)
	check(not player.is_on_floor(),"actual jump leaves the selected floor")
	Input.action_release(&"jump")
	await _frames(92)
	check(player.is_on_floor() and player._landing_take==prior_take+1,"an actual jumping touchdown emits exactly one landing cue")

func _color(clip: AudioStreamWAV, begin: float, finish: float) -> float:
	var total := 0.0
	var prior := 0.0
	var moved := 0.0
	for i in range(roundi(begin*clip.mix_rate),mini(roundi(finish*clip.mix_rate),clip.data.size()>>1)):
		var here := clip.data.decode_s16(i*2)/32768.0
		total+=here*here
		moved+=(here-prior)*(here-prior)
		prior=here
	return moved/maxf(1e-6,total)

func _run() -> void:
	var hashes := {}
	var largest := 0
	var worst_us := 0
	for id in Catalog.IDS.size():
		for mode in [0,1,2]:
			for take in range(Bank.TAKES):
				var start_us := Time.get_ticks_usec()
				var clip := Bank.landing(id,take) if mode==2 else Bank.sample(id,mode==1,take)
				var elapsed := Time.get_ticks_usec()-start_us
				worst_us = maxi(worst_us,elapsed)
				check(clip != null and clip.mix_rate==24000 and clip.format==AudioStreamWAV.FORMAT_IMA_ADPCM and not clip.stereo and clip.get_length()<.30,"small mono movement clip for "+String(Catalog.IDS[id]))
				var key := hash(clip.data)
				check(not hashes.has(key),"each material, action and take contains different encoded waveforms")
				hashes[key] = true
				largest = maxi(largest,clip.data.size())
	check(hashes.size()==Catalog.IDS.size()*12,"all material IDs have four unique walking, climbing and landing takes")
	check(Bank._clips.size()<=Bank.CACHE_LIMIT,"stream cache remains bounded")
	check(Bank.sample(-1,false,0)==null and Bank.sample(Catalog.IDS.size(),false,0)==null,"invalid IDs cannot create sounds")
	var steel := Catalog.IDS.find(&"milled_steel")
	var cotton := Catalog.IDS.find(&"woven_canvas")
	var rock := Catalog.IDS.find(&"cinder_block")
	var grass := Catalog.IDS.find(&"alien_sod")
	check(steel>=0 and cotton>=0 and rock>=0 and grass>=0,"catalog contains real authored sound exemplars")
	var slide_hashes := {}
	var slide_profiles := {}
	for id in Catalog.IDS.size():
		var profile := Bank.slide_profile(id)
		var clip := Bank.slide_loop(id)
		check(clip!=null and clip.loop_mode==AudioStreamWAV.LOOP_FORWARD and clip.mix_rate==12000 and clip.loop_end==12000,"each material has a bounded looping friction cue")
		check(Bank.slide_loop(id)==clip,"slide resources are reused")
		if slide_profiles.has(profile):
			check(slide_profiles[profile]==clip,"materials in one acoustic family share a cache entry")
		else:
			slide_profiles[profile]=clip
			check(not slide_hashes.has(hash(clip.data)),"different acoustic families contain distinct waveforms")
			slide_hashes[hash(clip.data)]=true
	check(Bank.slide_loop()==Bank.slide_loop(-1) and Bank.slide_loop(Catalog.IDS.size())==Bank.slide_loop(-1),"untagged and invalid surfaces retain the original generic loop")
	check(Bank.slide_loop(steel)!=Bank.slide_loop(cotton) and Bank.slide_loop(rock)!=Bank.slide_loop(grass),"metal, fabric, stone and vegetation have distinct slide sounds")
	check(Bank.SLIDE_BANK.streams_count==SlideRecipe.SLIDE_PROFILES.size(),
		"all friction families are present in the packaged, bounded lookup bank")
	for profile in Bank.SLIDE_BANK.streams_count:
		var packaged := Bank.SLIDE_BANK.get_stream(profile) as AudioStreamWAV
		var original := SlideRecipe.build(profile)
		check(packaged.data==original.data and packaged.format==original.format
			and packaged.loop_mode==original.loop_mode and packaged.loop_end==original.loop_end,
			"packaged friction family %d preserves the original PCM and seamless loop"%profile)
	var walk_a := Recipe.build(steel,Catalog.IDS[steel],false,1)
	var climb_a := Recipe.build(steel,Catalog.IDS[steel],true,1)
	check(walk_a.data != climb_a.data and _color(walk_a,.005,.10)!=_color(climb_a,.005,.10),"heel-toe weight does not recycle the hand grip sample")
	var grip_cloth := Recipe.build(cotton,Catalog.IDS[cotton],true,1)
	check(_color(grip_cloth,.073,.13) != _color(climb_a,.073,.13),"late cloth friction and metal resonance differ")

	for action in [&"move_left",&"move_right",&"move_forward",&"move_back",&"crouch",&"jump",&"sprint",&"dash"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var floor_a := _body(Vector3(0,-.5,5),Vector3(12,1,40),steel)
	floor_a.set_meta(&"crackshot_surface_id",cotton)
	var floor_b := _body(Vector3(18,-.5,5),Vector3(12,1,40))
	var copper := Catalog.id(&"copper")
	var brick := Catalog.id(&"brick_fired")
	var cobble := Catalog.id(&"cobble_dry")
	var wall_a := _body(Vector3(0,4,11),Vector3(4,8,.24),copper)
	_body(Vector3(36,-.5,5),Vector3(12,1,40),cobble)
	_body(Vector3(36,4,11),Vector3(4,8,.24),cobble)
	var untagged := _body(Vector3(54,-.5,5),Vector3(12,1,40))
	untagged.set_meta(&"step_surface",&"grit")
	var copper_deck := _body(Vector3(72,-.5,5),Vector3(12,1,40),copper)
	var wall_b := _body(Vector3(18,4,11),Vector3(4,8,.24))
	var player := Player.new()
	player.position = Vector3(0,.1,0)
	root.add_child(player)
	player.surface_material_resolver = func(collider: Object, at: Vector3, shape_index: int, normal: Vector3) -> int:
		if collider==floor_b and shape_index>=0 and normal.y>.55 and at.x>11.0:
			return grass
		if collider==wall_b and shape_index>=0 and normal.z>.65 and absf(at.z-11.12)<.05:
			return brick
		return -1
	var gun := Arsenal.new()
	root.add_child(gun)
	gun.setup(player,player.camera)
	await _walk(player,Vector3(0,.1,0))
	check(player._last_step_surface_id==steel and player._step_audio.stream==Bank.sample(steel,false,(player._step_index-1)%4),"real ground hit uses shape tag rather than its body's fallback")
	var foot := player._step_audio as AudioStreamPlayer3D
	check(foot!=null and foot.top_level and absf(foot.global_position.y-.10)<.08
		and absf(absf(foot.global_position.x)-.16)<.06,
		"real footstep is a pinned left/right contact on the ground")
	player.is_sliding=true
	player.velocity=Vector3(0,0,-8)
	player._tick_slide_audio()
	check(player._slide_audio.stream==Bank.slide_loop(steel),"slide uses the real tagged steel floor")
	check(player._slide_audio is AudioStreamPlayer3D and player._slide_audio.top_level
		and player._slide_audio.global_position.distance_to(player._slide_audio_outgoing.global_position)<.001,
		"both surface blend lanes emit from one ground contact")
	var slide_gain: float = player._slide_audio.volume_db
	player.is_sliding=false
	for frame in 3:
		player._tick_slide_audio(1.0/60.0)
		check(player._slide_audio.playing and is_equal_approx(player._slide_audio.volume_db,slide_gain-7.0*float(frame+1)),
			"ordinary slide release lowers the live friction loop without a hard cut")
	player._tick_slide_audio(.080)
	check(not player._slide_audio.playing and is_equal_approx(player._slide_audio.volume_db,-60.0),
		"slide release stays frame-rate independent and stops below audible gain")
	await _walk(player,Vector3(18,.1,0))
	check(player._last_step_surface_id==grass and player._step_audio.stream==Bank.sample(grass,false,(player._step_index-1)%4),"real ground position uses same renderer resolver")
	player.is_sliding=true
	player.velocity=Vector3(0,0,-8)
	player._tick_slide_audio()
	check(player._slide_audio.stream==Bank.slide_loop(grass),"slide uses material resolver at the actual floor contact")
	player.directional_input_suspended=true
	player._tick_slide_audio(1.0/120.0)
	check(not player._slide_audio.playing,"suspending controls still silences slide audio immediately")
	player.directional_input_suspended=false
	player.is_sliding=false
	gun.active = false # Workshop has no weapons; physical contact must still sound.
	await _climb(player,Vector3(0,.1,11.55))
	check(player._last_climb_surface_id==copper and player._climb_audio.stream==Bank.sample(copper,true,(player._climb_sound_take-1)%4),"real wall climb animation plays copper grip")
	var copper_grip: AudioStreamWAV = player._climb_audio.stream
	await _climb(player,Vector3(18,.1,11.55))
	check(player._last_climb_surface_id==brick and player._climb_audio.stream==Bank.sample(brick,true,(player._climb_sound_take-1)%4),"brick wall sampled at actual capsule point")
	var brick_grip: AudioStreamWAV = player._climb_audio.stream
	await _climb(player,Vector3(36,.1,11.55))
	check(player._last_climb_surface_id==cobble and player._climb_audio.stream==Bank.sample(cobble,true,player._climb_sound_take-1),"cobble is distinct from brick and copper")
	check(player._climb_audio.stream.data!=brick_grip.data and player._climb_audio.stream.data!=copper_grip.data and brick_grip.data!=copper_grip.data,"materials select distinct emitted data")
	var prior_climbs: int = player._climb_sound_take
	await _frames(80)
	check(player._climb_sound_take<=prior_climbs+1,"climb loop stops emitting after releasing jump")
	await _jump_and_land(player,Vector3(72,.1,0))
	check(player._last_landing_surface_id==copper and player._landing_audio.stream==Bank.landing(copper,player._landing_take-1),"jump onto copper uses copper landing waveform")
	var copper_land: AudioStreamWAV = player._landing_audio.stream
	await _jump_and_land(player,Vector3(36,.1,0))
	check(player._last_landing_surface_id==cobble and player._landing_audio.stream==Bank.landing(cobble,player._landing_take-1) and player._landing_audio.stream.data!=copper_land.data,"jump onto cobbles changes landing waveform")
	await _jump_and_land(player,Vector3(54,.1,0))
	check(player._last_landing_surface_id==-1 and player._landing_audio.stream==Field.sample(&"land",2),"untagged surface gets safe existing grit cue")
	untagged.queue_free()
	copper_deck.queue_free()
	wall_a.queue_free()
	gun.queue_free()
	player.queue_free()
	floor_a.queue_free()
	floor_b.queue_free()
	wall_b.queue_free()
	await process_frame
	await process_frame
	if failures==0:
		print("CRACKSHOT SURFACE ACOUSTICS PASS: %d unique sample takes, %d-byte bounded cache, worst cold %d us, real steps, physical wall-grips with weapons disabled, jumps and fallback" %[hashes.size(),Bank.CACHE_LIMIT*largest,worst_us])
	quit(0 if failures==0 else 1)
