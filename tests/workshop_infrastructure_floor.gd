extends SceneTree
const Room := preload("res://scripts/workshop_model_room.gd")
const Upper := preload("res://scripts/workshop_infrastructure_floor.gd")
const Player := preload("res://scripts/player.gd")
const Game := preload("res://main.tscn")

var _errors := 0

func _initialize() -> void:
	call_deferred(&"_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		_errors += 1
		printerr("WORKSHOP INFRASTRUCTURE FAIL: ",label)

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _run() -> void:
	for action: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"dash",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var room := Room.new()
	root.add_child(room)
	for label_name: String in ["CentralUpperGuide","FarUpperGuide","UpperDescentGuide"]:
		var label := room.get_node(label_name) as Label3D
		var area: Vector2 = label.get_meta(&"sign_safe_area")
		var extent: Vector2 = Upper.SignFit.dimensions(label)
		_check(extent.x<=area.x+.001 and extent.y<=area.y+.001,"ladder direction sign fits: "+label_name)
	_check(is_equal_approx(Upper.HEIGHT,Room.ROOF+.30) and is_equal_approx(Upper.CEILING-Upper.HEIGHT,6.3) and is_equal_approx(Room.ROOF,6.3),"both floors have matching 6.3 m extra headroom")
	_check_lens_seats(room)
	var marker := room.get_node("CentralInfrastructureLadder") as Marker3D
	var far_marker := room.get_node("InfrastructureLadder") as Marker3D
	_check(marker.position.z<10.0 and far_marker.position.z>marker.position.z+20.0,
		"central access is close to the rotunda and the far ladder remains available")
	var actor := Player.new()
	actor.position = marker.global_position+Vector3(0,.04,.74)
	root.add_child(actor)
	await _ticks(10)
	var count := 0
	for id in room._positions.size():
		if int(room._factory.catalog[id].group)!=Room.INFRASTRUCTURE:
			continue
		count+=1
		var stand := room.inspect_position(id)
		var below := stand-Vector3.UP*Upper.HEIGHT
		room.update_case(below)
		_check(room._active_id!=id and not room._payloads.has(id),"lower level does not select the overhead specimen")
		room.update_case(stand)
		_check(room.contains_position(stand) and room._active_id==id and room._payloads.has(id),
			"on the upper deck the real specimen can be inspected")
	_check(count==52,"all 52 infrastructure specimens are on the upper deck")
	var space := room.get_world_3d().direct_space_state
	# Independently check the physical roof collision on both levels.
	# Sample the clear central landing, away from plinths and shafts.
	for level: int in [0,1]:
		var floor_y := Upper.HEIGHT if level==1 else 0.0
		var sample := room.to_global(Vector3(0,floor_y,Room.HALF_WIDTH+.65))
		var roof_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(sample+Vector3.UP*.15,sample+Vector3.UP*7.0,1,[actor.get_rid()]))
		_check(not roof_hit.is_empty() and absf(roof_hit.position.y-sample.y-6.3)<.005,"physical ceiling preserves 6.3 m headroom on floor %d"%level)
	var at := marker.global_position+Vector3(0,Upper.HEIGHT,-1.74)
	var deck_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.24,at-Vector3.UP*.24,1))
	_check(deck_hit.get("collider")!=null and deck_hit.collider.name==&"CentralAccessDeckBody" and absf(deck_hit.position.y-at.y)<.015,
		"upper deck is solid at the authored dismount height")
	var shaft := marker.global_position+Vector3.UP*Upper.HEIGHT
	var shaft_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(shaft+Vector3.UP*.24,shaft-Vector3.UP*.24,1))
	_check(shaft_hit.is_empty(),"climbing shaft is open through the deck")
	var far_shaft := far_marker.global_position+Vector3.UP*Upper.HEIGHT
	_check(space.intersect_ray(PhysicsRayQueryParameters3D.create(far_shaft+Vector3.UP*.24,far_shaft-Vector3.UP*.24,1)).is_empty(),"original far shaft stays open")
	var path_sample := marker.global_position+Vector3(2.0,Upper.HEIGHT,Upper.SHAFT_LENGTH*.5)
	var side_deck := space.intersect_ray(PhysicsRayQueryParameters3D.create(path_sample+Vector3.UP*.24,path_sample-Vector3.UP*.24,1))
	_check(not side_deck.is_empty() and absf(side_deck.position.y-path_sample.y)<.015,"upper aisle remains continuous beside the central shaft")
	var saw_climb := false
	var saw_exit := false
	Input.action_press(&"move_forward")
	for i in 200:
		await physics_frame
		saw_climb = saw_climb or actor.is_ladder_climbing
		saw_exit = saw_exit or actor.is_relay_ladder_exiting()
		if saw_exit and not actor.is_ladder_climbing and actor.is_on_floor() and absf(actor.global_position.y-at.y)<.07:
			break
	Input.action_release(&"move_forward")
	_check(saw_climb and saw_exit and actor.is_on_floor() and absf(actor.global_position.y-at.y)<.07,
		"normal player input mounts, ascends and walks off onto solid upper deck: %s (%s %s %s)"%[actor.global_position-marker.global_position,saw_climb,saw_exit,actor.is_on_floor()])
	await _ticks(28)
	actor.relocate_player(at+Vector3.UP*.01)
	actor.rotation.y=0
	await _ticks(7)
	var saw_descend := false
	Input.action_press(&"move_back")
	for i in 165:
		await physics_frame
		saw_descend = saw_descend or (actor.is_ladder_climbing and actor.ladder_climb_axis<-.5)
		if saw_descend and not actor.is_ladder_climbing and actor.is_on_floor():
			break
	Input.action_release(&"move_back")
	_check(saw_descend and actor.is_on_floor() and absf(actor.global_position.y-marker.global_position.y)<.05,
		"normal back input descends and steps off on the ground floor")
	_check(room._payloads.size()<=Room.MAX_VISIBLE and room.find_children("InfrastructureLight*","OmniLight3D",false,false).size()>=3 and
		room.get_node_or_null("InfrastructureApproachLight") is OmniLight3D,
		"upper floor retains capped specimen factories and bounded lighting")
	await _walk_lower_guide_lines(room,actor,marker)
	actor.free()
	room.free()
	await _return_from_upper_deck()
	if _errors==0:
		print("CRACKSHOT WORKSHOP INFRASTRUCTURE FLOOR PASS")
	quit(int(_errors>0))

