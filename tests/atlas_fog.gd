extends SceneTree

const FOG := preload("res://scripts/atlas_fog.gd")
const SAVE := preload("res://scripts/campaign_save.gd")
const GAME := preload("res://main.tscn")
const WORLD := preload("res://scripts/open_world.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(value: bool, reason: String) -> void:
	if not value:
		failures+=1
		printerr("ATLAS FOG FAIL: ",reason)

func _alpha(fog: RefCounted, at: Vector2) -> float:
	var pixel: Vector2i = fog._cell(at)
	return fog._image.get_pixel(pixel.x,FOG.SIDE-1-pixel.y).a

func _run() -> void:
	var fog := FOG.new()
	var friendly := Vector2(-6450,4700)
	var wild := Vector2(4560,-1620)
	var remote := Vector2(3250,7950)
	fog.seed_known_places([friendly])
	expect(_alpha(fog,friendly)>.45 and _alpha(fog,friendly)<.70 and not fog.is_explored(friendly),
		"friendly terrain is partially visible without pretending it was explored")
	expect(_alpha(fog,friendly+Vector2(175,0))>_alpha(fog,friendly) and _alpha(fog,friendly+Vector2(520,0))>.95,
		"friendly reveal is small and fades back to unknown")
	expect(_alpha(fog,wild)==1.0 and _alpha(fog,remote)==1.0,"ordinary unvisited locations are opaque, with no terrain bleed-through")
	expect(fog.note_position(wild) and _alpha(fog,wild)<.01 and fog.is_explored(wild) and not fog.note_position(wild),
		"active travel reveals a bounded area and staying in one tile does not recalculate")
	expect(not fog.is_explored(remote) and _alpha(fog,remote)>.95,"unvisited areas stay covered")
	var snapshot := fog.checkpoint()
	var fresh := FOG.new()
	fresh.restore(snapshot)
	expect(fresh.is_explored(wild) and not fresh.is_explored(friendly),"only actual exploration is remembered")
	fresh.restore(PackedByteArray([255]))
	expect(not fresh.is_explored(wild),"malformed payload does not expose unrelated cells")
	var atlas_regions := [Rect2(-WORLD.HALF,0,WORLD.SIDE_METERS,WORLD.SIDE_METERS),
		Rect2(-WORLD.SIDE_METERS,-WORLD.HALF,WORLD.SIDE_METERS*2.0,WORLD.SIDE_METERS*2.0)]
	for bounds: Rect2 in atlas_regions:
		expect(Rect2(Vector2.ZERO,Vector2.ONE*FOG.SIDE).encloses(fog.texture_region(bounds)),
			"source coordinates cover the %s map without oversampling"%bounds)

	var suffix := str(Time.get_ticks_usec())
	var path := "user://atlas-fog-"+suffix+".cfg"
	var legacy_pin := Vector2(98,400)
	expect(SAVE.write(path,{"position":Vector3(0,0,WORLD.NORTH-400),"atlas_pin":{"map":legacy_pin},"health":63.0}),
		"legacy save fixture predates fog fields")
	var game := GAME.instantiate()
	game.campaign_save_path=path
	game.reward_save_path="user://atlas-fog-reward-"+suffix+".cfg"
	root.add_child(game)
	current_scene=game
	await process_frame
	var atlas: Control = game.atlas
	var land: Node3D = atlas.terrain
	var town_idx := -1
	for i in WORLD.POIS.size():
		if WORLD.POIS[i][2]=="village":
			town_idx=i
			break
	expect(town_idx>=0 and _alpha(atlas._fog,land.site_map(town_idx))<.72 and atlas._known_site(town_idx),
		"real friendly town receives an Atlas opening at startup")
	var undisclosed_idx := 0 if WORLD.HUB_SITE!=0 and WORLD.POIS[0][2]!="village" else 1
	expect(not atlas._known_site(undisclosed_idx),"undiscovered map landmark does not show as known")
	expect(game._title_screen.buttons["PlayCampaign"].text.begins_with("CONTINUE") and atlas.navigation_pin==legacy_pin,
		"legacy save continues without migration, missing fog doesn't wipe its pin")
	game._title_screen.buttons["PlayCampaign"].pressed.emit()
	var actual_position: Vector3 = game.player.global_position
	var actual_on_map := Vector2(actual_position.x,WORLD.NORTH-actual_position.z)
	expect(atlas._fog.is_explored(actual_on_map) and not atlas._fog.is_explored(remote),"Continue reveals its actual loaded position, not the entire map")
	var terrain_point: Vector2=land.site_map(undisclosed_idx)
	atlas.note_exploration(land._world(terrain_point,0.0))
	expect(atlas._known_site(undisclosed_idx) and _alpha(atlas._fog,terrain_point)<.01,
		"visiting the real landmark reveals its terrain and enables its marker")
	expect(game._save_campaign(false),"exploration commits using ordinary campaign save")
	var saved := SAVE.read(path)
	expect(saved.get("atlas_pin",{}).get("map")==legacy_pin and saved.has("atlas_exploration") and saved.health==63.0,
		"checkpoint keeps pin, health and the independent fog mask")
	atlas.restore_exploration(saved.atlas_exploration)
	expect(atlas._fog.is_explored(terrain_point) and atlas.navigation_pin==legacy_pin
		and not atlas.navigation_hint(actual_position,Vector3.FORWARD).is_empty(),
		"restored terrain still honors the existing pin and minimap directional tracking")
	var isolated_tower := Vector2(800,3510)
	var around_tower := isolated_tower+Vector2(520,0)
	atlas.set_waypoints([{"id":&"test_complete","map":isolated_tower,"title":"Survey tower","unlocked":false}])
	expect(not atlas._fog.is_explored(around_tower),"an unclaimed tower does not reveal the surrounding basin")
	atlas.set_waypoints([{"id":&"test_complete","map":isolated_tower,"title":"Survey tower","unlocked":true}])
	expect(atlas._fog.is_explored(around_tower),"a linked tower reveals more than the walking survey radius")
	land._secured[undisclosed_idx]=true
	var around_outpost := terrain_point+Vector2(0,520)
	atlas.refresh_completed_surveys()
	expect(atlas._fog.is_explored(around_outpost),"a secured outpost reveals its local neighborhood")
	atlas.restore_exploration(PackedByteArray())
	expect(atlas._fog.is_explored(around_tower) and atlas._fog.is_explored(around_outpost)
		and not atlas._fog.is_explored(remote),"legacy unlocks restore their bounded survey without revealing remote sites")
	game.queue_free()
	await process_frame
	for ending: String in ["",".pending",".previous"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+ending))
	if failures==0:
		print("CRACKSHOT ATLAS FOG PASS: explored terrain, partial civil hints, legacy Continue, preserved pin and tracking")
	quit(int(failures>0))
