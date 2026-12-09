extends SceneTree

const Mobile := preload("res://scripts/mobile_touch.gd")
const Workshop := preload("res://scripts/surface_workshop.gd")
const Game = preload("res://main.tscn")
const Catalog = preload("res://scripts/surface_catalog.gd")
const Save = preload("res://scripts/campaign_save.gd")
const SignFit = preload("res://scripts/physical_sign_fit.gd")
const State := "user://qa_surface_workshop_entry.cfg"

func _initialize() -> void:
	call_deferred("_run")

func _press(code: Key) -> void:
	var input := InputEventKey.new()
	input.keycode = code
	input.physical_keycode = code
	input.pressed = true
	root.push_input(input)
	input = input.duplicate()
	input.pressed = false
	root.push_input(input)

func _fitted_exit_sign(room: Workshop) -> bool:
	var header := room.get_node("ReturnPortalHeader") as MeshInstance3D
	var backing := room.get_node_or_null("MuseumExitWayfindingBack") as MeshInstance3D
	var label := room.get_node("MuseumExitWayfinding") as Label3D
	var size := SignFit.dimensions(label)
	var lintel: AABB = header.transform * header.get_aabb()
	print("WORKSHOP EXIT caption y=%.3f..%.3f; lintel y=%.3f..%.3f" % [
		label.position.y-size.y*.5,label.position.y+size.y*.5,lintel.position.y,lintel.end.y])
	if backing==null:
		printerr("WORKSHOP EXIT FAIL: return instructions have no physical backing")
		return false
	var plate: AABB = backing.transform * backing.get_aabb()
	var safe := Rect2(Vector2(plate.position.x+.02,plate.position.y+.02),Vector2(plate.size.x-.04,plate.size.y-.04))
	var glyphs := Rect2(Vector2(label.position.x,label.position.y)-size*.5,size)
	var front := (label.position-backing.position).dot(label.basis.z)
	if not (safe.encloses(glyphs) and plate.intersects(lintel) and plate.position.y>=lintel.position.y
		and front>plate.size.z*.5 and not label.no_depth_test and not label.double_sided):
		printerr("WORKSHOP EXIT FAIL: return caption or backing does not fit the door lintel")
		return false
	return true

func _check_return_frame(room: Node3D, walker: CharacterBody3D, lift: Node3D) -> bool:
	if not is_instance_valid(lift) or not room.is_ancestor_of(lift) or not lift.doors_fully_open():
		printerr("WORKSHOP RETURN CONTACT FAIL: the actual lower lift must be open inside the gallery")
		return false
	var spaces := room.get_world_3d().direct_space_state
	var ok := true
	for offset: float in [-.49,0.0,.49]:
		var approach: Vector3 = lift.exit_point()+lift.global_basis.x*offset
		var target: Vector3 = lift.board_point()+lift.global_basis.x*offset
		var pose := Transform3D(walker.global_basis,approach)
		if walker.test_move(pose,target-approach,null,.002):
			printerr("WORKSHOP RETURN CONTACT FAIL: the open lift doorway obstructs a player capsule")
			ok = false
		pose.origin = target
		if walker.test_move(pose,approach-target,null,.002):
			printerr("WORKSHOP RETURN CONTACT FAIL: a player cannot leave the open lift")
			ok = false
	for side: float in [-1.0,1.0]:
		var from := lift.to_global(Vector3(0,1.2,0))
		var to := lift.to_global(Vector3(side*2.3,1.2,0))
		var hit := spaces.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1,[walker.get_rid()]))
		if hit.is_empty() or not lift.is_ancestor_of(hit.collider):
			printerr("WORKSHOP RETURN CONTACT FAIL: the enclosed cabin side is not solid")
			ok = false
	return ok


