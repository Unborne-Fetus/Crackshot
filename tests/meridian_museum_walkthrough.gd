extends SceneTree
const Game := preload("res://main.tscn")
const Save := preload("res://scripts/campaign_save.gd")
const Quarters := preload("res://scripts/meridian_quarters.gd")
const Museum := preload("res://scripts/meridian_museum.gd")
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

func _walk_until(game: Node3D, inside: bool, limit: int) -> bool:
	Input.action_press(&"move_forward")
	for i in limit:
		await physics_frame
		if is_instance_valid(game._surface_workshop)==inside:
			Input.action_release(&"move_forward")
			return true
	Input.action_release(&"move_forward")
	return false

func _run() -> void:
	Save.clear([State,State+".rewards"])
	var game: Node3D = Game.instantiate()
	game.campaign_save_path = State
	game.reward_save_path = State+".rewards"
	root.add_child(game)
	await process_frame
	var rooms: Node3D = game._crew_quarters()
	for sample: Vector3 in [Vector3.ZERO,Vector3(0,2,4),Vector3(3,-2,4),Vector3(-3,0,4),Vector3(2,1,-5),Vector3(-2,-1,-5),Vector3(0,0,20),Vector3(20,0,20),Vector3(-20,0,20),Vector3(0,10,-20)]:
		var expected := Vector3(sample.x,0.,maxf(0.,sample.z)).limit_length(11.)
		check((rooms.global_basis.inverse()*rooms.museum_return_motion(sample)).is_equal_approx(expected),"doorway motion preserves sideways speed and bounds forward speed")
	game._start(false)
	game._apply_capture_state(1.,true)
	var bridge := rooms.get_parent().get_node_or_null("TwinKeelSkybridge") as Node3D
	check(bridge!=null,"the existing covered skybridge is present")
	if bridge!=null:
		var original_count := 0
		for part: String in ["ContinuousWalkDeck","SealedBridgeCanopy","SolidSteelKneeWalls","GlazedSidePanels"]:
			var front := bridge.get_node(part) as MeshInstance3D
			var arrays: Array = front.mesh.surface_get_arrays(0)
			var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			original_count+=p.size()
			var back := bridge.get_node_or_null(part+"ReverseFace") as MeshInstance3D
			if part=="GlazedSidePanels":
				check(back==null,"transparent glass remains a single double-sided draw surface")
				continue
			check(back!=null,"opaque bridge surface has a reverse render face: "+part)
			if back==null:
				continue
			var rear: Array = back.mesh.surface_get_arrays(0)
			var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var q: PackedVector3Array = rear[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = rear[Mesh.ARRAY_NORMAL]
			var vv: PackedVector2Array = rear[Mesh.ARRAY_TEX_UV]
			var same := p.size()==q.size() and n.size()==nn.size() and uv.size()==vv.size()
			if same:
				for i in range(0,p.size(),3):
					for j in 3:
						var k: int = [0,2,1][j]
						same = same and p[i+k].is_equal_approx(q[i+j]) and n[i+k].dot(nn[i+j])<-.99 and uv[i+k].is_equal_approx(vv[i+j])
			check(same,"reverse triangles retain exact position and UV with inverted normals: "+part)
			check(back.material_override==front.material_override and back.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"reverse face reuses the opaque finish and adds no shadow caster")
		var collision_body := bridge.get_node("SkybridgeCollision") as StaticBody3D
		var collider := collision_body.get_child(0) as CollisionShape3D
		check(collision_body.get_child_count()==1 and (collider.shape as ConcavePolygonShape3D).get_faces().size()==original_count,"bridge retains the original single collision mesh and face count")
	var links := rooms.get_parent().get_node_or_null("MeridianLayoutLinks") as Node3D
	check(links!=null,"covered port and starboard links exist")
	if links!=null:
		for label: String in ["TrainingAccess","MuseumAccess"]:
			var route: Array = LINKS.PORT if label=="TrainingAccess" else LINKS.STARBOARD
			var inner := links.get_node(label+"/InteriorShell") as MeshInstance3D
			var outer := links.get_node(label+"/ExteriorShell") as MeshInstance3D
			var deck := links.get_node(label+"/WalkDeck") as MeshInstance3D
			var underside := links.get_node(label+"/DeckUnderside") as MeshInstance3D
			var lower_normals: PackedVector3Array = underside.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
			check(lower_normals.size()==(route.size()-1)*6 and underside.material_override==deck.material_override,"deck underside has identical coverage and shared finish")
			check(underside.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and outer.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"reverse corridor render meshes do not duplicate shadow casters")
			var normals: PackedVector3Array = inner.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
			var outer_normals: PackedVector3Array = outer.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
			var deck_normals: PackedVector3Array = deck.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
			check(normals.size()==(route.size()-1)*18 and outer_normals.size()==normals.size(),"both sides of each shell retain all original wall and ceiling triangles")
			for i in route.size()-1:
				var side := LINKS._side(route[i],route[i+1])
				check(normals[i*18].dot(Vector3.DOWN)>.99 and deck_normals[i*6].dot(Vector3.UP)>.99,"ceiling and floor face the walkable corridor")
				check(lower_normals[i*6].dot(Vector3.DOWN)>.99,"outside underside faces toward the ground")
				check(normals[i*18+6].dot(side)>.25 and normals[i*18+12].dot(-side)>.25,"both walls face inward along each mitered segment")
				for j in [0,6,12]:
					check(normals[i*18+j].dot(outer_normals[i*18+j])<-.99,"outside shell has the opposite normal")
			var body := inner.get_parent()
			var hits := 0
			for child: Node in body.get_children():
				if child is CollisionShape3D:
					hits+=1
			check(hits==2,"exterior rendering does not duplicate physical collision")
		for name_: String in ["PortTrainingAtriumReturn","StarboardMuseumAtriumReturn"]:
			var sign_ := links.get_node(name_) as Label3D
			var plaque := links.get_node(name_+"Plaque") as MeshInstance3D
			var hanger := links.get_node(name_+"Hanger") as MeshInstance3D
			var measured := SignFit.dimensions(sign_)
			check(measured.x<=LINKS.RETURN_SIGN_AREA.x+.001 and measured.y<=LINKS.RETURN_SIGN_AREA.y+.001,"return title stays inside its physical sign")
			check(plaque.position.y-(plaque.mesh as BoxMesh).size.y*.5>11.4 and hanger.position.y+(hanger.mesh as BoxMesh).size.y*.5>=12.0,"return plaque has walking clearance and a roof attachment")
	var hall := rooms.get_parent().get_node_or_null("MeridianMuseumHall") as Node3D
	check(hall!=null,"one starboard hall contains both original museum doors")
	if hall!=null:
		var profiles := {"ContinuousDeck": &"terrazzo", "ContinuousRoof": &"galvanized", "AftElevationPlinth": &"meridian_enamel", "AftElevationFascia": &"meridian_steel", "FrontMuseumSignFrame": &"milled_steel", "FrontMuseumSignFace": &"hammered_nickel"}
		for part: String in profiles:
			var piece := hall.get_node_or_null(part) as MeshInstance3D
			var finish := piece.material_override as ShaderMaterial if piece!=null else null
			check(finish!=null and int(finish.get_shader_parameter(&"surface_material_id"))==SURFACES.id(profiles[part]),"museum surface uses intended atlas profile: "+part)
		var mesh_by_size := {}
		var instances := 0
		for part: Node in hall.get_children():
			if part is MeshInstance3D and part.mesh is BoxMesh:
				var size: Vector3 = part.mesh.size
				instances+=1
				if mesh_by_size.has(size):
					check(part.mesh==mesh_by_size[size],"identical museum boxes share immutable mesh resources")
				else:
					mesh_by_size[size]=part.mesh
		check(mesh_by_size.size()<instances and mesh_by_size.size()==hall._box_meshes.size(),"repeated museum fittings no longer allocate duplicate mesh resources")
		var shape_by_size := {}
		for child: Node in hall.get_node("MuseumHallCollision").get_children():
			if child is CollisionShape3D and child.shape is BoxShape3D:
				var size: Vector3 = child.shape.size
				if shape_by_size.has(size):
					check(child.shape==shape_by_size[size],"matching solid boxes share shape resources")
				else:
					shape_by_size[size]=child.shape
		check(shape_by_size.size()==hall._box_shapes.size(),"all original collider sizes remain represented")
		var housing_count := 0
		var bezel_count := 0
		for node: Node in hall.get_children():
			if node is MeshInstance3D and String(node.name).begins_with("GalleryLightHousing"):
				housing_count+=1
				check(node.material_override==hall._rim and (node.mesh as BoxMesh).size.is_equal_approx(Vector3(8.18,.11,.25)),"each ceiling lens has a fitted metal housing")
			if node is MeshInstance3D and String(node.name).begins_with("ExhibitLaneBezel"):
				bezel_count+=1
				check(node.material_override==hall._rim and (node.mesh as BoxMesh).size.y<=.0101,"lane trim remains low and uses the shared finish")
		check(housing_count==9 and bezel_count==4,"all original gallery light and lane fixtures have fitted surrounds")
		var glass := hall.get_node("AftElevationGlass") as MeshInstance3D
		var light := hall.get_node("GalleryLightStrip") as MeshInstance3D
		check((glass.material_override as StandardMaterial3D).transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and (light.material_override as StandardMaterial3D).emission_enabled,"existing glazing and emissive lenses retain their original rendering modes")
		for title: String in ["FrontMuseumSign","WestMuseumSign"]:
			var sign := hall.get_node_or_null(title) as Label3D
			var frame := hall.get_node_or_null(title+"Frame") as MeshInstance3D
			var face := hall.get_node_or_null(title+"Face") as MeshInstance3D
			check(sign!=null and frame!=null and face!=null,"each exterior museum title has a physical plaque")
			if sign==null or frame==null or face==null:
				continue
			var outward := Vector3.BACK.rotated(Vector3.UP,sign.rotation.y)
			var measured := SignFit.dimensions(sign)
			check(measured.x<=Museum.SIGN_SAFE_AREA.x+.001 and measured.y<=Museum.SIGN_SAFE_AREA.y+.001,"museum title fits its framed face")
			check(not sign.double_sided and is_equal_approx((sign.position-face.position).dot(outward),.039),"text is outward-facing and just clear of the face")
			check((face.position-frame.position).is_equal_approx(outward*.065),"face and trim remain centered on the lintel")
			var size: Vector3 = (frame.mesh as BoxMesh).size
			check(is_equal_approx(maxf(size.x,size.z),Museum.SIGN_PLATE_SIZE.x) and is_equal_approx(size.y,Museum.SIGN_PLATE_SIZE.y),"plaque retains its bounded lintel dimensions")
		var test_space := hall.get_world_3d().direct_space_state
		var exclude: Array[RID] = [game.player.get_rid()]
		for route: Array in [
			[Vector3(90,10,-38),Vector3(103,10,-38)],
			[Vector3(109.5,10,-23.6),Vector3(109.5,10,-30.)],
			[Vector3(106,10,-49),Vector3(136,10,-49)],
		]:
			var clear := PhysicsRayQueryParameters3D.create(hall.to_global(route[0]),hall.to_global(route[1]),1,exclude)
			check(test_space.intersect_ray(clear).is_empty(),"museum approaches and shared interior are free of hull collision")
		var rail := PhysicsRayQueryParameters3D.create(hall.to_global(Vector3(109.5,9.7,-24)),hall.to_global(Vector3(109.5,9.7,-21)),1,exclude)
		check(not test_space.intersect_ray(rail).is_empty(),"front overlook is guarded against drops")
	for i in 2:
		var marker: Vector3 = Quarters.MUSEUM_ENTRANCES[i]
		var toe: Vector3 = rooms.to_global(marker+Vector3(0,.08,1.36))
		game.player.relocate_player(toe)
		game.player.active = true
		game.player.rotation.y = rooms.global_rotation.y
		game.player._reset_view_samples()
		game._sync_zone()
		await physics_frame
		await physics_frame
		var far: Vector3 = rooms.to_global(marker+Vector3(0,1.00,-2.39))
		var path := PhysicsRayQueryParameters3D.create(toe+Vector3.UP*.92,far,1,[game.player.get_rid()])
		check(rooms.get_world_3d().direct_space_state.intersect_ray(path).is_empty(),"museum arch is physically open for %s"%i)
		check(game._museum_crossing()==-1 and not is_instance_valid(game._surface_workshop),"approach doesn't open a menu or transfer from the atrium")
		check(await _walk_until(game,true,115),"ordinary forward input enters museum %s without Interact"%i)
		var gallery: Node3D = game._surface_workshop
		if not is_instance_valid(gallery):
			continue
		check(game._workshop_hub_visit and game.playing and game.capture_confirmed and game.player.active,"capture and walking remain active through the entrance")
		check(game._materials_workshop()==(i==0) and gallery.contains_position(game.player.global_position),"entered the intended physical gallery")
		var exit_sign := gallery.get_node_or_null("MuseumExitWayfinding") as Label3D
		check(exit_sign!=null and exit_sign.text=="ATRIUM / WALK BACK THROUGH ENTRANCE",
			"hub entrance shows the physical return route instead of pause-only instructions")
		if exit_sign!=null:
			var bounds: Vector2 = gallery.SignFit.dimensions(exit_sign)
			var area: Vector2 = gallery._exit_wayfinding_area
			check(bounds.x<=area.x+.001 and bounds.y<=area.y+.001,"return sign fits the original sign face")
		check(not game._save_campaign(false),"museum visit cannot replace campaign save")
		game.player.rotation.y = PI
		game.player._pitch = -.19 if i==0 else .17
		game.player._head.rotation.x = game.player._pitch
		var expected_pitch: float = game.player._pitch
		game.player.velocity = Vector3.ZERO
		game.player._reset_view_samples()
		check(await _walk_until(game,false,115),"walking back through the matching alcove returns without Interact")
		check(is_equal_approx(game.player._pitch,expected_pitch),"return preserves view pitch through each doorway")
		check(absf(angle_difference(game.player.rotation.y,rooms.global_rotation.y+PI))<.001,"return maintains doorway-relative facing")
		check(game.playing and game.capture_confirmed and not game._workshop_hub_visit and game.current_range==game.ARENA.RangeId.ATRIUM,
			"exit returns to live Atrium")
		check(game.player.global_position.distance_to(rooms.museum_return_feet(i))<.35,"return matches the entrance used")
		for n in 6:
			await physics_frame
		check(not is_instance_valid(game._surface_workshop),"return does not retrigger entry")
	game.free()
	check(not FileAccess.file_exists(State),"no new campaign saved during the navigation check")
	Save.clear([State,State+".rewards"])
	if failures==0:
		print("CRACKSHOT MERIDIAN MUSEUM WALKTHROUGH PASS: physical doors removed, both directions need only normal walking")
	quit(int(failures>0))
