extends SceneTree
const WORLD = preload("res://scripts/open_world.gd")
const GAME = preload("res://main.tscn")
const SAVE = preload("res://scripts/campaign_save.gd")
const REWARD_FIXTURE := "user://qa_commander_reward_swap.cfg"
const CAMPAIGN_FIXTURE := "user://qa_commander_reward_progress.cfg"
const PLAYER = preload("res://scripts/player.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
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
		var map_at: Vector2 = WORLD.POIS[site][1]
		var key: Vector2i = world._cell(map_at)
		world._ensure_chunk(key)
		world._set_collision(key,true)
		await physics_frame
		var at: Vector3 = world.command_lift_position(site)
		var obstruction := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.18,at+Vector3.UP*2,1)
		obstruction.hit_from_inside = true
		expect(world.get_world_3d().direct_space_state.intersect_ray(obstruction).is_empty(),
			"command lift approach has standing clearance at %s"%WORLD.POIS[site][0])
		expect(not is_instance_valid(world._commander),"no commander on the public street")
		var tower_id := StringName(WORLD.COMMAND_TOWER_PREFIX+str(site))
		expect(world.command_tower_waypoint_site(tower_id)==-1 and not world.command_tower_arrival(site).is_finite(),
			"uncleared command tower is not an Atlas shortcut")
		var landing: Vector3 = world.command_lift_target(at)
		expect(landing.is_finite() and landing.y>at.y+134.0 and landing.y<at.y+155.0
			and not world.command_arena_is_enclosed(),"lift reaches a physical outdoor tower at %s"%WORLD.POIS[site][0])
		var boss: CharacterBody3D = world._commander
		expect(is_instance_valid(boss),"commander spawned at %d"%site)
		if is_instance_valid(boss):
			expect(not world.command_tower_can_depart(),"active summit challenge cannot be skipped by Atlas")
			var rank_mesh := "OpenAstrolabe" if boss._profile==WORLD.Commander.GHOSTLIGHT_PROFILE else "CommanderCrown"
			expect(boss.max_health>=2010.0 and boss.find_child(rank_mesh,true,false)!=null,"armored commander has a distinct rank and health")
			_check_arena_signs(world._command_arena,String(WORLD.POIS[site][0]))
			world.update_view(landing,true)
			await physics_frame
			var ray := PhysicsRayQueryParameters3D.create(landing+Vector3.UP*2.0,landing-Vector3.UP,1,[boss.get_rid()])
			var floor_hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
			expect(not floor_hit.is_empty() and is_equal_approx(floor_hit.position.y,world._command_arena.global_position.y),"solid landing at %s"%WORLD.POIS[site][0])
			ray = PhysicsRayQueryParameters3D.create(landing+Vector3.UP,landing+Vector3(0,1,10),1,[boss.get_rid()])
			expect(not world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"sealed perimeter at %s"%WORLD.POIS[site][0])
			expect(world.enemies.filter(func(e): return e.active)==[boss],"only commander active in arena")
			expect(not world.command_lift_target(boss.global_position).is_finite(),"return is only available at the lift")
			boss.take_damage(31.0)
			expect(world.command_lift_target(landing).distance_to(at)<2.0,"retreat returns to the original plaza")
			await physics_frame
			landing = world.command_lift_target(at)
			boss = world._commander
			expect(is_instance_valid(boss) and is_equal_approx(boss.health,boss.max_health),"a fresh attempt resets health")
			var rewards_before := drops.duplicate()
			if is_instance_valid(boss):
				# This fixture checks reward wiring after the combat gate.
				boss._arena_stage = 2
				boss._arena_exposed = 1.0
				boss.take_damage(boss.max_health+10.0)
			expect(drops.size()==rewards_before.size()+1,"this commander grants exactly one new reward")
			if site==WORLD.GHOSTLIGHT_SITE:
				expect(not rewards_before.has(&"motorcycle") and drops.get(&"motorcycle","")==WORLD.MOTORCYCLE_DISPLAY_NAME,
					"Ghostlight grants the current motorcycle reward regardless of the traversal order")
			elif site==WORLD.LACUNA_SITE:
				expect(not rewards_before.has(&"impulse") and drops.get(&"impulse","")=="Impulse Boots",
					"Lacuna grants Impulse Boots regardless of the traversal order")
			world.command_lift_target(landing)
			await physics_frame
			expect(world.command_tower_waypoint_site(tower_id)==site
				and world.command_tower_records().any(func(row: Dictionary)->bool:return row.id==tower_id),
				"win makes the same tower a saved Atlas destination")
			var revisit: Vector3 = world.command_tower_arrival(site)
			expect(revisit.is_finite() and revisit.is_equal_approx(landing) and not is_instance_valid(world._commander)
				and world.command_tower_can_depart(),
				"secured Atlas arrival is on the real summit without a rematch")
			expect(world.command_lift_target(revisit).distance_to(at)<2.0,"a secure summit keeps its ground return")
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
	await _test_player_uses_command_lift()
	if failures==0:
		print("CRACKSHOT COMMANDER PASS: all eleven isolated arenas and unique rewards, fitted arena signs, safe retreat and no defeated respawns")
	quit(0 if failures==0 else 1)


