extends SceneTree
const Game := preload("res://main.tscn")
const Save := preload("res://scripts/campaign_save.gd")
const Quarters := preload("res://scripts/meridian_quarters.gd")
const Museum := preload("res://scripts/meridian_museum.gd")
const ModelRoom := preload("res://scripts/workshop_model_room.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const SURFACES := preload("res://scripts/surface_catalog.gd")
const LINKS := preload("res://scripts/meridian_layout_links.gd")
const State := "user://qa_meridian_museum_walkthrough.cfg"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, claim: String) -> void:
	if not ok:
		failures+=1
		printerr("MUSEUM WALKTHROUGH FAIL: ",claim)

func _walk_into_lift(game: Node3D, lift: Node3D) -> bool:
	game.player.relocate_player(lift.exit_point())
	game.player.rotation.y = lift.global_rotation.y
	game.player._reset_view_samples()
	game.player.active = true
	Input.action_press(&"move_forward")
	for _i in 100:
		await physics_frame
		if lift.to_local(game.player.global_position).z < .70:
			Input.action_release(&"move_forward")
			# The opening panels become passable before the station accepts
			# Interact. Wait for the same fully-open state a player sees.
			for _door_frame in 60:
				if lift.doors_fully_open():
					return true
				await physics_frame
			return false
	Input.action_release(&"move_forward")
	return false


func _press_lift_interact() -> void:
	var action := InputEventAction.new()
	action.action = &"dispatch_relay"
	action.pressed = true
	root.push_input(action)
	action = action.duplicate()
	action.pressed = false
	root.push_input(action)


func _walk_workshop_link(game: Node3D, room: Node3D, toward_materials: bool) -> bool:
	var east: float = room._wing_depths[room.EAST]
	var far_edge: float = east+room.LINK_LENGTH
	var x: float = east-2.4 if toward_materials else far_edge+2.4
	game.player.relocate_player(room.to_global(Vector3(x,.09,0)))
	game.player.rotation.y = -PI*.5 if toward_materials else PI*.5
	game.player._reset_view_samples()
	var saw_link := false
	Input.action_press(&"move_forward")
	for _frame in 230:
		await physics_frame
		var feet: Vector3 = room.to_local(game.player.global_position)
		if feet.y<-.15 or absf(feet.z)>.6:
			break
		if not saw_link and feet.x>east+1.0 and feet.x<far_edge-1.0:
			saw_link = true
			game._tick_surface_workshop()
			check(room.gallery_link_at(game.player.global_position)
				and game.navigation_title.text=="SURFACE WORKSHOP / GALLERY LINK"
				and "RETURN ELEVATOR" in game.navigation_hint.text and "SURFACE BANKS" in game.navigation_hint.text,
				"enclosed link identifies both destinations from the actual walking route")
		if (toward_materials and feet.x>far_edge+.8) or (not toward_materials and feet.x<east-.8):
			Input.action_release(&"move_forward")
			game._tick_surface_workshop()
			var expected := "SURFACE WORKSHOP / MATERIALS" if toward_materials else "SURFACE WORKSHOP / MODELS"
			return saw_link and not room.gallery_link_at(game.player.global_position) \
				and game.navigation_title.text==expected and room.contains_position(game.player.global_position) \
				and game._materials_workshop()==toward_materials
	Input.action_release(&"move_forward")
	return false


# Exercise regular movement and an actual viewport MouseMotion event
# while the player is enclosed, not just after the destination reopens.
func _exercise_lift_controls(game: Node3D, direction: int) -> bool:
	var actor: Node3D = game.player
	var cabin: Node3D
	for _frame in 100:
		if not game._workshop_transit:
			return false
		var candidate: Node3D = game._workshop_lower_lift if is_instance_valid(game._surface_workshop) else game._workshop_top_lift
		if is_instance_valid(candidate) and candidate.doors_fully_closed() and actor.active:
			cabin = candidate
			break
		await physics_frame
	if not is_instance_valid(cabin):
		return false
	var initial: Vector3 = cabin.to_local(actor.global_position)
	var yaw: float = actor.rotation.y
	var pitch: float = actor._pitch
	var look := InputEventMouseMotion.new()
	look.relative = Vector2(58,-27)
	look.screen_relative = look.relative
	root.push_input(look)
	Input.action_press(&"move_right")
	for _frame in 12:
		await physics_frame
	Input.action_release(&"move_right")
	var current: Node3D = game._workshop_lower_lift if is_instance_valid(game._surface_workshop) else game._workshop_top_lift
	if not is_instance_valid(current):
		return false
	var feet: Vector3 = current.to_local(actor.global_position)
	return game._workshop_transit and current.doors_fully_closed() \
		and current._travel_direction==direction and current._travel_guides.visible and absf(feet.x)<1.8 \
		and feet.z>-1.69 and feet.z<1.73 and Vector2(feet.x-initial.x,feet.z-initial.z).length()>.12 \
		and absf(angle_difference(yaw,actor.rotation.y))>.05 and absf(pitch-actor._pitch)>.02


func _wait_for_lift(game: Node3D, underground: bool) -> bool:
	for _i in 240:
		if not game._workshop_transit:
			return is_instance_valid(game._surface_workshop)==underground
		await physics_frame
	return false