func _wait_workshop_transfer(game: Node3D, touch: bool=false) -> void:
	var ride_started := Time.get_ticks_usec()
	var ride_frames := 0
	var origin: Node3D = game._workshop_ride_station
	var initial: Vector3 = origin.to_local(game.player.global_position)
	var yaw: float = game.player.rotation.y
	var pitch: float = game.player._pitch
	var start_ammo: Array = game.arsenal.magazines.duplicate()
	var limit := 18
	if touch:
		var pad = game.touch_controls
		assert(pad._elevator and pad._gameplay and not pad._region_allowed(&"pause") and not pad._region_allowed(&"fire"))
		var stick: Vector2 = pad._stick_center+Vector2(pad._stick_radius*.83,0)
		var look: Vector2 = pad._surface.size*Vector2(.72,.38)
		assert(pad.button_touch(31,stick,true) and pad.button_touch(32,look,true))
		assert(pad._stick_id==31 and pad._look_id==32,"touch stick and free-look both receive the fingers")
		assert(pad.drag_touch(32,look+Vector2(68,-38),Vector2(68,-38)))
	else:
		var motion := InputEventMouseMotion.new()
		motion.screen_relative = Vector2(68,-38)
		root.push_input(motion,true)
		Input.action_press(&"move_right")
		_press(KEY_ESCAPE)
	assert(absf(angle_difference(yaw,game.player.rotation.y))>.04 and absf(game.player._pitch-pitch)>.025,
		"desktop mouse or mobile look updates the in-cabin camera")
	Input.action_press(&"jump")
	Input.action_press(&"dash")
	Input.action_press(&"fire")
	var station_id := origin.get_instance_id()
	var witness := initial
	var witness_view := Vector2.ZERO
	var crossed := false
	for _frame in 240:
		if not game._workshop_transit:
			break
		assert(game.player.active and game.player.lift_passenger and not game.arsenal.active,
			"look and walking stay active but combat and ordinary traversal do not")
		var current: Node3D = game._workshop_ride_station
		var feet: Vector3 = current.to_local(game.player.global_position)
		var view := Vector2(angle_difference(current.global_rotation.y,game.player.rotation.y),game.player._pitch)
		assert(absf(feet.x)<=1.265 and absf(feet.z)<=1.245 and absf(feet.y-.035)<.005,
			"the capsule stays on the enclosed floor even while the leaves move")
		if current.get_instance_id()!=station_id:
			assert(feet.distance_to(witness)<.12 and absf(angle_difference(witness_view.x,view.x))<.01
				and absf(witness_view.y-view.y)<.01,"the closed handoff preserves the local floor and look")
			crossed = true
		if ride_frames==limit:
			assert(feet.distance_to(initial)>.25,"ordinary directional or touch input walks inside the cabin")
			if touch:
				game.touch_controls.button_touch(31,Vector2.ZERO,false)
				game.touch_controls.button_touch(32,Vector2.ZERO,false)
			else:
				Input.action_release(&"move_right")
		station_id = current.get_instance_id()
		witness = feet
		witness_view = view
		await physics_frame
		ride_frames += 1
	Input.action_release(&"move_right")
	Input.action_release(&"jump")
	Input.action_release(&"dash")
	Input.action_release(&"fire")
	var wall_seconds := (Time.get_ticks_usec()-ride_started)/1000000.0
	assert(ride_frames >= 3*Engine.physics_ticks_per_second or wall_seconds >= 3.0,
		"workshop elevator takes at least three seconds, including actual loading time")
	assert(crossed and not game._workshop_transit and not game.player.lift_passenger
		and start_ammo==game.arsenal.magazines,"sealed handoff preserves controls, elapsed time and ammunition")
	print("WORKSHOP ELEVATOR TIMING: %d physics ticks, %.3f wall seconds" % [ride_frames,wall_seconds])


