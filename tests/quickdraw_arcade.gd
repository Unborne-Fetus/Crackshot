extends SceneTree
## Exercise both score modes with the same raycasts and timing as live pistol shots.
var game
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("ARCADE FAIL: ",label)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func draw() -> void:
	game.delay = 0.
	await frames(4)
	check(game.phase==game.Phase.LIVE,"draw")

func shoot(target: Vector3) -> void:
	game.player.camera.look_at(target)
	game.gun.aiming = true
	check(game.gun.fire_weapon(),"pistol ready")

func play(id: String) -> void:
	game._home()
	game._action(id)
	await frames(3)
	check(game.screen=="brief" and game.hud.buttons.size()>=2,id+" briefing")
	game._action("play")
	await frames(4)
	await draw()

func run() -> void:
	seed(98412)
	root.size = Vector2i(1152,648)
	game = load("res://quickdraw.tscn").instantiate()
	root.add_child(game)
	await frames(4)
	game._action("gunsmith")
	await frames(3)
	game._action("finish",3)
	game._action("equip")
	check(game.ledger.finish==0 and game.gunsmith.display.size()==5,"locked finish preview")
	await play("gallery")
	var gallery = game.gallery
	check(game.marshal.collision_layer==0 and gallery.left==6,"six plates, no invisible rival")
	shoot(gallery.plates[0].position)
	check(gallery.chain==1 and gallery.centers==1 and gallery.points==150,"gold center")
	await frames(17)
	shoot(gallery.plates[6].position)
	check(gallery.points==0 and gallery.chain==0 and gallery.safety==1 and gallery.left==5,"blue penalty")
	game._pause()
	var frozen: float = game.elapsed
	await frames(5)
	check(paused and frozen==game.elapsed,"gallery pause")
	game._action("resume")
	await frames(4)
	game.elapsed = gallery.LIMIT
	await frames(2)
	check(game.phase==game.Phase.RESULT and not game.won_round,"time limit")
	await play("gallery")
	for rack in 5:
		check(gallery.rack==rack+1 and gallery.left==6,"new rack %d"%rack)
		for i in 6:
			shoot(gallery.plates[i].position)
			await frames(17)
		if rack<4:
			if not game.gun.get_status().reloading:
				check(game.gun.reload_weapon(),"reload between racks")
			await frames(95)
	check(game.won_round and gallery.hits==30 and gallery.multiplier()==4 and gallery.longest==30,"all racks + chain")
	check(game.ledger.stats.gallery==gallery.points and gallery.points>8000,"range record")
	await frames(123)
	check(game.screen=="match","gallery report")
	game._home()
	game._action("gunsmith")
	game._action("finish",3)
	game._action("equip")
	check(game.ledger.finish==3 and game.gunsmith.equipped.size()==5,"earned finish")
	await play("crossfire")
	var team = game.posse
	check(team.count==2 and team.shields[0].collision_layer==1,"cover active")
	for wave in 5:
		if wave>0:
			game.elapsed = 2.1
			await frames(3)
			await draw()
		check(team.count==(2 if wave<3 else 3),"wave size")
		for i in team.count:
			var target: int = team.next_threat()
			check(target>=0,"live threat")
			if target<0:
				break
			shoot(team.members[target].position+Vector3.UP*1.57)
			await frames(17)
		check(game.won_round and game.wins==wave+1,"wave cleared %d"%wave)
	check(team.cleared and game.ledger.stats.crossfire>0 and game.headshots>0,"crossfire record")
	await frames(125)
	check(game.screen=="match" and team.shields[1].collision_layer==0,"cover removed")
	await play("crossfire")
	for i in 3:
		if i>0:
			await draw()
		team.timers[0] = game.elapsed+.18
		await frames(16)
		check(game.losses==i+1 and team.strikes==game.losses,"strike %d"%i)
		game.elapsed = 2.2
		await frames(4)
	check(game.screen=="match" and game.losses==3,"three strikes")
	await play("quick")
	check(not team.members[1].visible and not gallery.visible and game.marshal.collision_layer==2,"clean return to duel")
	game.shot_at = game.elapsed+.16
	Input.action_press("move_right")
	await frames(13)
	Input.action_release("move_right")
	shoot(game.marshal.position+Vector3.UP*1.12)
	check(game.result=="COUNTER" and game.counters==1 and game.score_gain>=150,"counter shot")
	game._home()
	game.ledger.settings.difficulty = 2
	game._action("quick")
	game._start()
	var start: Vector3 = game.marshal.position
	game.elapsed = game.bluff_at
	await frames(6)
	check(game.phase==game.Phase.WAIT and game.marshal.position!=start and game.gun.holstered,"Ace footwork")
	game.queue_free()
	await frames(3)
	if failures==0:
		print("CRACKSHOT ARCADE PASS")
	quit(int(failures>0))
