extends SceneTree
const Game := preload("res://main.tscn")
const Room := preload("res://scripts/workshop_model_room.gd")
const Carry := preload("res://scripts/workshop_specimen_carry.gd")
const FieldAudio := preload("res://scripts/field_audio.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const Fauna := preload("res://scripts/basin_fauna_actor.gd")

func _initialize() -> void:
	call_deferred(&"_run")

func _take_landing_voice(room: Node3D, at: Vector3) -> void:
	var cue := room.get_node_or_null("SpecimenLandingFoley") as AudioStreamPlayer3D
	assert(is_instance_valid(cue),"a validated landing emits a directional voice")
	assert(cue.global_position.is_equal_approx(room.to_global(at+Vector3.UP*.035)))
	assert(cue.bus==&"SFX" and cue.max_distance<=7.0 and cue.unit_size<2.0)
	assert(cue.stream==FieldAudio.sample(&"lift_latch") and cue.is_in_group(&"field_audio_voice"))
	cue.free()

func _press_v(game: Node, echo := false) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_V
	key.pressed = true
	key.echo = echo
	game._input(key)

func _face(game: Node, room: Node3D, id: int) -> void:
	var stand: Vector3 = room._positions[id]
	var bounds: AABB = room._authored_bounds[id]
	game.player.relocate_player(room.inspect_position(id))
	game.player.camera.look_at(room.to_global(stand+Vector3.UP*(.73+minf(bounds.size.y*.5,1.4))))
	game._tick_surface_workshop()

func _verify_jump_detail(room: Room) -> void:
	# Mirror the full gallery test in the Windows lane.
	var witness: Vector3 = room.inspect_position(12)
	for i in Room.MAX_VISIBLE:
		room.update_case(witness)
	assert(room._payloads.has(11) and room._payloads.has(12))
	var held: Node3D = room._payloads[12]
	var neighbor: Node3D = room._payloads[11]
	for height: float in [1.5,2.9,3.8,4.5,2.1,.1]:
		room.update_case(witness+Vector3.UP*height)
		assert(room._payloads.get(12)==held and room._payloads.get(11)==neighbor,"lower floor retains adjacent originals during a jump")
		assert(not room._static_specimens[12].visible and not room._static_specimens[11].visible,"no baked substitution")
		assert(room._payloads.size()<=Room.MAX_VISIBLE)
	var upper := -1
	for i in room._positions.size():
		if room._positions[i].y>=Room.ROOF:
			upper=i
			break
	assert(upper>=0)
	var upper_witness: Vector3 = room.inspect_position(upper)
	for i in 5:
		room.update_case(upper_witness)
	assert(room._payloads.has(upper) and not room._payloads.has(12))
	var upper_held: Node3D = room._payloads[upper]
	for height: float in [1.5,3.5,.1]:
		room.update_case(upper_witness+Vector3.UP*height)
		assert(room._payloads.get(upper)==upper_held and not room._static_specimens[upper].visible)
		assert(room._payloads.size()<=Room.MAX_VISIBLE)
	print("CRACKSHOT WORKSHOP JUMP DETAIL PASS: lower and upper originals retained; no baked substitutions; bounded residency")

func _verify_turret_turntables(room: Room) -> bool:
	var verified := 0
	for id in room._factory.catalog.size():
		if room._factory.catalog[id].source!=&"turret":
			continue
		var mount := room._mounts[id] as Node3D
		var stand := room._specimen_colliders[id] as StaticBody3D
		var fixed_pose := stand.global_transform
		for i in 3:
			room.update_case(mount.to_global(Vector3(2,.15,-3)))
		var model := room._payloads.get(id) as Node3D
		if model==null or model.get_parent()!=mount:
			printerr("TURNTABLE failure phase 12 id=",id," observer=",room._specimen_observer," loaded=",room._payloads.has(id))
			return false
		model.rotation.y=0.0
		room.animate_previews(.10)
		if not is_equal_approx(model.rotation.y,-deg_to_rad(4.5)):
			printerr("TURNTABLE failure phase 16 id=",id," observer=",room._specimen_observer," loaded=",room._payloads.has(id))
			return false
		for i in 10:
			room.animate_previews(.10)
		if not is_equal_approx(model.rotation.y,-deg_to_rad(25.0)):
			printerr("TURNTABLE failure phase 20 id=",id," observer=",room._specimen_observer," loaded=",room._payloads.has(id))
			return false
		room.update_case(mount.to_global(Vector3(-2,.15,-3)))
		if room._payloads.get(id)!=model:
			printerr("TURNTABLE failure phase 23 id=",id," observer=",room._specimen_observer," loaded=",room._payloads.has(id))
			return false
		room.animate_previews(.10)
		if not is_equal_approx(model.rotation.y,-deg_to_rad(20.5)):
			printerr("TURNTABLE failure phase 26 id=",id," observer=",room._specimen_observer," loaded=",room._payloads.has(id))
			return false
		for i in 13:
			room.animate_previews(.10)
		if not is_equal_approx(model.rotation.y,deg_to_rad(25.0)):
			printerr("TURNTABLE failure phase 30 id=",id," observer=",room._specimen_observer," loaded=",room._payloads.has(id))
			return false
		room.update_case(mount.to_global(Vector3(0,.15,-3.0)))
		for i in 8:
			room.animate_previews(.10)
		if not is_zero_approx(model.rotation.y) or not stand.global_transform.is_equal_approx(fixed_pose):
			printerr("TURNTABLE failure phase 35 id=",id," observer=",room._specimen_observer," loaded=",room._payloads.has(id))
			return false
		for live_target in get_nodes_in_group(&"crackshot_target"):
			if model.is_ancestor_of(live_target):
				printerr("TURNTABLE failure phase 38 id=",id," observer=",room._specimen_observer," loaded=",room._payloads.has(id))
				return false
		room.update_case(mount.to_global(Vector3(0,.15,3.0)))
		if room._payloads.has(id):
			for i in 8:
				room.animate_previews(.10)
			if not is_zero_approx(model.rotation.y):
				return false
		elif not room._static_specimens[id].visible or not is_zero_approx(room._static_specimens[id].rotation.y):
			return false
		verified += 1
	print("WORKSHOP TURNTABLE WITNESS: %d real exhibits, stationary collision"%verified)
	return verified==2


func _run() -> void:
	# The gallery shares the same visual animation clock as living specimens.
	# Exercise full/half cycles across wrap and abrupt cadence changes without
	# instantiating a second world or changing habitat simulation.
	var clock := Fauna.new()
	clock._wing_phase=TAU*2.0-.015
	clock._wing_secondary_phase=TAU-.004
	var prior := Vector3(sin(clock._wing_phase),sin(clock._wing_phase*.5),sin(clock._wing_secondary_phase))
	clock._advance_wing_phase(.01,3.0)
	var next_pose := Vector3(sin(clock._wing_phase),sin(clock._wing_phase*.5),sin(clock._wing_secondary_phase))
	assert(prior.distance_to(next_pose)<.05,"wing poses are continuous through both clock wraps")
	var prior_phase: float = clock._wing_phase
	clock._advance_wing_phase(.01,9.0)
	assert(is_equal_approx(clock._wing_phase,prior_phase+.09),"rate changes affect the next increment, not the entire animation history")
	prior_phase=clock._wing_phase
	clock._advance_wing_phase(0.0,100.0)
	assert(is_equal_approx(clock._wing_phase,prior_phase),"paused presentation holds the wing pose")
	clock.free()
	var game := Game.instantiate()
	var save_path := "user://qa-workshop-carry-%d.cfg" % OS.get_process_id()
	game.campaign_save_path = save_path
	game.reward_save_path = save_path+".rewards"
	root.add_child(game)
	await process_frame
	var origin: Vector3 = game.player.global_position
	game._enter_surface_workshop(true)
	game._apply_capture_state(1.,true)
	var room: Room = game._surface_workshop
	assert(game.arsenal.workshop_observer and not game.arsenal._view.visible,"model workshop hides the normal held view")
	# The new room's static bodies must be registered in the physics
	# server before testing any direct-space queries.
	await physics_frame
	await physics_frame
	var deck_hit:=room.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(room.to_global(Vector3(-4.4,.6,4.5)),room.to_global(Vector3(-4.4,-.6,4.5)),1))
	if deck_hit.is_empty() or absf(room.to_local(deck_hit.position).y)>.015:
		printerr("CRACKSHOT WORKSHOP SPECIMEN CARRY FAIL: deck collision does not match authored datum: ",deck_hit)
		quit(1)
		return
	if not _verify_turret_turntables(room):
		printerr("CRACKSHOT WORKSHOP SPECIMEN CARRY FAIL: viewer turntables don't ease, bound or reset")
		game.free()
		quit(1)
		return
	# The live staging instructions belong to the front of the table, not
	# over the specimen handoff space. Check the rendered fascia geometry.
	var table := room.get_node("SpecimenStagingTable") as MeshInstance3D
	var stripe := room.get_node("SpecimenStageStripe") as MeshInstance3D
	var face := room.get_node_or_null("SpecimenStageCaptionPlaque") as MeshInstance3D
	var caption:Label3D
	for label:Label3D in room.find_children("*","Label3D",false,false):
		if label.text=="MODEL STAGING / V TO PICK UP OR SET DOWN":
			caption=label
			break
	var table_bounds := table.transform*table.get_aabb()
	var stripe_bounds := stripe.transform*stripe.get_aabb()
	var valid_mount := false
	if face!=null and caption!=null:
		var backing := face.transform*face.get_aabb()
		var extent := SignFit.dimensions(caption)
		var center := Vector2(caption.position.x,caption.position.y)
		var copy := Rect2(center-extent*.5,extent)
		var safe := Rect2(Vector2(backing.position.x,backing.position.y)+Vector2.ONE*.018,
			Vector2(backing.size.x,backing.size.y)-Vector2.ONE*.036)
		valid_mount=safe.encloses(copy) and backing.end.z>table_bounds.position.z and \
			backing.position.z<table_bounds.position.z and backing.end.y<stripe_bounds.position.y and \
			caption.position.z<backing.position.z and caption.basis.z.dot(Vector3.FORWARD)>.999 and \
			caption.font_size==40 and is_equal_approx(caption.visibility_range_end,12.0) and not caption.no_depth_test
	if not valid_mount:
		printerr("CRACKSHOT WORKSHOP SPECIMEN CARRY FAIL: staging label floats or misses its physical backing: caption=",caption.position if caption!=null else Vector3.INF,
			" tabletop=",table_bounds.end.y)
		quit(1)
		return
	# Confirm every newer plant preview derives from its live factory, not
	# merely from a matching resource name in the shipped mesh library.
	var plant_factory := Room.Gallery.Flora.new()
	var refreshed_plants := 0
	for specimen in room._factory.catalog.size():
		var row: Dictionary = room._factory.catalog[specimen]
		if row.source!=&"secondary_plant":
			continue
		var kind: int = row.variant
		var preview: ArrayMesh = room._static_specimens[specimen].mesh
		assert(preview==plant_factory.extra_display_mesh(kind) and preview==room._distant.get_item_mesh(specimen))
		assert(preview.get_meta(&"source_visual_revision",0)==Room.Gallery.Flora.EXTRA_DISPLAY_REVISION)
		var source_mesh: Mesh = plant_factory.understory(kind,StandardMaterial3D.new())
		var source_bounds := source_mesh.get_aabb()
		assert(Vector3(preview.get_meta(&"authored_size")).is_equal_approx(source_bounds.size))
		var original: Array = source_mesh.surface_get_arrays(0)
		var baked: Array = preview.surface_get_arrays(0)
		assert(original[Mesh.ARRAY_INDEX]==baked[Mesh.ARRAY_INDEX] and original[Mesh.ARRAY_COLOR]==baked[Mesh.ARRAY_COLOR],"current plant topology and pigments survive display scaling")
		refreshed_plants+=1
	assert(refreshed_plants==12 and Room.Gallery.Flora._extra_display_cache.size()==12,"all twelve newer plants share a bounded cache")
	# Windows also checks the live detail path, independently of the Web
	# gallery suite. Use temporary specimens, not gameplay or carry state.
	var textured_plants := 0
	var materials := {}
	for row: Dictionary in room._factory.catalog:
		if row.source not in [&"canopy",&"understory",&"secondary_plant"]:
			continue
		var display := Node3D.new()
		room.add_child(display)
		room._factory._build_asset(display,row.source,row.variant)
		var leaf := display.get_child(0) as MeshInstance3D
		assert(leaf!=null and leaf.mesh!=null,"flora detail exists")
		var skin := leaf.get_active_material(0) as ShaderMaterial
		var canopy: bool = row.source==&"canopy"
		var expected := "res://shaders/canopy_bark.gdshader" if canopy else "res://shaders/basin_understory.gdshader"
		assert(skin!=null and skin.shader.resource_path==expected,"field shader: "+str(row.id))
		assert(skin.get_shader_parameter(&"museum_preview")==true,"museum shape remains stationary")
		assert(skin.get_meta(&"workshop_bake_tint")==Color.WHITE,"preserve baked vertex pigments")
		var channels: Array = leaf.mesh.surface_get_arrays(0)
		assert(channels[Mesh.ARRAY_TEX_UV]!=null and channels[Mesh.ARRAY_TEX_UV].size()==channels[Mesh.ARRAY_VERTEX].size(),"keep texture mapping")
		assert(channels[Mesh.ARRAY_COLOR]!=null and channels[Mesh.ARRAY_COLOR].size()==channels[Mesh.ARRAY_VERTEX].size(),"keep original plant pigment")
		if canopy:
			assert(skin.get_shader_parameter(&"bark_relief")!=null,"field bark atlas")
		materials[skin.get_instance_id()]=true
		textured_plants+=1
		display.free()
	assert(textured_plants==24 and materials.size()==2,"all flora detail specimens share just two materials")
	assert(Room.Gallery.FLORA_CANOPY.get_shader_parameter(&"museum_preview")!=true,"outdoor resource is unchanged")
	print("CRACKSHOT WORKSHOP FLORA TEXTURE PASS: ",textured_plants," stationary textured specimens, two shared materials")

	var id := -1
	for specimen in room._factory.catalog.size():
		if room._factory.catalog[specimen].title.nocasecmp_to("Silt Strider")==0:
			id = specimen
	assert(id>=0)
	assert(room._specimen_colliders.size()==room._factory.catalog.size())
	var plaques := room.get_node("InspectionPlaques") as MultiMeshInstance3D
	assert(plaques.multimesh.instance_count==room._factory.catalog.size()*2)
	var titles := 0
	var scales := 0
	for node: Node in room.get_children():
		if not node is Label3D or not node.has_meta(&"specimen_id"):
			continue
		var specimen: int = node.get_meta(&"specimen_id")
		var stand: Vector3 = room._positions[specimen]
		var pad: Vector3 = room._pad_sizes[specimen]
		var normal: Vector3 = node.basis.z
		var depth := (pad.x if absf(normal.x)>.5 else pad.z)*.5
		var is_name: bool = node.has_meta(&"specimen_name_caption")
		titles+=int(is_name)
		scales+=int(not is_name)
		var expected_y := Room.SPECIMEN_NAME_Y if is_name else Room.SPECIMEN_SCALE_Y
		assert(absf(node.position.y-stand.y-expected_y)<.001)
		assert(absf((node.position-stand).dot(normal)-depth-Room.SPECIMEN_LABEL_OFFSET)<.001)
		var expected_range: float = Room.SPECIMEN_NAME_RANGE if is_name else Room.SPECIMEN_SIZE_RANGE
		assert(is_equal_approx(node.visibility_range_end,expected_range),"caption uses its intended close inspection range")
		assert(not node.no_depth_test and not node.double_sided)
	assert(titles==room._factory.catalog.size()*2 and scales==titles,"every specimen has two close-range mounted caption pairs, not floating text")
	for collider in room._specimen_colliders:
		assert(collider.collision_layer==1 and collider.get_child_count()==1)
		assert(((collider.get_child(0) as CollisionShape3D).shape as BoxShape3D).size.x>0.0)
	_verify_jump_detail(room)
	_face(game,room,id)
	assert(room._payloads.has(id) and game.navigation_hint.text=="V: PICK UP MODEL")
	var detail: Node3D = room._payloads[id]
	_press_v(game)
	assert(room._carry.specimen==id and detail.get_parent()==room and not room._static_specimens[id].visible)
	assert(room._specimen_colliders[id].collision_layer==0,"no invisible collision remains when the model is removed")
	game._tick_surface_workshop()
	assert(room.is_carrying_specimen() and not game._workshop_optics_model.visible,"carried model takes precedence over lowered optics")
	assert(not game.arsenal._view.visible,"held view stays hidden during specimen carry")
	_press_v(game,true)
	assert(room._carry.specimen==id)
	var downward := Transform3D(Basis.looking_at(Vector3.DOWN,Vector3.FORWARD),game.player.camera.global_position)
	assert(room._carry._floor_drop(room,game.player.global_position,downward)==null,"vertical gaze cannot stage a specimen beneath the player's feet")
	detail = room._payloads[id]
	var first: Vector3 = detail.global_position
	# Aim at the existing tabletop from outside its automatic staging
	# radius. Previously the fixed floor ray could not reach this surface.
	var aim_approach:Vector3=room.to_global(Carry.STATION+Vector3(0,.03,-2.55))
	# Relocation can leave the rendered camera's previous physics sample
	# at the old exhibit until the next frame. Supply an exact test eye
	# instead of mixing a teleported body with a stale interpolated view.
	var aim_origin:Vector3=aim_approach+Vector3.UP*1.65
	var aim_target:Vector3=room.to_global(Carry.STATION+Vector3.UP*.86)
	var aim_eye:=Transform3D(Basis.looking_at(aim_target-aim_origin),aim_origin)
	assert(not room._carry._at_station(room,aim_approach),"aimed placement is independent of automatic table staging")
	var raw_aim:=room.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(aim_origin,aim_origin-aim_eye.basis.z*Carry.AIM_DROP_REACH,1))
	var aimed:Variant=room._carry._floor_drop(room,aim_approach,aim_eye)
	if raw_aim.is_empty() or String(raw_aim.collider.name)!="SpecimenStagingTableBody" or aimed==null or absf(Vector3(aimed).y-Carry.TABLE_HEIGHT)>=.04 or Vector2(aimed.x-Carry.STATION.x,aimed.z-Carry.STATION.z).length()>=.1:
		printerr("CRACKSHOT WORKSHOP SPECIMEN CARRY FAIL: expected elevated reticle landing; eye=",aim_origin," target=",aim_target," raw hit=",raw_aim," accepted landing=",aimed)
		quit(1)
		return
	var approach := room.to_global(Carry.STATION+Vector3(0,.03,-2.0))
	game.player.relocate_player(approach)
	game._tick_surface_workshop()
	assert(detail.global_position.distance_to(first)>5.0 and room._payloads[id]==detail)
	assert(game.navigation_hint.text=="V: SET MODEL ON TABLE")
	var previous_preview := FieldAudio.allow_headless_preview
	FieldAudio.allow_headless_preview = true
	_press_v(game)
	assert(room._carry.staged.has(id) and room._carry.specimen<0
		and detail.scale.is_equal_approx(Vector3.ONE) and not room._static_specimens[id].visible)
	var table_landing: Vector3=Carry.STATION+Vector3.UP*Carry.TABLE_HEIGHT
	assert(Vector3(room._carry.staged[id]).is_equal_approx(table_landing),"table reserves the original exact landing")
	assert(room._carry._settling.has(id),"clear staging table uses the same gravity as floor placement")
	var table_start: float=detail.position.y
	assert(table_start>table_landing.y and table_start<=table_landing.y+Carry.DROP_MAX_HEIGHT+.001)
	room._carry.advance_drops(room,.05)
	assert(detail.position.y<table_start and detail.position.y>table_landing.y,"table drop advances smoothly")
	assert(room.get_node_or_null("SpecimenLandingFoley")==null,"the cue waits for actual table contact")
	room._carry.advance_drops(room,1.0)
	assert(detail.position.is_equal_approx(table_landing) and not room._carry._settling.has(id),"table model lands at its reserved point")
	_take_landing_voice(room,table_landing)
	room._carry.advance_drops(room,1.0)
	assert(room.get_node_or_null("SpecimenLandingFoley")==null,"past contacts do not play again")
	game._tick_surface_workshop()
	assert(not room.is_carrying_specimen() and game._workshop_optics_model.visible,"staged model releases the lowered optics")
	assert(not game.arsenal._view.visible,"held view stays hidden after staging")
	# Carry a second natural specimen while the first stays staged.
	var second := -1
	for i in room._factory.catalog.size():
		if room._factory.catalog[i].source==&"fauna" and i!=id:
			second=i
			break
	assert(second>=0)
	_face(game,room,second)
	_press_v(game)
	assert(room._carry.specimen==second and room._carry.staged.has(id) and room._carry.reserved_count()==2)
	assert(not room._carry._clear_stage(room,detail.position,second),"staged models cannot overlap")
	# Probe actual floor clearance on the open side aisles, away from
	# the central relief table and the already occupied staging table.
	# The first fixture was too close to the relief's collision volume.
	var floor_at: Variant = null
	for location: Vector3 in [Vector3(-4.4,.12,4.5),Vector3(-4.4,.12,-4.5),Vector3(4.4,.12,-4.5)]:
		game.player.relocate_player(room.to_global(location))
		game.player.camera.look_at(room.to_global(location+Vector3(0,.48,-signf(location.z)*1.5)))
		game.player.force_update_transform()
		game.player.camera.force_update_transform()
		floor_at=room._carry._floor_drop(room,game.player.global_position,game.player.camera.global_transform)
		if floor_at!=null:
			break
	if floor_at==null:
		printerr("CRACKSHOT WORKSHOP SPECIMEN CARRY FAIL: no clear side aisle staging position for ",room._factory.catalog[second].title)
		quit(1)
		return
	_press_v(game)
	assert(room._carry.staged.has(id) and room._carry.staged.has(second) and room._carry.specimen<0)
	assert(Vector3(room._carry.staged[second]).is_equal_approx(floor_at),"input stages at the physically checked point")
	assert(room._specimen_colliders[second].collision_layer==0)
	var dropped: Node3D = room._payloads[second]
	var landing: Vector3 = floor_at
	assert(room._carry._settling.has(second),"clear aisle allows gravity settling")
	var start_height := dropped.position.y
	assert(start_height>landing.y and start_height<=landing.y+Carry.DROP_MAX_HEIGHT+.001)
	room._carry.advance_drops(room,0.0)
	assert(is_equal_approx(dropped.position.y,start_height),"zero clock advance holds the pose")
	room._carry.advance_drops(room,.05)
	assert(dropped.position.y<start_height and dropped.position.y>landing.y,"fall advances without snapping")
	assert(room.get_node_or_null("SpecimenLandingFoley")==null,"the cue waits for actual floor contact")
	room._carry.advance_drops(room,1.0)
	assert(dropped.position.is_equal_approx(landing) and not room._carry._settling.has(second),"land exactly at the reserved safe point")
	_take_landing_voice(room,landing)
	FieldAudio.allow_headless_preview = previous_preview
	game.player.relocate_player(approach)
	game._tick_surface_workshop()
	# Staged specimens reserve their detail slots as the
	# player moves into a distant crowded gallery.
	for i in Room.MAX_VISIBLE+2:
		room.update_case(room.inspect_position(12))
	assert(room._payloads.has(id) and room._payloads.has(second) and room._payloads.size()<=Room.MAX_VISIBLE and room._payloads.size()>=4)
	game._pause(false)
	assert(room._carry.staged.has(id) and game.menu_card.visible)
	_press_v(game)
	assert(room._carry.staged.has(id),"pausing doesn't unstage or accept the gameplay key")
	game.play_button.pressed.emit()
	game._apply_capture_state(1.,true)
	game.player.camera.look_at(detail.global_position+Vector3.UP*.3)
	_press_v(game)
	assert(not room._carry.staged.has(id) and room._carry.specimen==id)
	_face(game,room,id)
	_press_v(game)
	assert(room._carry.specimen<0 and detail.get_parent()==room._mounts[id] and detail.transform==Transform3D.IDENTITY)
	assert(room._specimen_colliders[id].collision_layer==1,"returning an exhibit restores collision")
	var arch_id := -1
	for i in room._factory.catalog.size():
		if room._factory.catalog[i].id=="basin_arch":
			arch_id=i
	assert(arch_id>=0)
	_face(game,room,arch_id)
	_press_v(game)
	assert(room._carry.specimen==arch_id,"the large infrastructure display can be carried as a scaled preview")
	_press_v(game)
	assert(room._carry.specimen<0,"returning the large specimen restores its original plinth")
	_face(game,room,id)
	_press_v(game)
	assert(room._carry.specimen==id)
	detail = room._payloads[id]
	game._pause(false)
	game.main_menu_button.pressed.emit()
	assert(room._carry.specimen<0 and room._carry.staged.is_empty() and room._carry._settling.is_empty() and detail.get_parent()==room._mounts[id])
	assert(room._payloads[second].get_parent()==room._mounts[second] and room._specimen_colliders[second].collision_layer==1)
	assert(not is_instance_valid(game._surface_workshop) and not FileAccess.file_exists(save_path)
		and game.player.global_position.is_equal_approx(origin))
	game._enter_surface_workshop(false)
	game._apply_capture_state(1.,true)
	_press_v(game)
	assert(game._materials_workshop() and not game._surface_workshop.is_carrying_specimen())
	assert(game.arsenal.workshop_observer and not game.arsenal._view.visible,"materials workshop also hides the normal held view")
	game._pause(false)
	game.main_menu_button.pressed.emit()
	game.free()
	print("CRACKSHOT WORKSHOP SPECIMEN CARRY PASS: V lifts Silt Strider, moves it to table, reserves multiple details, resets all loans on leave")
	quit()