func _run() -> void:
	assert(Save.clear([State,State+".rewards"]))
	var game: Node3D = Game.instantiate()
	game.campaign_save_path=State
	game.reward_save_path=State+".rewards"
	root.add_child(game)
	await process_frame
	assert(not game.started and not game.playing)
	var starting_feet: Vector3=game.player.global_position
	var age: int=game._surface_age.checkpoint()
	for channel: String in ["albedo","orm","normal","emission"]:
		var atlas: Texture2D=load(Catalog.ATLAS_PATH+"atlas_"+channel+".png")
		assert(atlas.get_size()==Vector2(1024,1280) and atlas.get_image().has_mipmaps())
	assert(game.get_node_or_null("CanvasLayer")!=null or is_instance_valid(game._workshop_button))
	game._workshop_button.pressed.emit()
	await _wait_workshop_transfer(game)
	await process_frame
	assert(game._surface_workshop.contains_position(game.player.global_position))
	await physics_frame
	assert(game.playing and not game.arsenal.active and not game.arena.is_physics_processing())
	game._apply_capture_state(1.0,true)
	game._tick_surface_workshop()
	assert(not game._surface_workshop.is_carrying_specimen())
	assert(game.arsenal.workshop_observer and not game.arsenal._view.visible and is_instance_valid(game._workshop_optics_model))
	assert(game._workshop_optics_model.visible)
	_check_utility_exhibit(game)
	if not _check_fitted_utility_collision(game):
		quit(1)
		return
	game._toggle_binoculars()
	game._tick_surface_workshop()
	assert(game._binoculars_active and not game._workshop_optics_model.visible and not game.arsenal._view.visible)
	game._toggle_binoculars()
	game._tick_surface_workshop()
	assert(game._workshop_optics_model.visible and not game.arsenal._view.visible)
	var shared: Node3D = game._surface_workshop
	var room: Workshop = shared.materials_gallery
	if not _fitted_exit_sign(room) or not _check_return_frame(shared,game.player,game._workshop_lower_lift):
		quit(1)
		return
	game.player.relocate_player(room.entry_position())
	game._tick_surface_workshop()
	var bounds := room.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.6
	capsule.radius = .31
	for bank in Workshop.ROW_COUNTS.size():
		var landing := room.bank_landing(bank)
		var ray := PhysicsRayQueryParameters3D.create(landing+Vector3.UP*.32,landing-Vector3.UP*.38,1,[game.player.get_rid()])
		var ground := bounds.intersect_ray(ray)
		assert(room.contains_position(landing) and room.bank_at(landing)==bank and room.surface_id_at(landing)<0)
		assert(ground.get("collider")==room.get_node("DeckBody"),"quick jumps terminate over the physical walking aisle, not a sample or wall")
		var probe := PhysicsShapeQueryParameters3D.new()
		probe.shape = capsule
		probe.collision_mask = 1
		probe.exclude = [game.player.get_rid()]
		probe.transform = Transform3D(Basis.IDENTITY,landing+Vector3.UP*.8)
		assert(bounds.intersect_shape(probe).is_empty(),"all banks have safe standing clearance")
	game._apply_capture_state(1.0,true)
	var before: Vector3 = game.player.global_position
	_press(KEY_M)
	assert(game._workshop_directory_open() and not game.player.active and not game.atlas.visible)
	await process_frame
	_press(KEY_ESCAPE)
	assert(game.playing and game._materials_workshop() and not game._workshop_directory_open())
	assert(game.player.global_position.distance_to(before)<.2)
	_press(KEY_M)
	_press(KEY_7)
	assert(not game._workshop_directory_open() and game.player.active)
	assert(game.player.global_position.distance_to(room.bank_landing(6))<.02 and before.distance_to(game.player.global_position)>46.)
	for i in 10:
		await physics_frame
	assert(game.player.is_on_floor() and room.bank_at(game.player.global_position)==6)
	# Real showroom fixtures, not stand-in bodies; the showroom deliberately
	# disables weapon input and rendering when testing foley.
	for key in [&"copper",&"brick_fired",&"cobble_dry"]:
		var material_id := Catalog.id(key)
		var specimen_pad := room.get_node("Step%02d"%material_id) as StaticBody3D
		var specimen_wall := room.get_node("Climb%02d"%material_id) as StaticBody3D
		game.player.reset_player(specimen_pad.global_position+Vector3.UP*.13)
		for i in 15:
			await physics_frame
		var before_landing: int = game.player._landing_take
		Input.action_press(&"jump")
		for i in 2:
			await physics_frame
		Input.action_release(&"jump")
		for i in 62:
			await physics_frame
		assert(game.player._landing_take==before_landing+1 and game.player._last_landing_surface_id==material_id,str(key)+" pad jump")
		var front := specimen_wall.global_transform*Vector3(0,-Workshop.WALL_SIZE.y*.5+.045,Workshop.WALL_SIZE.z*.5+.40)
		game.player.reset_player(front)
		game.player.rotation.y = room.global_rotation.y
		for i in 18:
			await physics_frame
		var before_climb: int = game.player._climb_sound_take
		Input.action_press(&"jump")
		for i in 26:
			await physics_frame
		Input.action_release(&"jump")
		assert(not game.arsenal.active and game.player._climb_sound_take>before_climb and game.player._last_climb_surface_id==material_id,str(key)+" actual showroom wall")
	# Touch still uses the same route, without opening the world atlas.
	var pad := Mobile.new()
	game.add_child(pad)
	pad.setup(game.player,func(): game._pause(false),game._touch_map_button,game.arsenal)
	game.touch_controls = pad
	game.touch_mode = true
	game._tick_surface_workshop()
	assert(pad._regions[&"atlas"][2]=="BANKS")
	assert(pad.button_touch(8,pad._regions[&"atlas"][0],true))
	assert(game._workshop_directory_open() and not game.atlas.visible and not pad._gameplay)
	game._workshop_bank_choices[0].pressed.emit()
	assert(game.player.global_position.distance_to(room.entry_position())<.02 and not game._workshop_directory_open())
	if not _fitted_exit_sign(room) or not "ELEVATOR" in room._exit_wayfinding.text:
		quit(1)
		return
	assert(not game._save_campaign(false) and not FileAccess.file_exists(State))
	game._pause(false)
	assert(is_instance_valid(game._surface_workshop) and game.menu_card.visible)
	game.main_menu_button.pressed.emit()
	await _wait_workshop_transfer(game,true)
	assert(not game.started and not game.playing and not is_instance_valid(game._surface_workshop))
	assert(not game.arsenal.workshop_observer and not is_instance_valid(game._workshop_optics_model))
	assert(pad._regions[&"atlas"][2]=="MAP" and game._workshop_bank_choices.is_empty())
	assert(game.player.global_position.is_equal_approx(starting_feet),str(game.player.global_position))
	assert(not FileAccess.file_exists(State) and game._surface_age.checkpoint()==age)
	game.free()
	assert(Save.clear([State,State+".rewards"]))
	print("CRACKSHOT WORKSHOP ENTRY PASS: mipmapped atlases, seven safe banks, in-cabin mouse, walking and touch, closed handoff, no campaign write")
	quit(0)


