extends SceneTree

const Bank = preload("res://scripts/surface_acoustics.gd")
const Catalog = preload("res://scripts/surface_catalog.gd")
const Recipe = preload("res://tools/surface_foley_recipe.gd")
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
		for mode in [false,true]:
			for take in range(Bank.TAKES):
				var start_us := Time.get_ticks_usec()
				var clip := Bank.sample(id,mode,take)
				var elapsed := Time.get_ticks_usec()-start_us
				worst_us = maxi(worst_us,elapsed)
				check(clip != null and clip.mix_rate==24000 and clip.format==AudioStreamWAV.FORMAT_IMA_ADPCM and not clip.stereo and clip.get_length()<.30,"small mono movement clip for "+String(Catalog.IDS[id]))
				var key := hash(clip.data)
				check(not hashes.has(key),"each material, action and take contains different encoded waveforms")
				hashes[key] = true
				largest = maxi(largest,clip.data.size())
	check(hashes.size()==Catalog.IDS.size()*8,"all material IDs have four unique walking and four unique climbing takes")
	check(Bank._clips.size()<=Bank.CACHE_LIMIT,"stream cache remains bounded")
	check(Bank.sample(-1,false,0)==null and Bank.sample(Catalog.IDS.size(),false,0)==null,"invalid IDs cannot create sounds")
	var steel := Catalog.IDS.find(&"milled_steel")
	var cotton := Catalog.IDS.find(&"woven_canvas")
	var rock := Catalog.IDS.find(&"cinder_block")
	var grass := Catalog.IDS.find(&"alien_sod")
	check(steel>=0 and cotton>=0 and rock>=0 and grass>=0,"catalog contains real authored sound exemplars")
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
	var wall_a := _body(Vector3(0,4,11),Vector3(4,8,.24),rock)
	var wall_b := _body(Vector3(18,4,11),Vector3(4,8,.24))
	var player := Player.new()
	player.position = Vector3(0,.1,0)
	root.add_child(player)
	player.surface_material_resolver = func(collider: Object, at: Vector3, shape_index: int, normal: Vector3) -> int:
		if collider==floor_b and shape_index>=0 and normal.y>.55 and at.x>11.0:
			return grass
		if collider==wall_b and shape_index>=0 and normal.z>.65 and absf(at.z-11.12)<.05:
			return cotton
		return -1
	var gun := Arsenal.new()
	root.add_child(gun)
	gun.setup(player,player.camera)
	await _walk(player,Vector3(0,.1,0))
	check(player._last_step_surface_id==steel and player._step_audio.stream==Bank.sample(steel,false,(player._step_index-1)%4),"real ground hit uses shape tag rather than its body's fallback")
	await _walk(player,Vector3(18,.1,0))
	check(player._last_step_surface_id==grass and player._step_audio.stream==Bank.sample(grass,false,(player._step_index-1)%4),"real ground position uses same renderer resolver")
	await _climb(player,Vector3(0,.1,11.55))
	check(player._last_climb_surface_id==rock and player._climb_audio.stream==Bank.sample(rock,true,(player._climb_sound_take-1)%4),"real wall climb animation plays selected wall material")
	await _climb(player,Vector3(18,.1,11.55))
	check(player._last_climb_surface_id==cotton and player._climb_audio.stream==Bank.sample(cotton,true,(player._climb_sound_take-1)%4),"second wall is sampled at actual capsule point and has a different grip")
	wall_a.queue_free()
	gun.queue_free()
	player.queue_free()
	floor_a.queue_free()
	floor_b.queue_free()
	wall_b.queue_free()
	await process_frame
	await process_frame
	if failures==0:
		print("CRACKSHOT SURFACE ACOUSTICS PASS: %d unique sample takes, %d-byte bounded cache, worst cold %d us, real steps and wall-grips" %[hashes.size(),Bank.CACHE_LIMIT*largest,worst_us])
	quit(0 if failures==0 else 1)