func _check_arena_signs(room: Node3D,title: String) -> void:
	for pair: Array in [["ArenaTitle","ArenaTitleBacking"],["LiftHeading","LiftReturnBacking"],["LiftReturn","LiftReturnBacking"]]:
		var label := room.get_node_or_null(pair[0]) as Label3D
		var backing_root := room.get_node_or_null(pair[1]+"Mesh") as MeshInstance3D
		expect(label!=null and backing_root!=null,"arena sign and fitted backing: "+title+" / "+pair[0])
		if label==null or backing_root==null:
			continue
		var size := SignFit.dimensions(label)
		var bounds := backing_root.get_aabb()
		var offset := label.position-backing_root.position
		expect(size.x*.5+absf(offset.x)<bounds.size.x*.5 and size.y*.5+absf(offset.y)<bounds.size.y*.5,
			"actual lettering including outline fits inside its backing: "+title+" / "+pair[0])
		expect(absf(offset.z)-bounds.size.z*.5>.018 and absf(offset.z)-bounds.size.z*.5<.045
			and (label.transform.basis.z*signf(offset.z)).dot(Vector3.BACK)>.99,
			"caption sits on the viewer-facing surface: "+title+" / "+pair[0])
		expect(not label.no_depth_test and backing_root.get_child_count()==0,
			"caption respects nearby geometry and does not change collision")
	var title_label := room.get_node_or_null("ArenaTitle") as Label3D
	expect(title_label!=null and title_label.text==title,"actual outpost name is preserved")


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

func _take_command_cage(game: Node, interact: InputEventKey) -> bool:
	var cabin: AnimatableBody3D = game.arena.open_world._outpost_lift._cage
	game.player.relocate_player(cabin.to_global(Vector3(0,.16,0)))
	for i in 16:
		await physics_frame
	game._input(interact)
	if not game._lift_in_transit():
		return false
	for i in 680:
		await physics_frame
		if not game._lift_in_transit():
			return true
	return false