func _check_utility_exhibit(game: Node3D) -> void:
	var hub: Node3D = game.arena.open_world.base._new_hub
	var exhibit := hub.get_node("StarboardPanoramicMuseum/FieldUtilityExhibit")
	var museum := exhibit.get_node("OpticsExhibit/BinocularSpecimen")
	var held := game._workshop_optics_model.get_node("BinocularSpecimen") as Node3D
	var camera: Camera3D = game.player.camera
	assert(museum.get_child_count()==14 and held.get_child_count()==museum.get_child_count(),
		"museum and held binoculars contain both complete rounded optical assemblies")
	for side: String in ["Left","Right"]:
		for part: String in ["OpticsTube","OpticsObjectiveRim","OpticsFrontGlass","OpticsEyeCup","OpticsRearGlass","OpticsGrip"]:
			var component:=museum.get_node(part+side) as MeshInstance3D
			if part in ["OpticsObjectiveRim","OpticsEyeCup"]:
				assert(component.mesh is ArrayMesh,"hollow optical housing: "+part+side)
				var aperture := INF
				for vertex:Vector3 in component.mesh.get_faces():
					aperture=minf(aperture,Vector2(vertex.x,vertex.z).length())
				var lens := museum.get_node(("OpticsFrontGlass" if part=="OpticsObjectiveRim" else "OpticsRearGlass")+side) as MeshInstance3D
				var bounds := component.transform*component.get_aabb()
				var lens_bounds := lens.transform*lens.get_aabb()
				assert(aperture>.12 and aperture<.16 and lens_bounds.position.x>bounds.position.x and lens_bounds.end.x<bounds.end.x,
					"an open housing holds its recessed lens")
			else:
				assert(component.mesh is CylinderMesh,"rounded optical component: "+part+side)
	assert(museum.has_node("OpticsBridge") and museum.has_node("OpticsFocusDial"),
		"both views retain the bridge and focus dial")
	assert(held.scale.is_equal_approx(Vector3.ONE*.19) and is_equal_approx(held.rotation.y,-PI*.5),
		"only the shared museum model's overall size and pose adapt for holding")
	for child: MeshInstance3D in museum.get_children():
		var twin := held.get_node(NodePath(child.name)) as MeshInstance3D
		assert(twin.mesh==child.mesh and twin.material_override==child.material_override
			and twin.transform.is_equal_approx(child.transform),
			"camera and museum use identical authored mesh, material and local transforms")
		assert(not camera.is_position_behind(twin.global_position),
			"held specimen components remain in front of the inspection camera")
	var bay_names:=["FlashlightExhibit","OpticsExhibit","RadioExhibit"]
	for i in bay_names.size():
		var bay:=exhibit.get_node(bay_names[i]) as Node3D
		var shelf:=exhibit.get_node("StationFurniture%d/UtilityShelf"%i) as MeshInstance3D
		var plaque:=bay.get_node("UtilityCaptionPlaque") as MeshInstance3D
		var label:=bay.get_node("UtilityCaption") as Label3D
		var bounds:=plaque.transform*plaque.get_aabb()
		var extent:=SignFit.dimensions(label)
		var plaque_on_shelf:AABB=shelf.global_transform.affine_inverse()*plaque.global_transform*plaque.get_aabb()
		var shelf_bounds:=shelf.get_aabb()
		assert(plaque_on_shelf.position.x>=shelf_bounds.position.x and plaque_on_shelf.end.x<=shelf_bounds.end.x
			and plaque_on_shelf.position.z>=shelf_bounds.position.z and plaque_on_shelf.end.z<=shelf_bounds.end.z,
			"utility caption plaque stays within its assigned physical shelf footprint")
		assert(extent.x<=1.401 and extent.y<=.221 and not label.double_sided and not label.no_depth_test
			and label.position.x<bounds.position.x and absf(label.position.y-plaque.position.y)+extent.y*.5<=bounds.size.y*.5
			and absf(label.position.z-plaque.position.z)+extent.x*.5<=bounds.size.z*.5
			and label.basis.z.dot(Vector3.LEFT)>.999,
			"utility caption fits and faces the visitor on its physical plaque")
		assert(plaque.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"caption plaque remains within cosmetic shadow budget")
	var flash := exhibit.get_node("FlashlightExhibit")
	var radio := exhibit.get_node("RadioExhibit")
	for part: String in ["FlashlightCoolingFin","FlashlightOpticCore","FlashlightLensLip",
		   "FlashlightGasket","FlashlightTailButton","FlashlightSwitchTread","FlashlightCradle"]:
		assert(flash.has_node(part),"flashlight display includes modeled detail: "+part)
	for part: String in ["RadioBackPlate","RadioFaceFastener","RadioDisplayInset","RadioLevelBar",
		   "RadioTunerTick","RadioAntennaBase","RadioAntennaTip","RadioHandleFoot"]:
		assert(radio.has_node(part),"field radio display includes modeled detail: "+part)
	for bay: Node in [flash,radio]:
		var meshes := bay.find_children("*","MeshInstance3D",true,false)
		assert(meshes.size()-1<=45,"instrument mesh budget excludes the single fitted caption plaque")
		for child: MeshInstance3D in meshes:
			if child.name in [&"PresentationPlinth",&"UtilityCaptionPlaque"]:
				continue
			var bb := child.transform*child.get_aabb()
			assert(bb.position.x>=-1.325 and bb.end.x<=1.325 and bb.position.z>=-.76 and bb.end.z<=.76,
				"the actual shape stays within the display plinth footprint")
			assert(child.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
				"small cosmetic display parts don't add shadow draws")