func _run() -> void:
	Save.clear([State,State+".rewards"])
	var game: Node3D = Game.instantiate()
	game.campaign_save_path = State
	game.reward_save_path = State+".rewards"
	root.add_child(game)
	await process_frame
	var rooms: Node3D = game._crew_quarters()
	# The two old walk-through alcoves are replaced by one fully covered
	# Workshop elevator; leave the unrelated atrium furniture untouched.
	for fixture: String in ["CrewBunk","MeridianJukebox","AtriumWallMirrors"]:
		check(rooms.has_node(fixture),"legacy furnishing remains present: "+fixture)
	var top_station: Node3D = game._workshop_top_lift
	check(is_instance_valid(top_station),"Meridian has a single Workshop lift")
	check(not rooms.has_node("MaterialMuseumEntrance") and not rooms.has_node("ModelMuseumEntrance"),
		"old teleport alcoves are no longer public routes")
	# Two archived reports explicitly requested removing these display captions.
	for title: String in ["MotorcycleBerth","GearDisplay"]:
		var display := rooms.get_node_or_null(title)
		check(display!=null and display.find_children("*","Label3D",true,false).is_empty(),"display remains text-free: "+title)
	game._start(false)
	game._apply_capture_state(1.,true)
	var hub:Node3D=rooms.get_parent()._new_hub
	for keel: String in ["PortKeel","StarboardKeel"]:
		var deck := hub.get_node(keel+"/FlightDeck") as MeshInstance3D
		var normals: PackedVector3Array = deck.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		for normal: Vector3 in normals:
			check(normal.y>.99,"both mirrored flight decks face the sky")
		var plate := hub.get_node(keel+"/ChamferedPlating") as MeshInstance3D
		var vertices: PackedVector3Array = plate.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var skin_normals: PackedVector3Array = plate.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		var center := Vector3(-91 if keel=="PortKeel" else 91,0,0)
		for i in range(0,vertices.size(),3):
			var radial := (vertices[i]+vertices[i+1]+vertices[i+2])/3.0-center
			radial.y=0
			check(skin_normals[i].dot(radial)>0.0,"mirrored carrier plating faces outward")
	var arrival:=hub.get_node("StarboardArrival")
	var jambs:=arrival.find_children("RecessedPortalJamb*","MeshInstance3D",false,false)
	check(jambs.size()==2,"two slim jambs frame the entry")
	for node in jambs:
		var jamb:=node as MeshInstance3D
		var arch_size:Vector3=jamb.mesh.get_aabb().size
		check(arch_size.x<1.0 and arch_size.z<1.0,"no full-height wall extends back into the atrium")
	var panes:=arrival.find_children("HubGlazedWing*","MeshInstance3D",false,false)
	var sills:=arrival.find_children("HubLowerGlazingSill*","MeshInstance3D",false,false)
	var shoulders:=arrival.find_children("BowShoulder*","MeshInstance3D",false,false)
	check(panes.size()==2 and sills.size()==2 and shoulders.size()==2,"both glazing wings retain glass, sill and upper trim")
	for i in mini(panes.size(),mini(sills.size(),shoulders.size())):
		var pane:=panes[i] as MeshInstance3D
		var sill:=sills[i] as MeshInstance3D
		var shoulder:=shoulders[i] as MeshInstance3D
		var plan_offset:=pane.position-shoulder.position
		plan_offset.y=0.0
		check(absf(plan_offset.dot(pane.basis.x))<.001 and pane.basis.z.dot(shoulder.basis.y)>.999,"the pane is centered and parallel to the upper trim")
		check(Vector2(pane.position.x,pane.position.z).is_equal_approx(Vector2(sill.position.x,sill.position.z)) and pane.basis.is_equal_approx(sill.basis),"window and sill align with the same slanted rail")
	check(not arrival.has_node("StarboardViewingBench"),"only the marked starboard bench is removed")
	for title: String in ["PortViewingBench"]:
		var bench := arrival.get_node_or_null(title) as Node3D
		check(bench!=null,"the opposite glazing bay retains its fitted viewing seat")
		if bench==null:
			continue
		var pieces := bench.find_children("*","MeshInstance3D",false,false)
		var bodies := bench.find_children("*","StaticBody3D",false,false)
		check(pieces.size()==7 and bodies.size()==7,"all seven bench pieces, including the exposed feet and back trim, are solid")
		for piece in pieces:
			var part := piece as MeshInstance3D
			var bounds: AABB = part.transform*part.mesh.get_aabb()
			check(bounds.position.y>=11.0-.002 and bounds.end.y<12.3,"low furniture seats on deck and preserves the window view")
			check(bounds.end.x<83.0 or bounds.position.x>99.0,"furniture stays outside the central arrival aisle")
			check(bounds.position.x>66.0 and bounds.end.x<116.0 and bounds.position.z>53.0 and bounds.end.z<78.0,"furniture stays within the covered full-width deck")
		for body in bodies:
			var solid := body as StaticBody3D
			var exact := false
			for piece in pieces:
				var part := piece as MeshInstance3D
				var hit := solid.get_child(0) as CollisionShape3D
				if part.transform.is_equal_approx(solid.transform) and (hit.shape as BoxShape3D).size.is_equal_approx((part.mesh as BoxMesh).size):
					exact=true
			check(exact,"bench collision matches its visible piece")
		for piece in pieces:
			var part := piece as MeshInstance3D
			var matches := 0
			for body in bodies:
				var solid := body as StaticBody3D
				var hit := solid.get_child(0) as CollisionShape3D
				if part.transform.is_equal_approx(solid.transform) and (hit.shape as BoxShape3D).size.is_equal_approx((part.mesh as BoxMesh).size):
					matches+=1
			check(matches==1,"each visible bench piece has exactly one matching solid: "+String(part.name))
	# Recreate the marked camera lines in the actual world. After removal
	# they reach the visible deck, not an invisible old furniture collider.
	var player: CharacterBody3D = game.player
	var fixture_space := hub.get_world_3d().direct_space_state
	var missing_gallery_floor := 0
	for z in range(-81,36):
		for x in range(73,110):
			var floor_at := Vector3(x,11.0,z)
			var sample := PhysicsRayQueryParameters3D.create(hub.to_global(floor_at+Vector3.UP*.1),
				hub.to_global(floor_at-Vector3.UP*.15),1,[player.get_rid()])
			var floor_hit := fixture_space.intersect_ray(sample)
			if floor_hit.is_empty() or absf(hub.to_local(floor_hit.position).y-floor_at.y)>.003:
				missing_gallery_floor+=1
	check(missing_gallery_floor==0,
		"all 4,329 current museum floor positions have flush collision support")
	# The regular floor lattice cannot catch a thin aperture or a shape
	# that reaches into the path between sampled points. Sweep the actual
	# standing capsule along the two live gallery routes as a second check.
	var museum_walk := PhysicsShapeQueryParameters3D.new()
	museum_walk.shape = player._capsule
	museum_walk.collision_mask = 1
	museum_walk.exclude = [player.get_rid()]
	for segments: Array in [
		[Vector3(73,11.04,0),Vector3(101,11.04,0)],
		[Vector3(101,11.04,-77),Vector3(101,11.04,46)],
		[Vector3(80,11.04,-77),Vector3(80,11.04,46)],
	]:
		for direction: int in [0,1]:
			var route_start: Vector3=segments[direction]+Vector3.UP*(player._capsule.height*.5)
			var route_end: Vector3=segments[1-direction]+Vector3.UP*(player._capsule.height*.5)
			museum_walk.transform=Transform3D(Basis.IDENTITY,hub.to_global(route_start))
			museum_walk.motion=hub.to_global(route_end)-hub.to_global(route_start)
			var sweep:=fixture_space.cast_motion(museum_walk)
			check(sweep.size()==2 and sweep[0]>.999,
				"actual standing capsule clears the full live museum route "+str(segments)+" / "+str(direction))
	for mark: Array in [[Vector3(-16.76,121.95,-5260.67),48.2,45.0],
			[Vector3(14.11,121.95,-5247.77),174.4,30.0]]:
		var eye: Vector3 = mark[0]+Vector3.UP*1.60
		var forward := Vector3.FORWARD.rotated(Vector3.UP,deg_to_rad(mark[1]))
		var pitch := deg_to_rad(mark[2])
		var direction := forward*cos(pitch)+Vector3.DOWN*sin(pitch)
		var hit := fixture_space.intersect_ray(PhysicsRayQueryParameters3D.create(eye,eye+direction*4.0,1,[player.get_rid()]))
		check(str(hit.get("collider").name if hit.has("collider") else "")=="FlightDeckBody",
			"the recorded furniture ray now reaches the preserved flight deck")
	check(not rooms.has_node("BasinSurveyTable"),"the marked survey table is removed, not another museum display")
	var track := hub.get_node("OpenSkyCircularTrack")
	var rim_lights := track.find_children("AmberRaceRim*","MeshInstance3D",false,false)
	check(rim_lights.size()==31,"only the single unsupported entry rim light is removed")
	for light in rim_lights:
		check(not (light.position.x<0.0 and absf(light.position.z)<5.0),
			"no amber block projects into the marked port entry")
	check(track.find_children("TrackDash*","MeshInstance3D",false,false).size()==32,
		"all road markings, including the throat dash, remain")
	var trusses := track.find_children("ExternalRaceTruss*","MeshInstance3D",false,false)
	check(trusses.size()==4,"all four external track supports remain")
	for child:Node in trusses:
		var widened_support:=child as MeshInstance3D
		var dimensions:Vector3=(widened_support.mesh as BoxMesh).size
		check(absf(dimensions.x-1.55)<.001 and absf(dimensions.z-2.35)<.001,"support gains fore/aft width without increasing transverse thickness")
		check(absf(widened_support.basis.z.dot(Vector3.BACK))>.999,"added width is parallel to deck longitudinal axis")
		var matching_body:StaticBody3D
		for candidate:Node in track.find_children("ExternalRaceTruss*Body*","StaticBody3D",false,false):
			var body:=candidate as StaticBody3D
			if body.transform.is_equal_approx(widened_support.transform):
				matching_body=body
				break
		check(matching_body!=null,"widened support has matching collision transform")
		if matching_body!=null:
			var collider:=matching_body.get_child(0) as CollisionShape3D
			var solid:=collider.shape as BoxShape3D
			check(solid!=null and solid.size.is_equal_approx(dimensions),"widened support collision matches all mesh dimensions")
	var starboard_supports := 0
	for child in trusses:
		var support := child as MeshInstance3D
		if support.position.x<=0.0:
			continue
		starboard_supports+=1
		var corners: PackedVector3Array = support.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var max_x := -INF
		var min_y := INF
		var max_y := -INF
		for corner: Vector3 in corners:
			var p: Vector3 = support.transform*corner
			max_x=maxf(max_x,p.x)
			min_y=minf(min_y,p.y)
			max_y=maxf(max_y,p.y)
		check(max_x<71.5 and min_y<=11.0 and max_y>=21.0,"starboard support seats on deck and meets track without piercing gallery glass or sill")
	check(starboard_supports==2,"both starboard supports retain their original track attachment")
	var bowl := track.get_node("StructuralRaceBowlUnderside") as MeshInstance3D
	var riser := track.get_node("InfieldDatumRiser") as MeshInstance3D
	var cap_vertices: PackedVector3Array = bowl.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var cap_normals: PackedVector3Array = bowl.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var riser_vertices: PackedVector3Array = riser.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var riser_normals: PackedVector3Array = riser.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	check(cap_vertices.size()==128*3 and riser_vertices.size()==128*6,"all 128 bowl and infield sections have closed visual surfaces")
	for i in range(0,cap_vertices.size(),3):
		var a := cap_vertices[i]
		var b := cap_vertices[i+2]
		check(absf(Vector2(a.x,a.z).length()-48.0)<.001 and absf(Vector2(b.x,b.z).length()-48.0)<.001 and absf(a.y-18.8)<.001 and cap_normals[i].y<-.99,"underside meets skirt and faces the exterior below")
	for i in range(0,riser_vertices.size(),6):
		var radial := Vector3(riser_vertices[i].x,0,riser_vertices[i].z).normalized()
		check(absf(Vector2(riser_vertices[i].x,riser_vertices[i].z).length()-49.0)<.001 and riser_normals[i].dot(radial)>.98,"inner datum closes the edge facing the ring road")
	# Each structural collider must match an actual rendered surface.
	# The reverse barrier faces below still must not duplicate collision.
	for shell_name: String in ["StructuralRaceBowl","StructuralRaceBowlUnderside","InfieldDatumRiser"]:
		var visual:=track.get_node(shell_name) as MeshInstance3D
		var solid:=track.get_node_or_null(shell_name+"Body") as StaticBody3D
		check(solid!=null and solid.transform.is_equal_approx(visual.transform),"shell collision aligns with rendered "+shell_name)
		if solid!=null:
			var shape:=solid.get_child(0) as CollisionShape3D
			check(shape!=null and shape.shape is ConcavePolygonShape3D,"shell uses matching concave surface "+shell_name)
			if shape!=null and shape.shape is ConcavePolygonShape3D:
				var faces:PackedVector3Array=shape.shape.get_faces()
				check(faces.size()==visual.mesh.get_faces().size(),"shell collider retains actual triangle count "+shell_name)
	var road := track.get_node("ContinuousRingRoad") as MeshInstance3D
	for normal: Vector3 in road.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]:
		check(normal.y>.99,"ring road lighting uses upward surface normals")
	for title: String in ["OutsideTrackBarrier","InsideTrackBarrier"]:
		var front := track.get_node(title) as MeshInstance3D
		var back := track.get_node(title+"Reverse") as MeshInstance3D
		var a: PackedVector3Array = front.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		var b: PackedVector3Array = back.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		check(front.material_override==back.material_override,"both guard skins retain the same finish")
		check(track.get_node_or_null(title+"ReverseBody")==null,"guard skins share one collision owner")
		check(is_equal_approx(front.get_aabb().size.y,hub.TRACK_BARRIER_HEIGHT) and is_equal_approx(back.get_aabb().size.y,hub.TRACK_BARRIER_HEIGHT),"matching full-height inner and outer guard faces")
		var vertices:PackedVector3Array=front.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var outward:=PackedVector3Array()
		var top_count:=0
		var bottom_count:=0
		var end_count:=0
		for i in range(0,a.size(),3):
			var center:Vector3=(vertices[i]+vertices[i+1]+vertices[i+2])/3.0
			var radial:=Vector3(center.x,0,center.z).normalized()
			if a[i].dot(radial)>.98:
				outward.append(a[i])
			elif a[i].y>.98:
				top_count+=1
			elif a[i].y<-.98:
				bottom_count+=1
			else:
				end_count+=1
		check(outward.size()>0 and outward.size()*3==b.size(),"every radial outer triangle has an inner counterpart")
		var expected_end_triangles:=4 if title=="OutsideTrackBarrier" else 0
		check(top_count==outward.size() and bottom_count==outward.size() and end_count==expected_end_triangles,"solid guard has upper and lower caps; only the outer guard has two sealed entrance ends")
		if title=="InsideTrackBarrier":
			check(outward.size()==256,"closed inner guard covers all 128 segments")
		for i in mini(outward.size(),b.size()/3):
			check(outward[i].dot(b[i*3])<-.98,"paired radial guard faces have opposite normals")
		var shell_owner:=track.get_node(title+"Body") as StaticBody3D
		check(shell_owner.get_child_count()==2,"both complete guard skins have matching collision shapes")
	var signs := hub.get_node("KeelWayfinding")
	var plaques := signs.find_children("PhysicalSignBacking*","MeshInstance3D",false,false)
	var captions := signs.find_children("*","Label3D",false,false)
	check(plaques.size()==5 and captions.size()==5,"five original boards remain with a separate interior caption on the entrance board")
	for caption: Label3D in captions:
		check(caption.text!="MUSEUM","the detached museum sign and backing do not return")
	for i in mini(plaques.size(),captions.size()):
		var plaque := plaques[i] as MeshInstance3D
		var label := captions[i] as Label3D
		var extent := SignFit.dimensions(label)
		check(extent.x<=8.651 and extent.y<=1.241 and not label.double_sided and not label.no_depth_test,"wayfinding title fits the real sign face including its outline")
		check(absf((label.position-plaque.position).dot(plaque.basis.z)-.115)<.001,"label is fitted ahead of its physical plate with grazing-angle clearance")
		# Probe the visible steel itself, not the nearest large wall or a
		# second collision box. Include both sides and near the physical ends.
		var space:=hub.get_world_3d().direct_space_state
		for x:float in [-4.4,0.,4.4]:
			for y:float in [-.65,0.,.65]:
				for sign_value:float in [-1.,1.]:
					var face:=plaque.to_global(Vector3(x,y,.08*sign_value))
					var normal:=plaque.global_basis.z*sign_value
					var query:=PhysicsRayQueryParameters3D.create(face+normal*.014,face-normal*.014,1)
					var hit:=space.intersect_ray(query)
					check(not hit.is_empty() and String(hit.collider.name).begins_with("PhysicalSignBackingBody")
						and (hit.position as Vector3).distance_to(face)<.003,
						"visible plaque front and back have fitted collision: "+label.text)
	# The main-branch sign is now mounted on two physical hangers.
	var board:=signs.get_node("PhysicalSignBacking") as MeshInstance3D
	var reverse:=board.get_node("InteriorArrivalCaption") as Label3D
	var hangers:=signs.find_children("ArrivalPlaqueHanger*","MeshInstance3D",false,false)
	check(hangers.size()==2,"arrival board uses two fitted hangers")
	check(reverse.text=="ARRIVAL / EXIT" and absf(reverse.position.z+.115)<.001 and reverse.basis.z.dot(Vector3.BACK)<-.999,"interior caption faces into the lounge")
	# The rear caption is nested on the board rather than in the direct
	# wayfinding label list above. Give it the same measured fit contract.
	var reverse_extent:=SignFit.dimensions(reverse)
	var board_size:Vector3=(board.mesh as BoxMesh).size
	check(reverse_extent.x<=board_size.x-.549 and reverse_extent.y<=board_size.y-.359 and not reverse.double_sided and not reverse.no_depth_test,"interior caption fits the physical plaque including outline and retains normal depth testing")
	check(absf(reverse.position.x)+reverse_extent.x*.5<board_size.x*.5 and absf(reverse.position.y)+reverse_extent.y*.5<board_size.y*.5,"interior lettering remains inside its board face")
	var lintel:=arrival.get_node("RecessedPortalLintel") as MeshInstance3D
	var board_bounds:AABB=board.transform*board.mesh.get_aabb()
	check(board_bounds.position.y>14.5,"entrance panel retains pedestrian clearance")
	var plaque_body:=signs.get_node("PhysicalSignBackingBody") as StaticBody3D
	check(plaque_body.transform.is_equal_approx(board.transform),"mounted entrance sign has aligned collision")
	var lintel_bounds:AABB=lintel.transform*lintel.mesh.get_aabb()
	for hanger:MeshInstance3D in hangers:
		var bounds:AABB=hanger.transform*hanger.mesh.get_aabb()
		check(absf(bounds.position.y-board_bounds.end.y)<.001 and absf(bounds.end.y-lintel_bounds.position.y)<.001,"hanger spans the real board-to-lintel gap")
		var matches:=0
		for body:StaticBody3D in signs.find_children("ArrivalPlaqueHanger*","StaticBody3D",false,false):
			var collider:=body.get_child(0) as CollisionShape3D
			if body.transform.is_equal_approx(hanger.transform) and collider.shape is BoxShape3D and (collider.shape as BoxShape3D).size.is_equal_approx((hanger.mesh as BoxMesh).size):
				matches+=1
		check(matches==1,"hanger has exactly one matching collision")
	var bridge:=hub.get_node("SkybridgeBelowTrack") as Node3D
	for label_:String in ["BridgeDeck","BridgeRoof"]:
		var part:=bridge.get_node(label_) as MeshInstance3D
		var normals:PackedVector3Array=part.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		var top:=false
		var bottom:=false
		for norm:Vector3 in normals:
			top=top or norm.y>.95
			bottom=bottom or norm.y<-.95
		check(top and bottom,"new bridge's opaque "+label_+" has outward and inward faces")
	var glass: StandardMaterial3D = hub._colors["glass"]
	var sheet: StandardMaterial3D = hub._sheet_glass
	check(glass.cull_mode==BaseMaterial3D.CULL_BACK and sheet.cull_mode==BaseMaterial3D.CULL_DISABLED,
		"closed windows tint only the facing surface while one-face diagonal panes remain visible from both sides")
	var original_tint := glass.albedo_color
	var original_roughness := glass.roughness
	# Same finished glass through adjacent air, deck, sky, and Basin views.
	var glazing_base: Node3D = game.arena.open_world.base
	for local_eye: Vector3 in [Vector3(91,4,0),Vector3(140,15,0),Vector3(0,9,120),
			Vector3(91,13,0),Vector3(0,13,0),Vector3(-86.5,21,0),Vector3(54,26,0),Vector3(91,13,65),
			Vector3(91,24.2,0),Vector3(115,19,-20),Vector3(91,19.45,70),Vector3(91,22.4,43),Vector3(69,17.8,0),
			Vector3(-66.7,17.8,0),Vector3(140,24.2,0),Vector3(91,30,70),Vector3(0,20.2,10)]:
		glazing_base.update_exterior_glazing(hub.to_global(local_eye))
		check(glass.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,"window keeps optical transmission: "+str(local_eye))
	glazing_base.update_exterior_glazing(Vector3.INF)
	check(glass.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,"invalid observer does not change glazing")
	check(glass.albedo_color.is_equal_approx(original_tint) and is_equal_approx(glass.roughness,original_roughness),"view changes do not overwrite original glass tint or wear")
	check(sheet.transparency==glass.transparency and sheet.albedo_color.is_equal_approx(glass.albedo_color),
		"near/far modes keep the same optical properties in each pane")
	var common_trim := (hub.get_node("StarboardArrival/BowWindowHeader") as MeshInstance3D).material_override as ShaderMaterial
	check(common_trim!=null and common_trim==rooms.get_parent()._materials[&"exposed_support"],
		"the common window frame retains the existing polished support material")
	for relative: String in ["StarboardArrival/BowWindowHeader","StarboardArrival/HubLowerGlazingSill",
		"StarboardPanoramicMuseum/MuseumBaseRail","StarboardPanoramicMuseum/MuseumEndHeader",
		"CoveredMuseumAtriumWalk/OutboardWindowMullion","SkybridgeBelowTrack/BridgeLowerGlazingTrim"]:
		var frame: MeshInstance3D = hub.get_node(relative)
		check(frame.material_override==common_trim,"same glass-frame finish at "+relative)
	var hall:=hub.get_node("StarboardPanoramicMuseum")
	check(hall.find_children("WarmExhibitionCase*","MeshInstance3D",false,false).is_empty(),"empty panoramic cases are removed")
	check(hall.find_children("WarmExhibitPlinth*","MeshInstance3D",false,false).is_empty(),"bulky wooden plinths removed")
	check(hall.find_children("FittedExhibitShelf*","MeshInstance3D",false,false).size()==7,"seven compact replacement shelves retain the exhibits")
	var shelves := hall.find_children("FittedExhibitShelf*","MeshInstance3D",false,false)
	var shelf_bodies := hall.find_children("FittedExhibitShelf*","StaticBody3D",false,false)
	check(shelves.size()==shelf_bodies.size(),"each shifted shelf retains one physical body")
	for node in shelves:
		var shelf:=node as MeshInstance3D
		var bounds:AABB=shelf.transform*shelf.mesh.get_aabb()
		check(bounds.position.x>99.0 and 109.89-bounds.end.x>2.5,"shifted shelf leaves both central aisle and window-side service clearance")
		var matched:=false
		for body in shelf_bodies:
			if body.transform.is_equal_approx(shelf.transform):
				matched=true
		check(matched,"shifted shelf and collision stay aligned")
	# Simulate a partial catalog followed by a complete refresh, using the
	# actual shelf rather than a detached replica. No duplicate nodes.
	var original_group:=hall.get_node("MeridianFinishExhibit0")
	original_group.free()
	var materials:Dictionary=rooms.get_parent()._materials
	var partial:Dictionary={&"atrium_mahogany":materials[&"atrium_mahogany"]}
	hub._restore_finish_exhibits(partial)
	var partial_group:=hall.get_node("MeridianFinishExhibit0")
	check(partial_group.get_child_count()==3 and not partial_group.has_node("FinishSample1"),"partial catalog restores only available material")
	var retained_id:int=partial_group.get_node("FinishSample0").get_instance_id()
	hub._restore_finish_exhibits(partial)
	check(partial_group.get_child_count()==3,"partial refresh creates no duplicates")
	hub._restore_finish_exhibits(materials)
	check(partial_group.get_child_count()==6 and partial_group.get_node("FinishSample0").get_instance_id()==retained_id,"full refresh restores the missing specimen without replacing its neighbor")
	# The just-restored shelf must be registered in the physics world, too.
	await physics_frame
	await physics_frame
	var restored := hall.find_children("MeridianFinishExhibit*","Node3D",false,false)
	check(restored.size()==7,"each fitted shelf carries a legacy finish exhibition")
	var finish_keys: Dictionary = {}
	for group in restored:
		var exhibit := group as Node3D
		check(exhibit.get_child_count()==6,"each display has two supported and identified material specimens")
		var aligned:=false
		var shelf_bounds:=AABB()
		for node in shelves:
			var shelf:=node as MeshInstance3D
			if is_equal_approx(exhibit.position.x,shelf.position.x) and is_equal_approx(exhibit.position.z,shelf.position.z):
				aligned=true
				shelf_bounds=shelf.transform*shelf.mesh.get_aabb()
		check(aligned,"material exhibits move together with their shelf")
		check(exhibit.find_children("*","CollisionShape3D",true,false).size()==4,
			"the two samples and two supports each have a collision shape")
		var center_gap := PhysicsRayQueryParameters3D.create(
			exhibit.to_global(Vector3(0,.12,-1.7)),exhibit.to_global(Vector3(0,.12,1.7)),1,[player.get_rid()])
		check(fixture_space.intersect_ray(center_gap).is_empty(),"the middle gap between the two trays stays open")
		for j in 2:
			var caption:=exhibit.get_node("FinishCaption%d"%j) as Label3D
			var support:=exhibit.get_node("SampleSupport%d"%j) as MeshInstance3D
			var tile:=exhibit.get_node("FinishSample%d"%j) as MeshInstance3D
			var support_bounds:=support.transform*support.get_aabb()
			var tile_bounds:=tile.transform*tile.get_aabb()
			var tile_trace := PhysicsRayQueryParameters3D.create(
				exhibit.to_global(tile.position+Vector3.UP*.28),exhibit.to_global(tile.position),1,[player.get_rid()])
			var support_trace := PhysicsRayQueryParameters3D.create(
				exhibit.to_global(support.position+Vector3.FORWARD*1.65),
				exhibit.to_global(support.position+Vector3.FORWARD*1.30),1,[player.get_rid()])
			var tile_contact := tile.get_node_or_null("FinishSampleContact") as StaticBody3D
			var support_contact := support.get_node_or_null("SampleSupportContact") as StaticBody3D
			check(tile_contact!=null and fixture_space.intersect_ray(tile_trace).get("collider")==tile_contact,
				"the live top face of each finish tile blocks a ray")
			check(support_contact!=null and fixture_space.intersect_ray(support_trace).get("collider")==support_contact,
				"the live visitor-facing lip of each sample support blocks a ray")
			var extent:=SignFit.dimensions(caption)
			var key:StringName=tile.get_meta(&"legacy_finish")
			check(caption.text==String(key).trim_prefix("atrium_").replace("_"," ").to_upper(),"caption identifies the actual legacy finish")
			check(caption.basis.z.dot(Vector3.UP)>.999 and caption.basis.y.dot(Vector3.BACK)>.999 and not caption.double_sided,"finish label faces upward and reads from the visitor aisle")
			check(caption.position.x-extent.x*.5>=support_bounds.position.x and caption.position.x+extent.x*.5<=support_bounds.end.x and caption.position.z-extent.y*.5>=support_bounds.position.z and caption.position.z+extent.y*.5<=tile_bounds.position.z and caption.position.y>support_bounds.end.y,"finish label fits the exposed support lip without overlapping its sample")
		for child in exhibit.get_children():
			if child is Label3D:
				continue
			var specimen := child as MeshInstance3D
			if specimen==null:
				check(false,"display contains only fixed mesh furnishings")
				continue
			var bounds: AABB = specimen.mesh.get_aabb()
			check(absf(specimen.position.x)+bounds.size.x*.5<3.75 and absf(specimen.position.z)+bounds.size.z*.5<2.45,"each specimen stays on its existing lit datum")
			var fitted:AABB=exhibit.transform*specimen.transform*bounds
			check(fitted.position.x>=shelf_bounds.position.x-.001 and fitted.end.x<=shelf_bounds.end.x+.001 and fitted.position.z>=shelf_bounds.position.z-.001 and fitted.end.z<=shelf_bounds.end.z+.001,"each sample fits its actual rotated shelf footprint")
			check(fitted.position.y>=shelf_bounds.end.y-.001 and fitted.end.y<=shelf_bounds.end.y+.281,"shallow sample retains the panoramic sightline")
			if not specimen.has_meta(&"legacy_finish"):
				check(absf(fitted.position.y-shelf_bounds.end.y)<.001,"sample support seats flush against the shelf")
			if specimen.has_meta(&"legacy_finish"):
				var key: StringName = specimen.get_meta(&"legacy_finish")
				finish_keys[key]=true
				check(specimen.material_override==rooms.get_parent()._materials.get(key),"specimen reuses the original Meridian material resource")
	check(finish_keys.size()==14,"all fourteen selected legacy finishes are represented once")
	# Keep the decorative cinema shelf inside the existing exhibit gap.
	var cinema_display:=hall.get_node("WesternCinemaExhibit") as Node3D
	var cinema_shelf:=cinema_display.get_node("CinemaShelf") as MeshInstance3D
	var cinema_bounds:AABB=cinema_display.transform*cinema_shelf.transform*cinema_shelf.mesh.get_aabb()
	check(cinema_bounds.position.x>99.0 and 109.89-cinema_bounds.end.x>2.5,"cinema shelf retains the central aisle and window-side clearance")
	for node:MeshInstance3D in shelves:
		var bounds:AABB=node.transform*node.mesh.get_aabb()
		check(not cinema_bounds.intersects(bounds),"cinema shelf does not overlap any restored finish shelf")
	var cinema_body:=cinema_display.get_node("CinemaShelfBody") as StaticBody3D
	check(cinema_body.transform.is_equal_approx(cinema_shelf.transform),"cinema shelf retains matching collision")
	check(cinema_bounds.position.z<0.0 and cinema_bounds.end.z>0.0,"cinema gallery is directly opposite the bridge, not at the distant end")
	var marquee:=cinema_display.get_node("CinemaMarqueeTitle") as Label3D
	var marquee_plate:=cinema_display.get_node("CinemaMarqueePlate") as MeshInstance3D
	var marquee_extent:=SignFit.dimensions(marquee)
	var marquee_plate_bounds:=marquee_plate.transform*marquee_plate.get_aabb()
	check(marquee.text=="WESTERN CINEMA" and marquee.basis.z.dot(Vector3.LEFT)>.999
		and not marquee.double_sided and not marquee.no_depth_test,"marquee identifies the collection from the visitor approach")
	check(marquee.position.x<marquee_plate_bounds.position.x and marquee_extent.x<=marquee_plate_bounds.size.z
		and marquee_extent.y<=marquee_plate_bounds.size.y,"marquee text fits the real framed face")
	# Each longitudinal approach has its own bounded title at exactly the
	# corresponding end of the marquee, with no duplicate flashing face.
	for side: float in [-1.,1.]:
		var end_key := "Cinema"+("Atrium" if side>0.0 else "Aft")+"Wayfinding"
		var end_label:=cinema_display.get_node(end_key+"Title") as Label3D
		var end_plate:=cinema_display.get_node(end_key+"Plate") as MeshInstance3D
		var end_frame:=cinema_display.get_node(end_key+"Frame") as MeshInstance3D
		var end_body:=cinema_display.get_node(end_key+"FrameBody") as StaticBody3D
		var end_size:=SignFit.dimensions(end_label)
		var plate_size:=end_plate.mesh.get_aabb().size
		var frame_bounds:AABB=cinema_display.transform*end_frame.transform*end_frame.get_aabb()
		check(end_label.text=="WESTERN\nCINEMA" and end_label.basis.z.dot(Vector3.BACK*side)>.999
			and not end_label.double_sided and not end_label.no_depth_test,
			"each wayfinding face reads only from its actual approach "+end_key)
		check(end_size.x<plate_size.x-.02 and end_size.y<plate_size.y-.02
			and absf(end_label.position.z-end_plate.position.z)-plate_size.z*.5>.008,
			"longitudinal lettering fits and stands away from its panel "+end_key)
		check(frame_bounds.position.x>=cinema_bounds.position.x and frame_bounds.end.x<=cinema_bounds.end.x
			and frame_bounds.position.z>=cinema_bounds.position.z and frame_bounds.end.z<=cinema_bounds.end.z
			and end_body.transform.is_equal_approx(end_frame.transform),
			"high side frames remain attached to the existing aisle-clear shelf "+end_key)
		for distance: float in [5.,9.,13.]:
			var approach:=hub.to_global(Vector3(101.,12.65,-2.5+side*(2.69+distance)))
			var across := PhysicsRayQueryParameters3D.create(approach,end_label.global_position,
				1,[player.get_rid()])
			check(fixture_space.intersect_ray(across).is_empty(),
				"longitudinal title is visible from the walkable approach "+end_key+" / "+str(distance))
	for prefix: String in ["CinemaMarqueeFrame","CinemaMarqueePost"]:
		var pieces:=cinema_display.find_children(prefix+"*","MeshInstance3D",false,false)
		var solid_fixtures:=cinema_display.find_children(prefix+"Body*","StaticBody3D",false,false)
		check(pieces.size()==solid_fixtures.size() and not pieces.is_empty(),"marquee is attached to solid fittings")
		for mesh_node: MeshInstance3D in pieces:
			var frame_bounds:AABB=cinema_display.transform*mesh_node.transform*mesh_node.get_aabb()
			check(frame_bounds.position.x>=cinema_bounds.position.x and frame_bounds.end.x<=cinema_bounds.end.x
				and frame_bounds.position.z>=cinema_bounds.position.z and frame_bounds.end.z<=cinema_bounds.end.z,"marquee stays within its shelf, clear of the aisle")
	# Museum sculptures and utility props have mesh-fitted contact
	# above the existing shelves. Sample live rays, not just body presence.
	var utility_display:=hall.get_node("FieldUtilityExhibit") as Node3D
	var utility_lamps:=utility_display.find_children("*","OmniLight3D",false,false)
	check(utility_lamps.size()==1,"utility shelf has a local display lamp")
	if utility_lamps.size()==1:
		var lamp:=utility_lamps[0] as OmniLight3D
		check(is_equal_approx(lamp.omni_range,6.6) and is_equal_approx(float(lamp.get_meta(&"day_energy",-1.0)),.66),
			"utility light uses the shared station lighting policy")
		for key:String in ["FlashlightExhibit","OpticsExhibit","RadioExhibit"]:
			var specimen:=utility_display.get_node(key) as Node3D
			check(lamp.global_position.distance_to(specimen.to_global(Vector3(0,.45,0)))<lamp.omni_range*.5,
				"the localized fill reaches "+key)
	for target:Array in [
		[cinema_display,"GoldMemorabilia",.40,.175],
		[cinema_display,"CowboyHatMemorabilia",.43,0.0],
		[utility_display,"FlashlightExhibit",.456,0.0],
		[utility_display,"OpticsExhibit",.40,.195],
		[utility_display,"RadioExhibit",.55,0.0],
	]:
		var exhibit:Node3D=target[0].get_node(target[1])
		var solid:=exhibit.get_node_or_null("FittedSpecimenContact") as StaticBody3D
		check(solid!=null and solid.get_child_count()==1,"single fixed mesh collider for "+str(target[1]))
		var start:=exhibit.to_global(Vector3(-1.78,target[2],target[3]))
		var stop:=exhibit.to_global(Vector3(.93,target[2],target[3]))
		var ray:=PhysicsRayQueryParameters3D.create(start,stop,1,[player.get_rid()])
		var impact:=fixture_space.intersect_ray(ray)
		check(solid!=null and impact.get("collider")==solid,"visible prop stops the live aisle-height approach "+str(target[1]))
		if solid!=null:
			var fitted:=solid.get_child(0) as CollisionShape3D
			var faces:PackedVector3Array=fitted.shape.get_faces()
			var plinth_name: StringName=&"PresentationPlinth" if target[0]==utility_display else &"CinemaPlinth"
			var source_count:=0
			for part:MeshInstance3D in exhibit.find_children("*","MeshInstance3D",true,false):
				if part.name!=plinth_name and part.mesh!=null:
					source_count+=part.mesh.get_faces().size()
			check(faces.size()==source_count and source_count>0,"collision uses actual prop triangles rather than oversized boxes")
	var gold_bay:=cinema_display.get_node("GoldMemorabilia") as Node3D
	var bag_canvas := gold_bay.get_node_or_null("CoinBagCanvas") as MeshInstance3D
	check(bag_canvas!=null and gold_bay.has_node("CoinBagTie") and gold_bay.has_node("CoinBagTieKnot")
		and gold_bay.find_children("LooseGoldCoin*","MeshInstance3D",false,false).size()==7
		and gold_bay.find_children("GoldIngot*","MeshInstance3D",false,false).is_empty(),
		"gathered canvas and visible coins replace the bullion")
	if bag_canvas!=null:
		var bag_bounds := bag_canvas.get_aabb()
		check(absf(bag_bounds.position.y-.16)<.002 and bag_bounds.end.y>.82,"coin bag sits on the original plinth")
	var gold_aisle := PhysicsRayQueryParameters3D.create(
		gold_bay.to_global(Vector3(-1.78,.4,.58)),gold_bay.to_global(Vector3(.93,.4,.58)),1,[player.get_rid()])
	check(fixture_space.intersect_ray(gold_aisle).is_empty(),"the coin bag does not turn empty display space into collision")
	for bay_name:String in ["GoldMemorabilia","FilmReferencePlaque","CowboyHatMemorabilia"]:
		var bay:=cinema_display.get_node(bay_name) as Node3D
		var plinth:=bay.get_node("CinemaPlinth") as MeshInstance3D
		var plinth_bounds:AABB=cinema_display.transform*bay.transform*plinth.transform*plinth.mesh.get_aabb()
		check(plinth_bounds.position.x>=cinema_bounds.position.x and plinth_bounds.end.x<=cinema_bounds.end.x and plinth_bounds.position.z>=cinema_bounds.position.z and plinth_bounds.end.z<=cinema_bounds.end.z,"cinema plinth fits its shelf")
		check(absf(plinth_bounds.position.y-cinema_bounds.end.y)<.001,"cinema plinth sits flush on shelf")
		check(not bay.has_node("CinemaCaption") and not bay.has_node("CinemaCaptionPlaque"),
			"cinema collectibles carry no individual descriptive sign")
		# The fitted plinth is solid, but its collision must stay on the shelf.
		var plinth_body:=bay.get_node_or_null("CinemaPlinthBody") as StaticBody3D
		var bay_bodies:=bay.find_children("*","StaticBody3D",true,false)
		var protection := bay.get_node_or_null("CinemaDisplayProtection") as StaticBody3D
		var is_film := bay_name=="FilmReferencePlaque"
		var fitted_body := bay.get_node_or_null("FittedSpecimenContact")
		check(plinth_body!=null and bay_bodies.size()==2 and bay_bodies.has(plinth_body)
			and (bay_bodies.has(protection) and fitted_body==null if is_film else bay_bodies.has(fitted_body) and protection==null),
			"cinema collision is limited to plinths, fitted props and the separate film shelf protection")
		if protection!=null:
			var fixture := protection.get_child(0) as CollisionShape3D
			var extent := (fixture.shape as BoxShape3D).size*.5
			var volume := cinema_display.transform*bay.transform*protection.transform*AABB(-extent,extent*2.0)
			check(volume.position.x>=cinema_bounds.position.x and volume.end.x<=cinema_bounds.end.x
				and volume.position.z>=cinema_bounds.position.z and volume.end.z<=cinema_bounds.end.z,
				"film display protection never protrudes out of the shelf into the aisle")
		if plinth_body!=null:
			var plinth_shape:=plinth_body.get_child(0) as CollisionShape3D
			check(plinth_body.transform.is_equal_approx(plinth.transform)
				and plinth_shape.shape is BoxShape3D and plinth_shape.shape.size.is_equal_approx((plinth.mesh as BoxMesh).size),
				"cinema plinth collider matches its visible, aisle-clear footprint")
	var film_bay:=cinema_display.get_node("FilmReferencePlaque") as Node3D
	var prop_display := film_bay.get_node_or_null("SalkovFilmPropDisplay") as Node3D
	check(prop_display!=null,"the film bay contains the original static creator exhibit")
	check(not film_bay.has_node("SalkovFilmPropCredit") and not film_bay.has_node("SalkovFilmPropCreditPlate"),
		"creator attribution is removed from the physical display")
	if prop_display!=null:
		var display_meshes := prop_display.find_children("*","MeshInstance3D",true,false)
		var staged_bounds := AABB()
		var surface_count := 0
		for part: MeshInstance3D in display_meshes:
			var to_bay := film_bay.global_transform.affine_inverse()*part.global_transform
			var subject := to_bay*part.get_aabb()
			staged_bounds=subject if surface_count==0 else staged_bounds.merge(subject)
			surface_count+=1
		check(surface_count>0 and prop_display.get_child_count()==1
			and prop_display.get_child(0).scene_file_path=="res://art/cinema/salkov_movie_prop_display.glb",
			"the original approved visual asset is actually on the shelf")
		check(staged_bounds.has_volume() and staged_bounds.position.x>=-.491 and staged_bounds.end.x<=.491
			and staged_bounds.position.z>=-.251 and staged_bounds.end.z<=.251
			and absf(staged_bounds.position.y-.161)<.002 and staged_bounds.end.y<=.562
			and absf(prop_display.basis.y.normalized().dot(Vector3.LEFT))>.999,
			"the exhibit is horizontal, seated on the plinth and out of the aisle")
		check(prop_display.process_mode==Node.PROCESS_MODE_DISABLED
			and prop_display.find_children("*","CollisionObject3D",true,false).is_empty()
			and prop_display.find_children("*","AnimationPlayer",true,false).is_empty(),
			"the imported exhibit has no interaction, collision or playback")
		var shield := film_bay.get_node_or_null("CinemaDisplayProtection") as StaticBody3D
		var shield_ray := PhysicsRayQueryParameters3D.create(
			film_bay.to_global(Vector3(-1.4,staged_bounds.get_center().y,0.0)),
			film_bay.to_global(Vector3(0,staged_bounds.get_center().y,0.0)),1,[player.get_rid()])
		check(shield!=null and fixture_space.intersect_ray(shield_ray).get("collider")==shield,
			"only the generic table protection stops contact with the film display")
		if shield!=null:
			var extent := (shield.get_child(0).shape as BoxShape3D).size
			check(extent.distance_to(staged_bounds.size)<.001
				and shield.position.distance_to(staged_bounds.get_center())<.001,
				"the separate protection fits the horizontal art without phantom collision")
	check(film_bay.find_children("FilmReel*","MeshInstance3D",false,false).is_empty()
		and not film_bay.has_node("FilmReferencePlate") and not film_bay.has_node("FilmReferenceTitle"),
		"the reel and its old signage are absent")
	for part:String in ["HatBrim","HatCrown","HatBand"]:
		check(cinema_display.get_node("CowboyHatMemorabilia").has_node(part),"hat retains its authored detail: "+part)
	var hat := cinema_display.get_node("CowboyHatMemorabilia")
	var brim := hat.get_node("HatBrim") as MeshInstance3D
	var felt_crown := hat.get_node("HatCrown") as MeshInstance3D
	var hat_points: PackedVector3Array=brim.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var side_height := 0.0
	var front_height := 0.0
	for vertex:Vector3 in hat_points:
		if absf(vertex.z)>.503:
			side_height=maxf(side_height,vertex.y)
		if absf(vertex.x)>.681:
			front_height=maxf(front_height,vertex.y)
	check(side_height-front_height>.11 and felt_crown.get_aabb().size.y>.45,
		"actual felt mesh has a rolled oval brim and shaped standing crown")
	var support := hat.get_node("CinemaPlinth") as MeshInstance3D
	var support_top := (support.transform*support.get_aabb()).end.y
	check(absf(brim.get_aabb().position.y-support_top)<.002,
		"raised outer brim still contacts the plinth at the inner felt edge")

	# Structural finish pieces must remain solid without depending on
	# generated sibling name suffixes. Match their actual local geometry.
	for fixture: Array in [[hall,"MuseumCrownRail",2],[hall,"MuseumEndHeader",1],[hall,"MuseumEndSill",1],[arrival,"BowShoulder",2],[arrival,"BowWindowMullion",4],[arrival,"BowCornerMullion",2],[arrival,"PortalReturnMullion",2],[arrival,"PortPortalTransomLowerRail",1],[hall,"GalleryLightHousing",9],[hall,"MuseumRoofServiceRail",12],[hub.get_node("CoveredMuseumAtriumWalk"),"InboardReturnCrown",1],[hub.get_node("CoveredMuseumAtriumWalk"),"OutboardReturnCrown",1],[hub.get_node("CoveredMuseumAtriumWalk"),"InboardWindowMullion",3],[hub.get_node("CoveredMuseumAtriumWalk"),"OutboardWindowMullion",3]]:
		var owner_node: Node = fixture[0]
		var prefix: String = fixture[1]
		var meshes := owner_node.find_children(prefix+"*","MeshInstance3D",false,false)
		var bodies := owner_node.find_children(prefix+"Body*","StaticBody3D",false,false)
		check(meshes.size()==int(fixture[2]) and bodies.size()==meshes.size(),"structural fixture counts match: "+prefix)
		for node in meshes:
			var visible_part := node as MeshInstance3D
			var matches := 0
			for body_node in bodies:
				var solid_part := body_node as StaticBody3D
				if not solid_part.transform.is_equal_approx(visible_part.transform) or solid_part.get_child_count()!=1:
					continue
				var hit_shape := solid_part.get_child(0) as CollisionShape3D
				if hit_shape!=null and hit_shape.shape is BoxShape3D and visible_part.mesh is BoxMesh and not hit_shape.disabled and hit_shape.transform.is_equal_approx(Transform3D.IDENTITY) and (hit_shape.shape as BoxShape3D).size.is_equal_approx((visible_part.mesh as BoxMesh).size):
					matches+=1
			check(matches==1,"visible structural fixture has one aligned solid: "+prefix)
	var end_sills := hall.find_children("MuseumEndSill*","MeshInstance3D",false,false)
	check(end_sills.size()==1,"rear sill remains a single fitted structural piece")
	for node in end_sills:
		var sill:=node as MeshInstance3D
		var size:Vector3=sill.mesh.size
		check(is_equal_approx(sill.position.y,11.52) and is_equal_approx(size.y,1.04) and sill.position.z<0,"rear sill retains the existing base height")
	var outer_link:=hub.get_node("CoveredMuseumAtriumWalk")
	for side_name: String in ["Outboard","Inboard"]:
		var boundary_sill:=outer_link.get_node_or_null(side_name+"ReturnSill") as MeshInstance3D
		var boundary_body:=outer_link.get_node_or_null(side_name+"ReturnSillBody") as StaticBody3D
		check(boundary_sill!=null and boundary_body!=null and boundary_sill.transform.is_equal_approx(boundary_body.transform),"exterior return sill has matching solid at "+side_name)
	var tops:Dictionary={}
	var solids:Dictionary={}
	var housings:=0
	var trim:=0
	var glazing:=0
	for node:Node in hall.get_children():
		if node is MeshInstance3D and node.mesh is BoxMesh:
			var size:Vector3=node.mesh.size
			if tops.has(size):
				check(tops[size]==node.mesh,"identically sized museum furnishings reuse geometry")
			tops[size]=node.mesh
			var key:=String(node.name)
			housings+=int(key.begins_with("GalleryLightHousing"))
			trim+=int(key.begins_with("ExhibitLaneBezel"))
			if key.begins_with("MuseumGalleryGlass"):
				glazing+=1
				check(node.material_override is StandardMaterial3D and node.material_override.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,"panoramic walls retain transparent rendering")
		if node is StaticBody3D:
			var shape:Shape3D=node.get_child(0).shape
			if shape is BoxShape3D:
				if solids.has(shape.size):
					check(solids[shape.size]==shape,"repeated solid gallery fixtures reuse their shapes")
				solids[shape.size]=shape
	check(glazing==3 and housings==9 and trim==4,"gallery retains outer glazing and two inboard spans, nine housed lights and four fitted trims")
	var space:=hub.get_world_3d().direct_space_state
	for x:float in [83.8,91.0,98.2]:
		var entry_ray:=PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(x,12.5,72)),hub.to_global(Vector3(x,12.5,88)),1,[game.player.get_rid()])
		check(space.intersect_ray(entry_ray).is_empty(),"the old chunky jamb positions no longer obstruct the atrium floor")
	for node in panes:
		var pane:=node as MeshInstance3D
		# The central post is solid and sits in front of the glass; separately
		# probe both full-height fields away from that intentional obstruction.
		var center_ray:=PhysicsRayQueryParameters3D.create(pane.to_global(Vector3(-.7,-.5,0)),
			pane.to_global(Vector3(.7,-.5,0)),1,[game.player.get_rid()])
		var center_hit:=space.intersect_ray(center_ray)
		check(not center_hit.is_empty() and String(center_hit.collider.name).begins_with("BowWindowMullion"),
			"the glazing center post is physically solid")
		for along:float in [-4.0,4.0]:
			var pane_ray:=PhysicsRayQueryParameters3D.create(pane.to_global(Vector3(-.7,-.5,along)),
				pane.to_global(Vector3(.7,-.5,along)),1,[game.player.get_rid()])
			var pane_hit:=space.intersect_ray(pane_ray)
			check(not pane_hit.is_empty() and String(pane_hit.collider.name).begins_with("HubGlazedWing"),
				"each field of the moved glazing remains solid at its visible location")
	await physics_frame
	await physics_frame
	for z: float in [-3.4,0.0,3.4]:
		for y: float in [11.35,12.65,14.5]:
			var opening := PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(89,y,z)),hub.to_global(Vector3(64,y,z)),1,[game.player.get_rid()])
			check(space.intersect_ray(opening).is_empty(),"museum bridge doorway is open at multiple lateral positions and heights")
	for eye_z: float in [-2.4,0.0,2.4]:
		var eye:=hub.to_global(Vector3(68.0,12.65,eye_z))
		var entrance_sightline:=PhysicsRayQueryParameters3D.create(eye,marquee.global_position,1,[game.player.get_rid()])
		check(space.intersect_ray(entrance_sightline).is_empty(),"cinema marquee has a clear sightline from the bridge")
		check(eye.distance_to(marquee.global_position)<40.0,"marquee stays within readable approach distance")
	for x:float in [66.5,69.0,71.5]:
		var canopy:=PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(x,17.5,0)),hub.to_global(Vector3(x,15.5,0)),1)
		var roof_hit:=space.intersect_ray(canopy)
		check(not roof_hit.is_empty() and String(roof_hit.collider.name).begins_with("MuseumBridgeNeckRoof"),"bridge neck roof reaches the gallery opening")
		for side:float in [-1.0,1.0]:
			var pane:=PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(x,13,side*3.7)),hub.to_global(Vector3(x,13,side*4.8)),1)
			var wall_hit:=space.intersect_ray(pane)
			check(not wall_hit.is_empty() and String(wall_hit.collider.name).begins_with("MuseumBridgeNeckGlass"),"the neck has continuous glazed side protection")
	for z: float in [-6.0,6.0]:
		var outside := PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(76,12.5,z)),hub.to_global(Vector3(70,12.5,z)),1)
		check(not space.intersect_ray(outside).is_empty(),"adjacent gallery glass remains solid")
	var above := PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(76,19.5,0)),hub.to_global(Vector3(70,19.5,0)),1)
	check(not space.intersect_ray(above).is_empty(),"doorway retains its upper transom")
	for route:Array in [[Vector3(91,12,47),Vector3(91,12,-72)],[Vector3(70,12,0),Vector3(-70,12,0)]]:
		var clear:=PhysicsRayQueryParameters3D.create(hub.to_global(route[0]),hub.to_global(route[1]),1,[game.player.get_rid()])
		check(space.intersect_ray(clear).is_empty(),"museum and skybridge remain walkable along their continuous interior paths")
	var previous_canopy_height := INF
	for z:float in [39.0,45.0,51.0]:
		var roof_line:=PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(91,23.5,z)),hub.to_global(Vector3(91,16.0,z)),1)
		var link_roof:=space.intersect_ray(roof_line)
		check(not link_roof.is_empty() and String(link_roof.collider.name).begins_with("GalleryWalkCanopy"),"the gallery-to-atrium walkway has uninterrupted cover")
		if not link_roof.is_empty():
			var canopy_height := hub.to_local(link_roof.position).y
			check(canopy_height+1.20 < previous_canopy_height,"covered link slopes down rather than stepping or flattening")
			previous_canopy_height=canopy_height
		for side:float in [-1.0,1.0]:
			var side_line:=PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(91,13.0,z)),hub.to_global(Vector3(91+side*4.6,13.0,z)),1)
			var glazing_hit:=space.intersect_ray(side_line)
			check(glazing_hit.is_empty(),"removed link glass and sill no longer block side access")
			var outer_roof:=PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(91+side*15.0,23.5,z)),hub.to_global(Vector3(91+side*15.0,16.0,z)),1)
			var outer_hit:=space.intersect_ray(outer_roof)
			check(not outer_hit.is_empty() and String(outer_hit.collider.name).begins_with("GalleryWalkCanopy"),"extended canopy covers the side walk")
	var diagonal:=hub.get_node("CoveredMuseumAtriumWalk/OutboardDiagonalReturn") as MeshInstance3D
	check(diagonal.material_override==hub._sheet_glass,"diagonal gap uses transparent glazing")
	var shoulder:PackedVector3Array=hub._bow_shoulder_profile(1.0)
	var join:Vector3=shoulder[0].lerp(shoulder[1],hub.BOW_GLAZING_NEAR_T+.06/37.0)
	var roof_exclusions:Array[RID]=[game.player.get_rid()]
	# An upright frame's sloped crown can overlap the upper skin in this
	# view. Probe the steel roof itself without that known protruding trim.
	var crown:=diagonal.get_parent().get_node("OutboardReturnCrownBody") as StaticBody3D
	roof_exclusions.append(crown.get_rid())
	for z:float in [43.0,48.0,52.5]:
		var x:=lerpf(110.0,join.x,(z-35.90)/(join.z-35.90))
		var roof_ray:=PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(x,24,z)),hub.to_global(Vector3(x,17,z)),1,roof_exclusions)
		var taper_hit:=space.intersect_ray(roof_ray)
		check(not taper_hit.is_empty() and String(taper_hit.collider.name).begins_with("GalleryWalkCanopyReturn"),"tapered cover reaches diagonal pane")
	var bow_frame_exclusions:Array[RID]=[game.player.get_rid()]
	for family:String in ["BowWindowMullion","BowCornerMullion","PortalReturnMullion"]:
		for body:StaticBody3D in arrival.find_children(family+"*","StaticBody3D",false,false):
			bow_frame_exclusions.append(body.get_rid())
	for child in arrival.find_children("PortalGlazingReturn*","MeshInstance3D",false,false):
		var return_pane:=child as MeshInstance3D
		if not String(return_pane.name).contains("Sill"):
			check(return_pane.material_override==hub._colors["glass"],"pillar return uses same glass")
			var edge_ray:=PhysicsRayQueryParameters3D.create(return_pane.to_global(Vector3(-.7,0,0)),return_pane.to_global(Vector3(.7,0,0)),1,bow_frame_exclusions)
			var edge_hit:=space.intersect_ray(edge_ray)
			check(not edge_hit.is_empty() and String(edge_hit.collider.name).begins_with("PortalGlazingReturn"),"pillar connection has matching collision")
	check(arrival.find_children("PortalGlazingReturnBody*","StaticBody3D",false,false).size()==1,"starboard return remains solid and the charging pod stays clear")
	check(arrival.find_children("PortalReturnMullion*","MeshInstance3D",false,false).size()==2,"two return profiles beyond the shared corner")
	check(arrival.find_children("BowWindowMullion*","MeshInstance3D",false,false).size()==4,"two bow glazing profiles per side before the shared corner")
	check(arrival.find_children("BowCornerMullion*","MeshInstance3D",false,false).size()==2,"one common corner profile per side replaces overlapping posts")
	check(arrival.find_children("BowCornerMullion*","StaticBody3D",false,false).size()==2,"each shared corner has one matching solid profile")
	check(arrival.find_children("PortalReturnMullion*","StaticBody3D",false,false).size()==2,"return frames match their exposed collision widths")
	for x:float in [85.0,91.0,97.0]:
		var portal_ray:=PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(x,13,82)),hub.to_global(Vector3(x,13,95)),1,[game.player.get_rid()])
		check(space.intersect_ray(portal_ray).is_empty(),"central portal remains unobstructed at "+str(x))
	var framed_link:=hub.get_node("CoveredMuseumAtriumWalk")
	for side_name:String in ["Inboard","Outboard"]:
		check(framed_link.find_children(side_name+"WindowMullion*","MeshInstance3D",false,false).size()==3,"readable glass profiles on "+side_name)
		check(framed_link.find_children(side_name+"WindowMullion*","StaticBody3D",false,false).size()==3,"each exposed glazing profile has a matching collider")
	for at:Vector3 in [Vector3(65.92,12.14,63.5),Vector3(-65.92,12.14,63.5)]:
		check(hub.layout_zone(hub.to_global(at))==&"hub","reported rim position retains station zone")
		game.arena.open_world.base.update_exterior_glazing(hub.to_global(at+Vector3.UP*1.6))
		check(hub._colors["glass"].transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,"rim observer never turns every window opaque")
	var return_exclusions:Array[RID]=bow_frame_exclusions.duplicate()
	for frame_body:StaticBody3D in framed_link.find_children("OutboardWindowMullion*","StaticBody3D",false,false):
		return_exclusions.append(frame_body.get_rid())
	var return_ray:=PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(111,13,45)),hub.to_global(Vector3(114,13,45)),1,return_exclusions)
	var return_hit:=space.intersect_ray(return_ray)
	check(not return_hit.is_empty() and String(return_hit.collider.name).begins_with("OutboardDiagonalReturn"),"diagonal return wall matches visible collision")
	# Rays around the join must hit either the diagonal wall or glass
	# from both sides, including the old slit at z=54.0–54.75.
	for z: float in [53.8,54.05,54.35,54.65,54.77,54.92,55.10]:
		for y: float in [11.22,13.0,17.7]:
			for side: float in [-1.0,1.0]:
				var from:=hub.to_global(Vector3(114.35-side*1.0,y,z))
				var to:=hub.to_global(Vector3(114.35+side*1.0,y,z))
				var join_ray:=PhysicsRayQueryParameters3D.create(from,to,1,return_exclusions)
				var join_hit:=space.intersect_ray(join_ray)
				var join_name:=String(join_hit.collider.name) if not join_hit.is_empty() else ""
				var glazing_join:=join_name.begins_with("OutboardDiagonalReturn") or join_name.begins_with("OutboardReturnSill") or join_name.begins_with("HubGlazedWing") or join_name.begins_with("HubLowerGlazingSill")
				# Only the upper seam can be enclosed by the new roof fascia.
				# At sill and standing height require the original glazing.
				var sealed_roof_join:=y>17.60 and (join_name.begins_with("IntegratedBowOverhang")
					or join_name.begins_with("GalleryWalkCanopyReturn") or join_name.begins_with("OutboardReturnCrown")
					or join_name.begins_with("BowWindowHeader") or join_name.begins_with("BowShoulder"))
				check(not join_hit.is_empty() and (glazing_join or sealed_roof_join),
					"no visible or solid seam between diagonal and bow glazing at %s m / %s m"%[z,y])
	for support_body: Node in track.find_children("ExternalRaceTruss*Body*","StaticBody3D",false,false):
		check(support_body.get_child_count()==1 and support_body.get_child(0) is CollisionShape3D,"each structural truss has matching collision")
	check(track.find_children("ExternalRaceTruss*Body*","StaticBody3D",false,false).size()==4,"four structural truss colliders")
	var port_roof:=hub.get_node("ContinuousPortRoofAndGlazedTrainingElevation/PortFlushUpperDeck") as MeshInstance3D
	var normals:PackedVector3Array=port_roof.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var top_faces:=0
	var bottom_faces:=0
	for normal:Vector3 in normals:
		top_faces+=int(normal.y>.95)
		bottom_faces+=int(normal.y<-.95)
	check(top_faces==bottom_faces and top_faces>0,"the port roof is visible from above and below")
	var side_faces:=0
	for normal:Vector3 in normals:
		side_faces+=int(absf(normal.y)<.01)
	check(side_faces==72,"outer perimeter and lift shaft have twelve closed fascia faces")
	check(absf(port_roof.get_aabb().size.y-.24)<.002,"port roof has a 24cm section")
	var port_body:=port_roof.get_parent().get_node("PortFlushUpperDeckBody") as StaticBody3D
	var port_shape:ConcavePolygonShape3D=port_body.get_child(0).shape
	check(port_shape.get_faces().size()==port_roof.mesh.get_faces().size(),"port roof collision matches closed render geometry")
	# The chosen witness is outside the room roofs and the lift aperture.
	var witness:=Vector3(-75.22,hub.PORT_ROOF_Y,-1.67)
	var roof_top_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(hub.to_global(witness+Vector3.UP*.6),hub.to_global(witness-Vector3.UP*.5),1))
	var roof_bottom_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(hub.to_global(witness-Vector3.UP*.5),hub.to_global(witness+Vector3.UP*.6),1))
	check(roof_top_hit.get("collider")==port_body and roof_bottom_hit.get("collider")==port_body,"port roof has solid top and underside")
	check(absf((roof_top_hit.get("position",Vector3.ZERO) as Vector3).y-(roof_bottom_hit.get("position",Vector3.ZERO) as Vector3).y-.24)<.01,"port roof collision thickness matches visible section")
	var observed_floor:=PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(-75.22,19.6,-1.67)),hub.to_global(Vector3(-75.22,18.5,-1.67)),1)
	var reported_roof:=space.intersect_ray(observed_floor)
	check(not reported_roof.is_empty() and String(reported_roof.collider.name).begins_with("PortFlushUpperDeck"),"marked port roof retains its matched visible collision surface")
	var rail:=PhysicsRayQueryParameters3D.create(hub.to_global(Vector3(0,11.7,0)),hub.to_global(Vector3(0,11.7,9)),1,[game.player.get_rid()])
	check(not space.intersect_ray(rail).is_empty(),"bridge side guards against drops")
	if not is_instance_valid(top_station):
		game.free()
		Save.clear([State,State+".rewards"])
		quit(1)
		return
	var top_pose: Transform3D = top_station.global_transform
	var world: Node3D = game.arena.open_world
	check(await _walk_into_lift(game,top_station),"ordinary forward input boards the Meridian lift")
	check(not is_instance_valid(game._surface_workshop),"boarding alone never teleports")
	var old_height: float = game.player.global_position.y
	_press_lift_interact()
	check(game._workshop_transit and not game.arsenal.active,"down trip seals the cabin and blocks combat")
	var stayed_above_while_open := true
	var ride_start := Engine.get_physics_frames()
	var ride_started_usec := Time.get_ticks_usec()
	var exercised_down := false
	for _frame in 240:
		if not game._workshop_transit:
			break
		if not top_station.doors_fully_closed():
			stayed_above_while_open = stayed_above_while_open and absf(game.player.global_position.y-old_height)<.12
		elif not exercised_down:
			exercised_down = await _exercise_lift_controls(game,-1)
		await physics_frame
	check(exercised_down,"ordinary strafe and mouse look work before the cabin opens downstairs")
	check(Engine.get_physics_frames()-ride_start>=3*Engine.physics_ticks_per_second
		or Time.get_ticks_usec()-ride_started_usec>=3000000,"hub descent lasts at least three seconds")
	check(not game._workshop_transit and stayed_above_while_open,"the world changes only behind closed doors")
	check(top_station.global_transform.is_equal_approx(top_pose),"the loading elevator does not move through the terrain")
	var gallery: Node3D = game._surface_workshop
	check(is_instance_valid(gallery),"the shared Workshop loads")
	if not is_instance_valid(gallery):
		game.free()
		Save.clear([State,State+".rewards"])
		quit(1)
		return
	var lower: Node3D = game._workshop_lower_lift
	check(is_instance_valid(lower) and lower.doors_fully_open(),"the destination cabin opens after the room is ready")
	if not is_instance_valid(lower):
		game.free()
		Save.clear([State,State+".rewards"])
		quit(1)
		return
	check(game._workshop_hub_visit and game.playing and game.capture_confirmed and game.player.active,"capture and walking resume after the transfer")
	check(not game._materials_workshop() and gallery.contains_position(game.player.global_position),"the single elevator opens inside the Models gallery")
	check(is_instance_valid(gallery.materials_gallery) and gallery.find_children("UndergroundReturnElevator","Node3D",true,false).size()==1,
		"both galleries share exactly one underground return cabin")
	check(await _walk_workshop_link(game,gallery,true),"ordinary player input walks into Materials without a reload")
	check(game._surface_workshop==gallery and not game._workshop_transit,"passage does not trigger an elevator, a menu, or a new room instance")
	var materials_position: Vector3 = gallery.materials_gallery.global_position
	check(materials_position.y+gallery.SHELL_TOP<world.height_at(world._map(materials_position)),"Materials deck shares the underground level")
	var bank: Vector3 = gallery.bank_landing(3)
	check(gallery.materials_at(bank) and gallery.bank_at(bank)==3,"the existing bank directory lands in the connected Materials room")
	check(await _walk_workshop_link(game,gallery,false),"the same passage walks back to Models")
	var at: Vector2 = world._map(gallery.global_position)
	check(gallery.global_position.y+6.35<world.height_at(at),"the actual gallery is below terrain level")
	var exit_sign := gallery.get_node_or_null("MuseumExitWayfinding") as Label3D
	check(exit_sign!=null and "ELEVATOR" in exit_sign.text,"the return sign points to the covered elevator")
	if exit_sign!=null:
		var bounds: Vector2 = gallery.SignFit.dimensions(exit_sign)
		var area: Vector2 = gallery._exit_wayfinding_area
		check(bounds.x<=area.x+.001 and bounds.y<=area.y+.001,"return sign fits the original sign face")
	var title := gallery.get_node_or_null("BasinSurveyTitle") as Label3D
	var plaque := gallery.get_node_or_null("BasinSurveyPlaque") as MeshInstance3D
	check(title!=null and plaque!=null,"the terrain model uses a fitted physical title")
	if title!=null and plaque!=null:
		var title_extent: Vector2 = SignFit.dimensions(title)
		check(title.text in ["ASHFALL BASIN","BASIN + FRONTIER"],"survey title remains short")
		check(title_extent.x<=1.801 and title_extent.y<=.171 and title.position.y+title_extent.y*.5<.96,"the title stays below the terrain relief")
		check(title.position.z>plaque.position.z+.05 and title.position.z>ModelRoom.MODEL_SPAN*.5,"the title is mounted at the table face")
		check(is_equal_approx(title.visibility_range_end,ModelRoom.SURVEY_TITLE_RANGE),"terrain title fades at its close-inspection distance")
	var names := 0
	var scales := 0
	for node in gallery.get_children():
		var caption := node as Label3D
		if caption==null:
			continue
		if caption.has_meta(&"specimen_name_caption"):
			names+=1
			check(is_equal_approx(caption.visibility_range_end,ModelRoom.SPECIMEN_NAME_RANGE),"exhibit name retains bounded visibility")
		elif caption.has_meta(&"specimen_scale_caption"):
			scales+=1
			check(is_equal_approx(caption.visibility_range_end,ModelRoom.SPECIMEN_SIZE_RANGE),"secondary text appears only at close inspection")
	check(names>0 and names==scales and names==2*gallery._positions.size(),"all exhibits have paired name and scale captions")
	check(not game._save_campaign(false),"museum visit cannot replace campaign save")
	check(await _walk_into_lift(game,lower),"ordinary forward input boards the lower cabin")
	_press_lift_interact()
	check(game._workshop_transit,"lift return takes the player through the enclosed transition")
	ride_start = Engine.get_physics_frames()
	ride_started_usec = Time.get_ticks_usec()
	check(await _exercise_lift_controls(game,1),"ordinary strafe and mouse look work before the cabin opens upstairs")
	check(await _wait_for_lift(game,false),"ascending returns to Meridian, not the title")
	check(Engine.get_physics_frames()-ride_start>=3*Engine.physics_ticks_per_second
		or Time.get_ticks_usec()-ride_started_usec>=3000000,"hub return lasts at least three seconds")
	check(top_station.global_transform.is_equal_approx(top_pose) and top_station.doors_fully_open() and top_station._travel_direction==0,
		"top cabin stays stationary and clears its travel cue before reopening")
	check(game.playing and game.capture_confirmed and not game._workshop_hub_visit and game.current_range==game.ARENA.RangeId.ATRIUM,
		"exit returns to live Atrium")
	var back: Vector3 = top_station.to_local(game.player.global_position)
	check(absf(back.x)<1.79 and absf(back.y)<.32 and back.z>-1.69 and back.z<top_station.FRONT+1.65,
		"return lands safely inside or just in front of the same Meridian elevator")
	for n in 6:
		await physics_frame
	check(not is_instance_valid(game._surface_workshop) and not game._workshop_transit,"return does not retrigger entry")
	var museum_pane := hub.get_node("StarboardPanoramicMuseum/MuseumGalleryGlass") as MeshInstance3D
	var bridge_pane := bridge.get_node("ContinuousTurquoiseGlazing") as MeshInstance3D
	check(museum_pane.material_override==glass and bridge_pane.material_override==glass,
		"the actual museum and skybridge panes share the low-tint material")
	for wear: float in [0.,.5,1.]:
		hub.update_finish_wear(wear)
		var former := Color("#7eb4b34a").lerp(Color("#aab8b958"),wear)
		var neutral := Color("#eeeeee").lerp(Color("#d8d8d8"),wear)
		var current := glass.albedo_color
		check(is_equal_approx(current.a,former.a*.25),
			"clean to weathered glass blends at exactly a quarter of the original strength")
		check(Vector3(current.r,current.g,current.b).is_equal_approx(Vector3(neutral.r,neutral.g,neutral.b))
			and is_equal_approx(glass.roughness,lerpf(.11,.4,wear)),
			"neutral white glazing preserves the polishing response")
	game.free()
	check(not FileAccess.file_exists(State),"no new campaign saved during the navigation check")
	Save.clear([State,State+".rewards"])
	if failures==0:
		print("CRACKSHOT MERIDIAN MUSEUM WALKTHROUGH PASS: one covered lift and a walkable link between both galleries")
	quit(int(failures>0))