func _walk_lower_guide_lines(room: Room,actor: Player,marker: Marker3D) -> void:
	for wing in [Room.SOUTH,Room.WEST]:
		var lines := room.find_children("WalkwayInlay%d*"%wing,"MeshInstance3D",false,false)
		_check(lines.size()==2,"wing %d has two actual floor guides"%wing)
		var axis: Vector3 = Room.AXES[wing]
		var front := Room.HALF_WIDTH+.28
		var rear := marker.position.z+4.9 if wing==Room.SOUTH else room._wing_depths[wing]-4.1
		for line: MeshInstance3D in lines:
			var offset := line.position-axis*line.position.dot(axis)
			offset.y = 0.0
			for toward_rotunda in [true,false]:
				var start := axis*(rear if toward_rotunda else front)+offset+Vector3.UP*.04
				var aim := -axis if toward_rotunda else axis
				actor.relocate_player(room.to_global(start))
				actor.rotation.y = atan2(-aim.x,-aim.z)
				await _ticks(15)
				var destination := front if toward_rotunda else rear
				var rode_ladder := false
				Input.action_press(&"move_forward")
				for tick in 620:
					await physics_frame
					rode_ladder = rode_ladder or actor.is_ladder_climbing
					var along := room.to_local(actor.global_position).dot(axis)
					if rode_ladder or (along<=destination if toward_rotunda else along>=destination):
						break
				Input.action_release(&"move_forward")
				var at := room.to_local(actor.global_position)
				var along := at.dot(axis)
				var transverse := at-axis*along
				transverse.y = 0.0
				_check(not rode_ladder and actor.is_on_floor() and absf(at.y)<.085 and transverse.distance_to(offset)<.16
					and (along<=destination if toward_rotunda else along>=destination),
					"painted guide %s stays walkable %s without catching a case or auto-mounting (%s)"%
					[line.name,"toward rotunda" if toward_rotunda else "toward exhibits",at])


func _check_lens_seats(room: Node3D) -> void:
	var roof := room.get_node("InfrastructureRoof") as MeshInstance3D
	var fixtures := room.find_children("InfrastructureFixture*", "MeshInstance3D", false, false)
	var row := room.get_node_or_null("UpperCeilingLensSeats") as MeshInstance3D
	_check(row != null and fixtures.size() >= 3, "upper ceiling lenses have a physical mounting row")
	if row == null:
		return
	_check(row.mesh.get_surface_count() == 1, "all lens seats share one rendered surface")
	_check(room.find_children("UpperCeilingLensSeat*","CollisionObject3D",false,false).is_empty(), "mounts do not add collision")
	var roof_bounds := roof.transform * roof.get_aabb()
	var vertices: PackedVector3Array = row.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = row.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var paired := 0
	var total := 0
	for node: Node in fixtures:
		var lens := node as MeshInstance3D
		var bounds := lens.transform * lens.get_aabb()
		var seat := AABB()
		var count := 0
		for index in indices:
			var point := row.transform * vertices[index]
			if absf(point.z-bounds.get_center().z) > .12:
				continue
			seat = seat.expand(point) if count > 0 else AABB(point,Vector3.ZERO)
			count += 1
		if count == 36 and seat.intersects(bounds) and seat.intersects(roof_bounds) \
				and seat.position.y > bounds.position.y and seat.position.x <= bounds.position.x \
				and seat.end.x >= bounds.end.x:
			paired += 1
		total += count
	_check(paired == fixtures.size() and total == indices.size(), "every lens has one fully indexed box seated against the actual roof")
	print("WORKSHOP CEILING LENS SEATS: %d mounted fixtures" % paired)

func _return_from_upper_deck() -> void:
	var game = Game.instantiate()
	var save_path := "user://upper-workshop-%d.cfg" % OS.get_process_id()
	game.campaign_save_path = save_path
	game.reward_save_path = save_path+".rewards"
	root.add_child(game)
	await process_frame
	var origin: Vector3 = game.player.global_position
	var view: Vector3 = game.player.rotation
	game._enter_surface_workshop(true)
	game._apply_capture_state(1.0,true)
	await process_frame
	var room = game._surface_workshop
	var upper := room.get_node("InfrastructureLadder") as Marker3D
	game.player.relocate_player(upper.global_position+Vector3(0,Upper.HEIGHT+.02,-1.74))
	await _ticks(5)
	_check(game.player.is_on_floor() and room.contains_position(game.player.global_position),
		"campaign player can stand on the Workshop deck")
	game._pause(false)
	assert(is_instance_valid(game._surface_workshop) and game.menu_card.visible)
	game.main_menu_button.pressed.emit()
	await process_frame
	_check(not is_instance_valid(game._surface_workshop) and game.player.global_position.is_equal_approx(origin)
		and game.player.rotation.is_equal_approx(view) and not FileAccess.file_exists(save_path),
		"return from the upper deck restores the campaign pose without a save")
	game.free()