func _test_player_uses_command_lift() -> void:
	var game = _make_game()
	game.set_process(false)
	var world: Node3D = game.arena.open_world
	var site := WORLD.GHOSTLIGHT_SITE
	var map_at: Vector2 = WORLD.POIS[site][1]
	var key: Vector2i = world._cell(map_at+WORLD.COMMAND_LIFT_OFFSET)
	world._ensure_chunk(key)
	world._set_collision(key,true)
	var lift: Vector3 = world.command_lift_position(site)
	game.player.relocate_player(lift)
	game.player.active = true
	game.started = true
	game.playing = true
	game.capture_confirmed = true
	game.current_range = game.arena.zone_at(lift)
	game.arena.set_ai_active(true)
	game.hud.show()
	game._update_atlas()
	expect(game.navigation_hint.text.contains("ENTER BOSS ARENA"),"close Ghostlight HUD tells the player what to press")
	var poi_center: Vector2 = WORLD.POIS[site][1]
	game.atlas._pin_at(game.atlas._map_rect().get_center(),-1,site)
	expect(game.atlas.navigation_pin.is_equal_approx(WORLD.command_lift_map(site)) and game.atlas.navigation_pin_title.ends_with("Boss Lift"),
		"selecting the fortress points to the exact lift instead of the outpost center")
	game.atlas.restore_pin({"map":poi_center,"site":site})
	expect(game.atlas.navigation_pin.is_equal_approx(WORLD.command_lift_map(site)),"old fortress pins pick up the lift location")
	game.atlas.restore_pin({})
	var interact := InputEventKey.new()
	interact.pressed = true
	interact.physical_keycode = KEY_X
	world._ensure_outpost_lift(site)
	game._input(interact)
	expect(not game._lift_in_transit() and not world.command_arena_active(),"X at the sign requires boarding first")
	expect(await _take_command_cage(game,interact),"X inside the cage completes a physical Ghostlight ascent")
	expect(world.command_arena_active() and game.player.global_position.y>lift.y+134.0 and not world.command_arena_is_enclosed(),
		"the physical lift docks at the real Ghostlight command tower")
	if not world.command_arena_active():
		game.free()
		return
	var deck: Vector3 = world._command_arena.to_global(WORLD.CommandArena.ENTRY)
	game.player.relocate_player(deck)
	world.update_view(deck,true)
	await physics_frame
	game._paint_boss_bar()
	expect(game.boss_panel.visible and game.boss_title.text.contains("GHOSTLIGHT JUSTICAR"),"real HUD displays the active solo boss")
	expect(game._save_campaign(false),"save while inside succeeds")
	var saved: Dictionary = SAVE.read(CAMPAIGN_FIXTURE)
	expect(not saved.is_empty() and (saved.get("position",Vector3.INF) as Vector3).distance_to(lift)<.15,
		"saved checkpoint is outside the duel, never inside a transient room")
	expect(await _take_command_cage(game,interact),"return trip uses the same physical cage")
	expect(not world.command_arena_active() and game.player.global_position.distance_to(lift)<5.0,
		"X inside the cage returns to the signed outpost approach")
	# Reuse a win from a legacy save without awarding it or replaying the fight.
	var old_key := "%d:0"%[WORLD.COMMANDER_ID+site]
	world._defeated[old_key]=true
	game._set_atlas_open(true)
	var target := StringName(WORLD.COMMAND_TOWER_PREFIX+str(site))
	expect(game.atlas._waypoints.any(func(row: Dictionary)->bool:return row.id==target and row.unlocked),
		"a saved win exposes an unlocked Atlas destination")
	await game._atlas_travel(target)
	expect(world.command_arena_active() and game.player.global_position.is_equal_approx(deck)
		and not is_instance_valid(world._commander),"Atlas travels to the summit with no rematch")
	expect(game._save_campaign(false),"saving on a secured rooftop succeeds")
	saved=SAVE.read(CAMPAIGN_FIXTURE)
	expect((saved.get("position",Vector3.INF) as Vector3).distance_to(lift)<.15,
		"fast travel records a durable ground checkpoint for cold Continue")
	game._set_atlas_open(false)
	var tower_lift = world._outpost_lift
	if not tower_lift._top:
		game.player.relocate_player(tower_lift.to_global(Vector3(0,tower_lift._rise+.12,-2.08)))
		for i in 16:
			await physics_frame
		game._input(interact)
		expect(tower_lift.transit() and not game._lift_in_transit(),"the summit call brings up the empty car without moving the caller")
		for i in 680:
			await physics_frame
			if not tower_lift.transit():
				break
		expect(tower_lift._top,"the recalled cage docks at the summit")
	expect(await _take_command_cage(game,interact),"a secured Atlas arrival can board the summit cage")
	expect(not world.command_arena_active() and game.player.global_position.distance_to(lift)<5.0,"return works after Atlas arrival")
	expect(await _take_command_cage(game,interact) and world.command_tower_can_depart(),"cleared ground lift allows a peaceful revisit")
	game._set_atlas_open(true)
	await game._atlas_travel(game.MERIDIAN_WAYPOINT)
	expect(not world.command_arena_active() and game.player.global_position.distance_to(world.spawn_at_base())<.15,
		"a secured tower also permits a normal Atlas departure")
	game.free()
	for path: String in [REWARD_FIXTURE,CAMPAIGN_FIXTURE,CAMPAIGN_FIXTURE+".previous"]:
		DirAccess.remove_absolute(path)
