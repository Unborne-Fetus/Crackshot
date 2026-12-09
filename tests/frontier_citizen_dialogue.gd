extends SceneTree
const GAME := preload("res://main.tscn")
const SETTLEMENT := preload("res://scripts/friendly_frontier.gd")
const ARENA := preload("res://scripts/arena.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const SURFACES := preload("res://scripts/surface_catalog.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	# Instantiate the same authored sign geometry for each settlement,
	# independent of which live frontier chunk is currently streamed.
	var fixture := Node3D.new()
	root.add_child(fixture)
	var flat_ground := func(_p: Vector2) -> float: return 10.0
	var checked := 0
	var wrapped_messages := 0
	var checked_glyphs: Array[Label3D] = []
	var previous_deck: MeshInstance3D
	var previous_post: MeshInstance3D
	var cached_deck: Mesh
	var cached_finish: Material
	for row: Dictionary in SETTLEMENT.sites():
		SETTLEMENT.new()._build(fixture,row.position,flat_ground,row)
		var authored := fixture.get_child(-1) as Node3D
		var profiles := {}
		var shared := {}
		for node in authored.get_children():
			if not node.has_meta(&"structure_finish"):
				continue
			var part := node as MeshInstance3D
			var profile: StringName = part.get_meta(&"structure_finish")
			var material := part.material_override as ShaderMaterial
			assert(material!=null and material.shader==SETTLEMENT.FIELD_FINISH,"structural surfaces use world material")
			var spec: Array = SETTLEMENT.STRUCTURAL_FINISHES[profile]
			var regional: Array = SETTLEMENT.SITE_FINISHES[row.id]
			var atlas: StringName = spec[0]
			match profile:
				&"deck": atlas = regional[3]
				&"wall": atlas = regional[4]
				&"roof": atlas = regional[5]
			assert(material.get_shader_parameter(&"surface_material_id")==SURFACES.id(atlas),"regional or shared atlas profile is applied")
			assert(is_equal_approx(float(material.get_shader_parameter(&"surface_material_mix")),float(spec[3])),"authored mix retained")
			if shared.has(profile):
				assert(shared[profile]==material,"repeated structural surfaces share a material")
			shared[profile]=material
			profiles[profile]=int(profiles.get(profile,0))+1
			if profile==&"deck":
				if is_instance_valid(previous_deck):
					assert(part.mesh==previous_deck.mesh and material!=previous_deck.material_override,"decks share immutable geometry and keep distinct regional finishes")
				if cached_deck==null:
					cached_deck=part.mesh
					cached_finish=part.material_override
				previous_deck=part
			if profile==&"post":
				if is_instance_valid(previous_post) and previous_post.get_parent()!=authored:
					assert(part.mesh==previous_post.mesh and material!=previous_post.material_override,"posts share immutable geometry and keep distinct regional casts")
				previous_post=part
		assert(profiles=={&"deck":1,&"footing":4,&"ramp":6 if row.id=="rainwell" else 4,&"post":4,&"roof":1,&"wall":1,&"plaque":1},
			"original architecture and the Rainwell west flights use the intended profiles")
		if row.id=="lantern":
			var lamps := authored.get_children().filter(func(node): return node.has_meta(&"lantern_support"))
			assert(lamps.size()==2,"both lantern supports are present")
			for lamp in lamps:
				var body := lamp.get_child(0) as StaticBody3D
				var hit := body.get_child(0) as CollisionShape3D
				var box := hit.shape as BoxShape3D
				assert(box.size.is_equal_approx(Vector3(.17,3.2,.17)) and not hit.disabled and body.collision_layer==1,"lamp post has exact physical bounds")
		var fascia := authored.get_node("PavilionFascia") as MeshInstance3D
		var header := authored.get_node("PavilionName") as Label3D
		var header_area: Vector2 = header.get_meta(&"sign_safe_area")
		var header_size := SignFit.dimensions(header)
		assert(fascia.get_child_count()==0 and fascia.mesh.size.is_equal_approx(Vector3(5.66,.66,.16)),"fascia is decorative and maintains the walkway")
		assert(header.text==row.name and header_size.x<=header_area.x+.001 and header_size.y<=header_area.y+.001,"pavilion name fits")
		assert(header.position.z>fascia.position.z+fascia.mesh.size.z*.5 and is_equal_approx(header.position.y,fascia.position.y),"pavilion header is centered and clear of its backing")
		assert(fascia.position.y-fascia.mesh.size.y*.5>2.2,"fascia retains head clearance")
		var message := authored.get_node("PavilionMessage") as Label3D
		var arrival := authored.get_node("ArrivalName") as Label3D
		assert(message.text==row.dialogue and arrival.text==row.name,"original sign copy preserved")
		for sign: Label3D in [message,arrival]:
			var area: Vector2 = sign.get_meta(&"sign_safe_area")
			var measured := SignFit.dimensions(sign)
			assert(measured.x<=area.x+.001 and measured.y<=area.y+.001,"settlement sign fits within its plaque")
			assert(sign.pixel_size>0.0 and sign.no_depth_test==false,"physical sign remains depth tested")
			checked+=1
		assert(arrival.position.is_equal_approx(Vector3(0,2.1,-6.75)) and is_equal_approx(arrival.rotation.y,PI),"arrival sign centered outside backing")
		assert(message.position.z>-4.71,"pavilion lettering sits outside the wall")
		assert(message.autowrap_mode==TextServer.AUTOWRAP_WORD_SMART and message.pixel_size>=.00715,
			"public dialogue remains at its larger readable size")
		checked_glyphs.append_array([header,message,arrival])
	assert(checked==14,"both plaque types checked at all seven settlements")
	await process_frame
	await process_frame
	for sign: Label3D in checked_glyphs:
		# The measurement used by the renderer is independent of our helper.
		var actual := sign.get_aabb()
		var area: Vector2 = sign.get_meta(&"sign_safe_area")
		var outline := sign.outline_size*sign.pixel_size
		assert(actual.size.x>.05 and actual.size.y>.04
			and maxf(absf(actual.position.x),absf(actual.end.x))+outline<=area.x*.5+.002
			and maxf(absf(actual.position.y),absf(actual.end.y))+outline<=area.y*.5+.002,
			"real glyph extents and outlines stay inside the assigned sign")
		if sign.name==&"PavilionMessage" and actual.size.y>ThemeDB.fallback_font.get_height(sign.font_size)*sign.pixel_size*1.4:
			wrapped_messages+=1
	assert(wrapped_messages>=2,"long live messages use the public wall space for two lines")
	fixture.free()
	var reload_fixture := Node3D.new()
	root.add_child(reload_fixture)
	var first: Dictionary = SETTLEMENT.sites()[0]
	SETTLEMENT.new()._build(reload_fixture,first.position,flat_ground,first)
	var deck: MeshInstance3D
	for part in reload_fixture.get_child(0).get_children():
		if part.get_meta(&"structure_finish",&"")==&"deck":
			deck=part as MeshInstance3D
			break
	assert(deck!=null and deck.mesh==cached_deck and deck.material_override==cached_finish,"stream reload reuses the original resources")
	assert(SETTLEMENT._box_meshes.size()<=SETTLEMENT.PRIMITIVE_CACHE_LIMIT and SETTLEMENT._capsule_meshes.size()<=SETTLEMENT.PRIMITIVE_CACHE_LIMIT,"primitive caches remain bounded")
	reload_fixture.free()
	var game = GAME.instantiate()
	game.campaign_save_path = "user://test_frontier_dialogue_no_campaign.cfg"
	game.reward_save_path = "user://test_frontier_dialogue_no_rewards.cfg"
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.arena.set_physics_process(false)
	game.player.set_physics_process(false)
	var world: Node3D = game.arena.open_world
	var site: Dictionary = SETTLEMENT.sites()[0]
	# The same scene uses its normal generated chunk and collider; the only
	# OS override is local to this disposable verification scene.
	world.expansion_mode = 0
	assert(world.map_area_sq_miles()==40 and not world.contains_position(world._world(site.position,0.0)))
	world.expansion_mode = 1
	assert(world.map_area_sq_miles()==160 and world.contains_position(world._world(site.position,0.0)))
	var key: Vector2i = world._cell(site.position)
	world._ensure_chunk(key)
	world._set_collision(key,true)
	await physics_frame
	await physics_frame
	var local := get_nodes_in_group(&"friendly_frontier_citizen")
	assert(local.size()==2,"one streamed settlement should have exactly two residents")
	var citizen: Node3D = local[0]
	assert(not citizen.is_in_group(&"arena_enemy"))
	var ground := PhysicsRayQueryParameters3D.create(citizen.global_position+Vector3.UP*.30,citizen.global_position-Vector3.UP*2.0,1)
	var walkable := world.get_world_3d().direct_space_state.intersect_ray(ground)
	assert(not walkable.is_empty() and absf(float(walkable.position.y)-citizen.global_position.y)<.6,"real resident deck is walkable")
	game.player.relocate_player(citizen.global_position+Vector3.RIGHT)
	game.player.active=true
	game.current_range=ARENA.RangeId.WORLD
	game.playing=true
	game.capture_confirmed=true
	game.hud.show()
	game._tick_frontier_dialogue(.24)
	assert(game._frontier_dialogue.visible and game._frontier_dialogue.text.contains("TALK TO"))
	var interact := InputEventKey.new()
	interact.pressed = true
	interact.physical_keycode = KEY_X
	game._input(interact)
	assert(game._frontier_dialogue.text.contains(String(citizen.get_meta(&"frontier_dialogue",""))))
	assert(game._frontier_dialogue_time>0.0)
	game.player.relocate_player(citizen.global_position+Vector3.RIGHT*20.0)
	assert(not game._talk_to_frontier_citizen(),"cannot activate a distant resident")
	game.atlas.show()
	game._tick_frontier_dialogue(.25)
	assert(not game._frontier_dialogue.visible,"Atlas clears the dialogue overlay")
	game.free()
	print("CRACKSHOT FRONTIER CITIZEN DIALOGUE PASS")
	quit()
