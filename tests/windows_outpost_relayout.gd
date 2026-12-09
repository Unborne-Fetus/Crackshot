extends SceneTree

const World := preload("res://scripts/open_world.gd")
const Player := preload("res://scripts/player.gd")
const Atlas := preload("res://scripts/basin_atlas.gd")
const Frontier := preload("res://scripts/frontier_waypoints.gd")
const Friendly := preload("res://scripts/friendly_frontier.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("WINDOWS OUTPOST RELAYOUT FAIL: ",label)

func _run() -> void:
	var web := World.new()
	web.expansion_mode = 0
	var wide := World.new()
	wide.expansion_mode = 1
	root.add_child(web)
	root.add_child(wide)
	# The actual ordinary settlement builder must no longer add decorative
	# facade captions. Keep its building geometry and solid parts.
	var settlement_count:=0
	for site_id:int in range(World.POIS.size()):
		var site:Array=World.POIS[site_id]
		if site_id==World.HUB_SITE or site_id in World.FORT_IDS or site[2]=="anomaly":
			continue
		var settlement_at:Vector2=web.site_map(site_id)
		var holder:=Node3D.new()
		holder.position=web._world(settlement_at,0.0)
		web.add_child(holder)
		web._landmark(holder,settlement_at,site_id)
		var settlement:=holder.get_child(0) as Node3D
		# Relay labels are functional cabinet signage. Both faces carry
		# the same deliberately wrapped text; nothing else may add captions.
		var relay_faces: Array[float] = []
		for node: Node in settlement.find_children("*","Label3D",true,false):
			var caption := node as Label3D
			var outward := signf(caption.position.z-30.0)
			var cabinet_face := caption.text=="DISPATCH\nRELAY" and caption.get_parent()==settlement \
				and is_equal_approx(caption.position.x,.90) and is_equal_approx(caption.position.y,.78) \
				and is_equal_approx(absf(caption.position.z-30.0),.275) \
				and caption.basis.z.dot(Vector3.BACK*outward)>.999 \
				and caption.billboard==BaseMaterial3D.BILLBOARD_DISABLED and not caption.double_sided
			expect(cabinet_face,"settlement %d has no decorative facade captions"%site_id)
			if cabinet_face:
				relay_faces.append(outward)
		relay_faces.sort()
		expect(relay_faces==[-1.0,1.0],"settlement %d keeps both physical relay cabinet faces"%site_id)
		expect(settlement.has_meta(&"frontier_collider_count") and int(settlement.get_meta(&"frontier_collider_count"))>0,"settlement structure remains solid")
		settlement_count+=1
		holder.free()
	expect(settlement_count>0,"actual non-fort settlement builders inspected")
	var map := Atlas.new()
	map.terrain = wide
	map.size = Vector2(1100,920)
	var new_centers: Array[Vector2] = []
	var moved := 0
	for id in World.POIS.size():
		var legacy: Vector2 = World.POIS[id][1]
		var at := wide.site_map(id)
		expect(web.site_map(id)==legacy,"Web position stays unchanged: %d"%id)
		if id not in World.WINDOWS_FORT_LAYOUT:
			expect(at==legacy,"unmoved landmark stays unchanged: %d"%id)
			continue
		moved += 1
		var affine := World.HUB_MAP+(legacy-World.HUB_MAP)*2.0
		var displacement := (at-affine).abs()
		if id==World.GHOSTLIGHT_SITE:
			expect(at==World.GHOSTLIGHT_WINDOWS_CENTER and at.distance_to(World.HUB_MAP)+490.0<
				World.GHOSTLIGHT_PREVIOUS_WINDOWS_CENTER.distance_to(World.HUB_MAP),
				"motorcycle district is genuinely closer, with the same POI identity")
		else:
			expect(displacement.x<=World.CELL*.5+.01 and displacement.y<=World.CELL*.5+.01
				and wide.map_bounds().grow(-500).has_point(at),
				"same original relative direction at twice the scale, with only a local tile snap: %d"%id)
		for prior in new_centers:
			expect(at.distance_to(prior)>1950.0,"no outer fort clustering: %d"%id)
		new_centers.append(at)
		for site: Dictionary in Friendly.SITES:
			expect(at.distance_to(site.position)>800.0,"friendly stop remains well outside hostile fort: %d"%id)
		for tower: Dictionary in Frontier.SITES:
			expect(at.distance_to(tower.position)>800.0,"frontier relay remains outside hostile fort: %d"%id)
		expect(wide.fort_index_at(at)==id and wide.fort_index_at(legacy)!=id
				and web.fort_index_at(legacy)==id,"physical bounds move on Windows only: %d"%id)
		expect(wide.fort_garrison_size(id)>0 and wide._fort_unit_id(id,wide._cell(at))==web._fort_unit_id(id,web._cell(legacy)),
			"stable command-cell guard key and live garrison: %d"%id)
		var gate := wide.route_endpoint(id,at+Vector2(1000,0))
		expect(gate.is_equal_approx(at+Vector2(World.FORT_HALF,0.0)),
			"new connecting route targets actual physical gate: %d"%id)
		for x: float in [-280.0,0.0,280.0]:
			for y: float in [-280.0,0.0,280.0]:
				var p := at+Vector2(x,y)
				expect(wide.height_at(p)>World.WATER_LEVEL+4.0,"dry base precinct: %d"%id)
		var cell := wide._cell(at)
		wide._ensure_chunk(cell)
		var district:Node=wide.chunks[cell].get_node_or_null("FortressDistrict")
		if district!=null:
			expect(district.find_children("*","Label3D",true,false).is_empty(),"fortress district has no decorative facade captions: %d"%id)
		var name := String(World.POIS[id][0]).replace(" ","_").replace("'","")
		expect(wide.chunks[cell].has_node(NodePath(name+"/BossLiftMarker_%d"%id)),
			"live boss lift spawns at moved fort: %d"%id)
		var old_save := wide._world(legacy,wide.height_at(legacy)+30.0)
		var new_save := wide.relocate_legacy_checkpoint(old_save)
		expect(wide._map(new_save)==legacy and absf(new_save.y-wide._rendered_height(legacy)-.08)<.015,
			"old elevated fort checkpoint lands safely in place: %d"%id)
		var untouched := wide.command_lift_position(id)
		expect(wide.relocate_legacy_checkpoint(untouched)==untouched,"live checkpoints are untouched: %d"%id)
		map.restore_pin({"map":World.command_lift_map(id),"site":id,"waypoint":&""})
		expect(map.navigation_pin.is_equal_approx(wide._map(untouched)) and map._pinned_site==id,
			"named saved pin moves to the actual lift: %d"%id)
		map.restore_pin({"map":legacy,"site":-1,"waypoint":&""})
		expect(map.navigation_pin.is_equal_approx(legacy),"freeform geographic pins never move: %d"%id)
	expect(moved==World.FORT_IDS.size()-1 and wide.site_map(0)==web.site_map(0),"all nonstarter forts stretch; Hollow stays local")
	var southwest := wide.site_map(2)
	var southeast := wide.site_map(8)
	var northwest := wide.site_map(31)
	var northeast := wide.site_map(19)
	expect(southwest.x<-6500 and southwest.y<-2700 and southeast.x>6500 and southeast.y<-2700
		and northwest.x<-6500 and northwest.y>12000 and northeast.x>6500 and northeast.y>12000,
		"the original four corners extend outward without swapping identities")
	expect(is_zero_approx(wide.site_map(22).x),"Ash-Moon stays on the Meridian meridian")
	var demo := World.GHOSTLIGHT_SITE
	var lift := wide.command_lift_position(demo)
	var room := wide.command_lift_target(lift)
	expect(room.is_finite() and wide._commander_site==demo and wide.command_arena_active(),
		"actual isolated Ghostlight encounter starts at its moved lift")
	if wide.command_arena_active():
		var boss: Node = wide._commander
		expect(is_instance_valid(boss) and boss.get_meta(&"encounter_id","")=="%d:0"%(World.COMMANDER_ID+demo),
			"same saved boss key used at moved fort")
		if is_instance_valid(boss):
			var rewards: Array = []
			wide.commander_down.connect(func(_title: String,reward: StringName): rewards.append(reward))
			boss.defeated.emit()
			expect(rewards==[&"motorcycle"] and not wide.commander_pending(demo),"Ghostlight still grants motorcycle under original key")
			map.restore_pin({"map":World.command_lift_map(demo),"site":demo,"waypoint":&""})
			expect(map.navigation_pin==wide.site_map(demo),"completed old lift pin becomes active fort center")
		wide.close_command_arena()
	map.free()
	web.free()
	await _walk_twin_vesicles_ramp(wide)
	wide.free()
	if failures==0:
		print("CRACKSHOT WINDOWS OUTPOST RELAYOUT PASS: separated physical forts, Web legacy layout, boss/reward identity and safe old checkpoints")
	quit(int(failures>0))

func _walk_twin_vesicles_ramp(world: World) -> void:
	for key: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"jump",&"dash"]:
		if not InputMap.has_action(key):
			InputMap.add_action(key)
	var site := 34
	var map_at := world.site_map(site)
	var origin := world._world(map_at,world.height_at(map_at))
	var cell := world._cell(map_at)
	for offset: Vector2i in [Vector2i.ZERO,Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
		world._ensure_chunk(cell+offset)
	var walker := Player.new()
	root.add_child(walker)
	for frame in 4:
		await physics_frame
	var state := world.get_world_3d().direct_space_state
	var seam := origin+Vector3(5.0,0.0,-29.1)
	var height_witness: Array[float] = []
	for dz: float in [-.09,.09]:
		var witness := seam + Vector3.BACK*dz
		var hit := state.intersect_ray(PhysicsRayQueryParameters3D.create(witness+Vector3.UP*20.0,witness-Vector3.UP*15.0,1,[walker.get_rid()]))
		expect(not hit.is_empty() and hit.collider.name==&"FrontierCollision","Twin Vesicles crossing has actual solid support at both sides of the seam")
		if not hit.is_empty():
			height_witness.append(hit.position.y)
	var lip := absf(height_witness[1]-height_witness[0]) if height_witness.size()==2 else INF
	expect(lip<.065,"Twin Vesicles ramp and reclamation deck have a flush colliding join (%.3f m)"%lip)
	print("TWIN VESICLES RAMP WITNESS: %.3f m lip"%lip)
	for outwards in [true,false]:
		var start := origin+Vector3(5.0,0.0,-9.3 if outwards else -31.0)
		var hit := state.intersect_ray(PhysicsRayQueryParameters3D.create(start+Vector3.UP*20.0,start-Vector3.UP*15.0,1,[walker.get_rid()]))
		if hit.is_empty():
			expect(false,"real Twin Vesicles route has a solid walking start")
			continue
		walker.reset_player(hit.position+Vector3.UP*.04)
		walker.rotation.y = 0.0 if outwards else PI
		for frame in 12:
			await physics_frame
		Input.action_press(&"move_forward")
		var reached := false
		for frame in 360:
			await physics_frame
			var z := walker.global_position.z-origin.z
			if (outwards and z<=-31.0) or (not outwards and z>=-9.3):
				reached = true
				break
		Input.action_release(&"move_forward")
		expect(reached and walker.is_on_floor(),
			"Twin Vesicles ramp plays through without jumping or climbing (%s; local z %.2f)"%["out" if outwards else "back",walker.global_position.z-origin.z])
	walker.free()