func _check_fitted_utility_collision(game: Node3D) -> bool:
	var display := game.arena.open_world.base.find_child("FieldUtilityExhibit",true,false) as Node3D
	if display==null:
		printerr("WORKSHOP EXHIBIT COLLISION FAIL: missing live display")
		return false
	var specimen_vertices := 0
	var bay_count := 0
	for bay: Node3D in display.find_children("*Exhibit","Node3D",false,false):
		var plinth := bay.get_node("PresentationPlinth") as MeshInstance3D
		var body := bay.get_node("PresentationPlinthBody") as StaticBody3D
		var contact := bay.get_node_or_null("FittedSpecimenContact") as StaticBody3D
		var bodies := bay.find_children("*","StaticBody3D",true,false)
		var base_shape := body.get_child(0) as CollisionShape3D
		if not (bodies.size()==2 and bodies.has(body) and bodies.has(contact)
				and body.transform.is_equal_approx(plinth.transform) and base_shape.shape is BoxShape3D
				and base_shape.shape.size.is_equal_approx((plinth.mesh as BoxMesh).size)
				and contact.transform.is_equal_approx(Transform3D.IDENTITY) and contact.get_child_count()==1):
			printerr("WORKSHOP EXHIBIT COLLISION FAIL: unmatched plinth or extra solid ",bay.name)
			return false
		var shape_node := contact.get_child(0) as CollisionShape3D
		var shell := shape_node.shape as ConcavePolygonShape3D
		if shell==null or not shape_node.transform.is_equal_approx(Transform3D.IDENTITY):
			printerr("WORKSHOP EXHIBIT COLLISION FAIL: specimen contact is not fitted ",bay.name)
			return false
		var actual := shell.get_faces()
		var offset := 0
		var from_world := bay.global_transform.affine_inverse()
		for part: MeshInstance3D in bay.find_children("*","MeshInstance3D",true,false):
			if part==plinth:
				continue
			var from_part := from_world*part.global_transform
			for vertex: Vector3 in part.mesh.get_faces():
				var point := from_part*vertex
				if offset>=actual.size() or actual[offset].distance_to(point)>.0002 or actual[offset].x< -1.40:
					printerr("WORKSHOP EXHIBIT COLLISION FAIL: extra or misplaced triangle ",part.name)
					return false
				offset+=1
		if offset==0 or offset!=actual.size():
			printerr("WORKSHOP EXHIBIT COLLISION FAIL: missing or additional triangles ",bay.name)
			return false
		specimen_vertices+=offset
		bay_count+=1
	if bay_count!=3:
		printerr("WORKSHOP EXHIBIT COLLISION FAIL: expected all three utility bays, found ",bay_count)
		return false
	print("WORKSHOP EXHIBIT CONTACT: ",specimen_vertices," exact vertices within ",bay_count," display bays and clear of the walkway")
	return true
