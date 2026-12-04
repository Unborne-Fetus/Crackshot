extends SceneTree
const WORLD = preload("res://scripts/open_world.gd")
const GAME = preload("res://main.tscn")
const SAVE = preload("res://scripts/campaign_save.gd")
const REWARD_FIXTURE := "user://qa_commander_reward_swap.cfg"
const CAMPAIGN_FIXTURE := "user://qa_commander_reward_progress.cfg"
const PLAYER = preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool,description: String) -> void:
	if not ok:
		failures += 1
		printerr("COMMANDER FAIL: ",description)

func _run() -> void:
	var world := WORLD.new()
	root.add_child(world)
	var drops := {}
	world.commander_down.connect(func(title:String,id:StringName): drops[id] = title)
	for site: int in WORLD.FORT_IDS:
		var map_at: Vector2 = WORLD.POIS[site][1]+Vector2(0,-25)
		var key: Vector2i = world._cell(map_at)
		world._ensure_chunk(key)
		world._set_collision(key,true)
		await physics_frame
		var at: Vector3 = world._world(map_at,world._rendered_height(map_at))
		world._stream_commander(at)
		var boss: CharacterBody3D = world._commander
		expect(is_instance_valid(boss),"commander spawned at %d"%site)
		if is_instance_valid(boss):
			expect(boss.max_health>=1600.0 and boss.find_child("CommanderCrown",true,false)!=null,"armored commander has a distinct rank and health")
			var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.18,at+Vector3.UP*2.0,1,[boss.get_rid()])
			ray.hit_from_inside = true
			expect(world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"commander space is playable at %s"%WORLD.POIS[site][0])
			world._stream_commander(at+Vector3.RIGHT)
			expect(world._commander==boss,"repeated streaming doesn't spawn another")
			boss.take_damage(31.0)
			world._stream_commander(Vector3(0,2,0))
			await physics_frame
			world._stream_commander(at)
			boss = world._commander
			expect(is_instance_valid(boss) and is_equal_approx(boss.health,boss.max_health-31.0),"wounds persist when the commander streams out")
			if is_instance_valid(boss):
				boss.take_damage(boss.max_health+10.0)
			if site==WORLD.GHOSTLIGHT_SITE:
				expect(drops.get(&"motorcycle","")=="Motorcycle" and drops.has(&"impulse"),
					"Lacuna rewards the boots and Ghostlight rewards the motorcycle")
			elif site==WORLD.LACUNA_SITE:
				expect(drops.get(&"impulse","")=="Impulse Boots" and not drops.has(&"motorcycle"),
					"Lacuna Reaver unlocks Impulse Boots, not the motorcycle")
			world._stream_commander(Vector3(0,2,0))
			await physics_frame
			world._stream_commander(at)
			expect(not is_instance_valid(world._commander),"defeated commander never respawns from streaming")
		world._forget_chunk(key)
		await physics_frame
	expect(drops.size()==11 and drops.has(&"minigun") and drops.has(&"rocket") and drops.has(&"grapple") and drops.has(&"motorcycle") and drops.has(&"glider"),"eleven unique reward grants")
	var actor := PLAYER.new()
	actor.active = false
	root.add_child(actor)
	actor.active = true
	actor.commander_perks = {&"aegis":true,&"medweave":true}
	actor.shield_kills = PLAYER.SHIELD_KILL_COST
	expect(actor.activate_energy_shield() and actor.shield_remaining>PLAYER.SHIELD_DURATION,"Aegis extends protection")
	actor.shield_remaining = 0.0
	actor.take_damage(20.0)
	expect(actor._regen_wait<PLAYER.HEALTH_REGEN_DELAY,"Medweave brings regeneration forward")
	actor.free()
	world.free()
	_test_reward_swap()
	if failures==0:
		print("CRACKSHOT COMMANDER PASS: all eleven unique commanders and rewards, wound persistence, and no streamed respawns")
	quit(0 if failures==0 else 1)


func _make_game() -> Node:
	var game := GAME.instantiate()
	game.reward_save_path=REWARD_FIXTURE
	game.campaign_save_path=CAMPAIGN_FIXTURE
	root.add_child(game)
	return game

func _test_reward_swap() -> void:
	for path: String in [REWARD_FIXTURE,CAMPAIGN_FIXTURE]:
		DirAccess.remove_absolute(path)
	# A legacy Ghostlight-only profile had the boots; preserve its win,
	# not the old assignment, while retaining unrelated unlocks.
	var old := ConfigFile.new()
	old.set_value("unlock","impulse",true)
	old.set_value("unlock","grapple",true)
	expect(old.save(REWARD_FIXTURE)==OK,"legacy fixture written")
	var game = _make_game()
	expect(game.commander_rewards.has(&"motorcycle") and not game.commander_rewards.has(&"impulse")
		and game.commander_rewards.has(&"grapple"),"existing Ghostlight win grants motorcycle without a rematch")
	game.free()
	game = _make_game()
	expect(game.commander_rewards.has(&"motorcycle") and not game.commander_rewards.has(&"impulse"),
		"loading the migrated save again does not swap unlocks back")
	game.free()
	old.clear()
	old.set_value("unlock","motorcycle",true)
	old.set_value("loadout","reward","motorcycle")
	expect(old.save(REWARD_FIXTURE)==OK,"legacy Lacuna fixture written")
	game = _make_game()
	expect(game.commander_rewards.has(&"impulse") and not game.commander_rewards.has(&"motorcycle") and game.reward_mode==&"",
		"existing Lacuna win grants passive boots and clears obsolete equipped motorcycle")
	game.free()
	DirAccess.remove_absolute(REWARD_FIXTURE)
	var ghost_key := "%d:0"%[WORLD.COMMANDER_ID+WORLD.GHOSTLIGHT_SITE]
	expect(SAVE.write(CAMPAIGN_FIXTURE,{"position":Vector3.ZERO,"defeated":{ghost_key:true}}),
		"campaign-only recovery fixture written")
	game = _make_game()
	expect(game.commander_rewards.has(&"motorcycle"),"campaign defeat restores the new reward even if config is missing")
	game.free()
	for path: String in [REWARD_FIXTURE,CAMPAIGN_FIXTURE,CAMPAIGN_FIXTURE+".previous"]:
		DirAccess.remove_absolute(path)
