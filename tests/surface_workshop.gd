extends SceneTree

const WORKSHOP := preload("res://scripts/surface_workshop.gd")
const CATALOG := preload("res://scripts/surface_catalog.gd")
const PLAYER := preload("res://scripts/player.gd")
var errors := 0

func _initialize() -> void:
	call_deferred("_run")

func expect(passed: bool, reason: String) -> void:
	if not passed:
		errors += 1
		printerr("CRACKSHOT SURFACE WORKSHOP FAIL: ",reason)

func hit(room: Node3D, a: Vector3, b: Vector3, ignore: Array[RID] = []) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(room.to_global(a),room.to_global(b),1,ignore)
	return room.get_world_3d().direct_space_state.intersect_ray(ray)

func _verify_caption_refit() -> void:
	var sign := Label3D.new()
	sign.font_size=40
	sign.outline_size=5
	sign.pixel_size=.012
	sign.text="ATRIUM"
	var original := sign.pixel_size
	var natural: Vector2 = WORKSHOP.SignFit.dimensions(sign)
	var space := natural*1.10
	WORKSHOP.SignFit.fit(sign,space)
	expect(is_equal_approx(sign.pixel_size,original),"short text keeps its authored scale")
	sign.text="A MUCH LONGER MUSEUM DIRECTION / RETURN THROUGH THE ENTRANCE"
	WORKSHOP.SignFit.fit(sign,space)
	var fitted := sign.pixel_size
	var long_extent: Vector2 = WORKSHOP.SignFit.dimensions(sign)
	expect(fitted<original and long_extent.x<=space.x+.001 and long_extent.y<=space.y+.001,"long text fits both outlined bounds")
	WORKSHOP.SignFit.fit(sign,space)
	expect(is_equal_approx(sign.pixel_size,fitted),"identical refits do not accumulate shrinkage")
	sign.text="ATRIUM"
	WORKSHOP.SignFit.fit(sign,space)
	expect(is_equal_approx(sign.pixel_size,original),"short replacement restores the authored scale")
	sign.text="UPPER\nLOWER"
	var multi_space := Vector2(8.0,.25)
	WORKSHOP.SignFit.fit(sign,multi_space)
	var multi_extent: Vector2 = WORKSHOP.SignFit.dimensions(sign)
	expect(multi_extent.y<=multi_space.y+.001,"multiline caption fits the height including its outline")
	var before_invalid := sign.pixel_size
	WORKSHOP.SignFit.fit(sign,Vector2.ZERO)
	expect(is_equal_approx(sign.pixel_size,before_invalid),"invalid bounds do not zero the label scale")
	WORKSHOP.SignFit.fit(sign,Vector2.INF)
	expect(is_equal_approx(sign.pixel_size,before_invalid),"nonfinite bounds do not change the label")
	WORKSHOP.SignFit.fit(sign,Vector2(8.0,8.0))
	expect(is_equal_approx(sign.pixel_size,original),"a larger panel restores scale but never enlarges beyond it")
	sign.free()

func _run() -> void:
	_verify_caption_refit()
	var surface_code: String = preload("res://shaders/surface_workshop.gdshader").code
	expect(surface_code.contains("dFdx(display_world)") and surface_code.contains("dFdy(display_world)") and surface_code.contains("dFdx(UV)") and surface_code.contains("dFdy(UV)"),"workshop differentiates continuous coordinates before selecting the face")
	expect(not surface_code.contains("dFdx(uv)") and not surface_code.contains("dFdy(uv)"),"projection seams cannot inflate atlas mip footprints")
	var room: Node3D = WORKSHOP.new()
	root.add_child(room)
	await physics_frame
	await physics_frame
	expect(room._built,"workshop built from the live catalog")
	expect(room._physical_count==160,"exactly two physical contacts per finish")
	expect(room._stations.size()==CATALOG.IDS.size() and CATALOG.IDS.size()==80,"all 80 approved finishes")
	expect(room._visual_batches.size()==4,"two visual batches plus two emissive batches")
	var count := 0
	for batch: MultiMeshInstance3D in room._visual_batches:
		count += batch.multimesh.instance_count
		expect(batch.multimesh.use_custom_data and batch.multimesh.mesh.material.get_shader_parameter(&"surface_instanced_id")==true,
			"atlas and collider IDs are selected together")
	expect(count==66,"ninety-four relief faces replace their flat atlas representations")
	expect(not WORKSHOP.MASONRY.has_floor(&"emberglass_aggregate") and not WORKSHOP.MASONRY.has_wall(&"emberglass_aggregate"),
		"emissive emberglass stays in its dedicated shader batch")
	for key: StringName in [&"lava_basalt_rafts",&"lava_ember_crust",&"lava_ropey_flow"]:
		expect(not WORKSHOP.MASONRY.has_floor(key) and not WORKSHOP.MASONRY.has_wall(key),
			"emissive lava stays out of non-emissive relief: "+String(key))
	var detail := room.get_node("MasonryDetail") as MeshInstance3D
	expect(detail!=null and detail.mesh.get_surface_count()==1 and detail.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"ninety-four relief faces share a single non-shadow-casting mesh surface")
	var geometry := detail.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = geometry[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = geometry[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = geometry[Mesh.ARRAY_INDEX]
	var grain_ids: PackedVector2Array = geometry[Mesh.ARRAY_TEX_UV]
	expect(grain_ids.size()==vertices.size(),"each relief vertex retains a baked grain slot")
	var timber_profiles := {}
	var authored_faces := 0
	var authored_slots := {}
	expect(indices.size()>50000 and indices.size()<180000 and vertices.size()<indices.size() and vertices.size()==normals.size(),
		"shared indexed mesh, with hard limit on both world geometry and collision budget")
	var relief_faces := 0
	for sample: Dictionary in room._stations:
		var stone := WORKSHOP.MASONRY.has_floor(sample.key)
		for floor_face: bool in [true,false]:
			if not (stone if floor_face else WORKSHOP.MASONRY.has_wall(sample.key)):
				continue
			relief_faces += 1
			var center: Vector3 = sample.pad if floor_face else sample.wall
			var dims: Vector3 = WORKSHOP.PAD_SIZE if floor_face else WORKSHOP.WALL_SIZE
			var axis := Vector3.UP if floor_face else Vector3.BACK
			var plane := (center+dims*.5).dot(axis)
			var joint_depth := WORKSHOP.MASONRY.FLOOR_DEPTH if floor_face else WORKSHOP.MASONRY.WALL_DEPTH
			var recessed := 0
			var beveled := 0
			var expected_grain := WORKSHOP.MASONRY.grain_id(sample.key)
			var expected_wood := WORKSHOP.MASONRY.timber_profile(sample.key)
			var matching_wood := 0
			var wrong_wood := 0
			var matching_grain := 0
			var wrong_grain := 0
			for j: int in range(vertices.size()):
				var loc := (vertices[j]-center).abs()
				if loc.x>dims.x*.5+.0001 or loc.y>dims.y*.5+.0001 or loc.z>dims.z*.5+.0001:
					continue
				var depth := plane-vertices[j].dot(axis)
				recessed += int(absf(depth-joint_depth)<.001)
				var alignment := normals[j].dot(axis)
				beveled += int(depth>=-.0001 and depth<joint_depth-.001 and alignment>.07 and alignment<.98)
				if depth>=-.0001 and depth<joint_depth-.001 and alignment>.07 and grain_ids.size()==vertices.size():
					if is_equal_approx(grain_ids[j].y,float(expected_wood)):
						matching_wood+=1
					else:
						wrong_wood+=1
					if is_equal_approx(grain_ids[j].x,float(expected_grain+1)):
						matching_grain+=1
					else:
						wrong_grain+=1
				if floor_face and absf(depth-joint_depth)<.001:
					expect(vertices[j].y>.008,"floor grout stays clear of underlying walkway geometry")
			expect(recessed>50 and beveled>50,"recessed joints and bevel geometry for %s %s" % [sample.key,"floor" if floor_face else "wall"])
			expect(matching_grain>50 and wrong_grain==0,"exposed geometry uses the assigned material grain: "+String(sample.key))
			expect(matching_wood>50 and wrong_wood==0,"exposed relief preserves assigned timber profile")
			if expected_wood>0:
				timber_profiles[expected_wood]=true
			if sample.key in WORKSHOP.MASONRY.AUTHORED_GRAIN:
				authored_faces+=1
				authored_slots[expected_grain]=true
	expect(timber_profiles.size()==8,"all eight timber finishes use distinct baked grain profiles")
	for key: StringName in [&"parquet_staggered",&"end_grain",&"parquet_diagonal",&"slate_shingles",&"terracotta_roof",&"solar_cell_grid",&"ribbed_rubber"]:
		expect(WORKSHOP.MASONRY.has_floor(key) and WORKSHOP.MASONRY.has_wall(key),"paired physical relief: "+String(key))
	# Compare the exact v256 topology budget. Coplanar bevel normals
	# should now share vertices without deleting a single triangle.
	expect(indices.size()==173502,"relief optimization preserves all v256 triangle indices")
	expect(vertices.size()<148790,"coplanar relief faces share more vertices than v256")
	var normal_mismatches := 0
	for i in range(0,indices.size(),3):
		var a: int = indices[i]
		var b: int = indices[i+1]
		var c: int = indices[i+2]
		var normal := (vertices[c]-vertices[a]).cross(vertices[b]-vertices[a]).normalized()
		if minf(normal.dot(normals[a]),minf(normal.dot(normals[b]),normal.dot(normals[c])))<.995:
			normal_mismatches+=1
	expect(normal_mismatches==0,"all relief triangle normals retain the authored face orientation")
	print("MATERIAL RELIEF BUDGET: ",vertices.size()," vertices; ",indices.size()," indices")
	expect(relief_faces==94,"all ninety-four relief faces are checked individually")
	expect(authored_faces==38 and authored_slots.size()==19,"nineteen continuous finishes retain their unique atlas grain")
	for key: StringName in [&"cobble_dry",&"cobble_mossed"]:
		expect(WORKSHOP.MASONRY.has_floor(key) and WORKSHOP.MASONRY.has_wall(key),
			"cobbles use matching stone geometry on both faces: "+String(key))
		expect(WORKSHOP.MASONRY.grain_id(key)==CATALOG.id(&"concrete"),
			"physical stone joints do not get a second printed joint pattern")
	expect(WORKSHOP.MASONRY._cobble_bed(&"cobble_mossed").g>WORKSHOP.MASONRY._cobble_bed(&"cobble_mossed").r,
		"mossed cobble joints have a green finish")
	for key: StringName in [&"salt_pan",&"volcanic_scoria",&"verdigris_pumice",&"snowy_rock",&"tar_shale"]:
		expect(WORKSHOP.MASONRY.has_floor(key) and WORKSHOP.MASONRY.has_wall(key),"mineral specimen has recessed relief on both faces: "+String(key))
	expect(WORKSHOP.MASONRY.has_floor(&"terrazzo") and WORKSHOP.MASONRY.has_wall(&"terrazzo"),"terrazzo has consistent floor and wall relief")
	for key: StringName in [&"fractured_rock",&"cracked_iron_clay",&"sheared_sandstone",&"shale_gravel"]:
		expect(WORKSHOP.MASONRY.has_floor(key) and WORKSHOP.MASONRY.has_wall(key),"mineral relief is consistent on both faces: "+String(key))
	for key: StringName in [&"charred_wood",&"fractured_rock",&"cracked_iron_clay",&"sheared_sandstone",&"shale_gravel"]:
		expect(WORKSHOP.MASONRY.has_floor(key),"added floor has physical-looking bevel geometry: "+String(key))
	for key: StringName in [&"layered_rock",&"veined_stone",&"verdigris_copper",&"patinated_bronze",&"hammered_nickel"]:
		expect(WORKSHOP.MASONRY.has_floor(key) and WORKSHOP.MASONRY.has_wall(key),"new finish has relief on both contact faces: "+String(key))
	var arrival_title := room.get_node("MuseumArrivalTitle") as Label3D
	var arrival_extent: Vector2 = WORKSHOP.SignFit.dimensions(arrival_title)
	var first_back := room.get_node("BankDirectoryBack0") as MeshInstance3D
	expect(arrival_title.position.y-arrival_extent.y*.5>first_back.position.y+(first_back.mesh as BoxMesh).size.y*.5+.1,
		"entrance title clears the first bank directory instead of overlapping")
	for bank in WORKSHOP.ROW_COUNTS.size():
		var directory := room.get_node("BankDirectory%d"%bank) as Label3D
		var reverse := room.get_node("BankDirectoryReverse%d"%bank) as Label3D
		var backing := room.get_node("BankDirectoryBack%d"%bank) as MeshInstance3D
		var backing_size: Vector3 = (backing.mesh as BoxMesh).size
		expect(directory.text==reverse.text and directory.basis.z.dot(reverse.basis.z)<-.99,
			"both travel directions see matching upright bank information")
		expect(directory.position.z>backing.position.z+backing_size.z*.5 and reverse.position.z<backing.position.z-backing_size.z*.5,
			"both directory faces stand clear of the backing")
		expect(directory.visibility_range_end>WORKSHOP.SIDE_AISLE_X+2.0 and reverse.visibility_range_end==directory.visibility_range_end,
			"directory remains visible from either bypass aisle")
		expect(backing.material_override.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED and room.get_node_or_null("BankDirectoryBack%dBody"%bank)==null,
			"directory backing maintains contrast without blocking the aisle")
		var area: Vector2 = directory.get_meta(&"sign_safe_area")
		var text_size: Vector2 = WORKSHOP.SignFit.dimensions(directory)
		expect(text_size.x<=area.x+.001 and text_size.y<=area.y+.001,"bank directory fits visible area")
		expect(room.get_node("BankCrossGuide%d"%bank) is MeshInstance3D,"bank has a neutral navigation strip")
	for side: float in [-1.,1.]:
		expect(room.get_node_or_null("BankAisleGuide"+str(int(side))) is MeshInstance3D,"continuous visible aisle guide")
		for offset: float in [-.24,0.,.24]:
			var x := side*WORKSHOP.SIDE_AISLE_X+offset
			expect(hit(room,Vector3(x,1.,WORKSHOP.NEAR_END-.5),Vector3(x,1.,WORKSHOP.FAR_END+.5)).is_empty(),"aisle remains clear alongside all sample banks")
	for child in room.get_children():
		if child is Label3D and child.has_meta(&"sign_safe_area"):
			var area: Vector2 = child.get_meta(&"sign_safe_area")
			var extent: Vector2 = WORKSHOP.SignFit.dimensions(child)
			expect(extent.x<=area.x+.001 and extent.y<=area.y+.001,"bounded hall sign: "+child.text)
	expect(room.contains_position(room.entry_position()),"spawn is inside the local shell")
	expect(not room.contains_position(room.to_global(Vector3(0.,7.,0.))),"ceiling is the room limit")
	var entrance_scope := hit(room,WORKSHOP.ENTRY+Vector3.UP,WORKSHOP.ENTRY-Vector3.UP)
	expect(not entrance_scope.is_empty() and not entrance_scope.collider.has_meta(WORKSHOP.CONTACT_SURFACE),"entry is on neutral passage")
	var corners := [
		[Vector3(23.,2.25,0.),Vector3(24.,2.25,0.)],
		[Vector3(-23.,2.25,0.),Vector3(-24.,2.25,0.)],
		[Vector3(0.,2.25,29.),Vector3(0.,2.25,30.)],
		[Vector3(0.,2.25,WORKSHOP.FAR_END+.2),Vector3(0.,2.25,WORKSHOP.FAR_END-.6)],
		[Vector3(0.,6.15,0.),Vector3(0.,6.8,0.)],
	]
	for checks: Array in corners:
		expect(not hit(room,checks[0],checks[1]).is_empty(),"floor, sides and ceiling form a closed safe shell")
	for id in range(room._stations.size()):
		var station: Dictionary = room._stations[id]
		var pad: Vector3 = station.pad
		var wall: Vector3 = station.wall
		var support := hit(room,pad+Vector3.UP*.42,pad-Vector3.UP*.34)
		var climb := hit(room,wall+Vector3.BACK*1.1,wall-Vector3.BACK*.28)
		var summit := hit(room,wall+Vector3.UP*2.1,wall+Vector3.UP*1.45)
		expect(not support.is_empty() and support.collider.get_meta(WORKSHOP.CONTACT_SURFACE,-1)==id,
			"walkable material %s" % CATALOG.IDS[id])
		expect(not climb.is_empty() and climb.collider.get_meta(WORKSHOP.CONTACT_SURFACE,-1)==id and (climb.normal as Vector3).z>.95,
			"climbable material %s" % CATALOG.IDS[id])
		expect(not summit.is_empty() and summit.collider.get_meta(WORKSHOP.CONTACT_SURFACE,-1)==id and (summit.normal as Vector3).y>.95,
			"solid landing material %s" % CATALOG.IDS[id])
		expect(room.surface_id_at(room.to_global(pad+Vector3.UP*.22))==id,
			"position offers the corresponding specimen label")
		var pre_wall := wall+Vector3.BACK*1.1
		var gap := hit(room,pre_wall,pre_wall+Vector3.UP*.9)
		expect(gap.is_empty(),"standing clearance near wall %s" % CATALOG.IDS[id])
	for action: StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"sprint",&"crouch",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var pl: CharacterBody3D = PLAYER.new()
	root.add_child(pl)
	var real: Dictionary = room._stations[0]
	var at_pad: Vector3 = real.pad
	var at_wall: Vector3 = real.wall
	pl.relocate_player(room.to_global(Vector3(at_pad.x,0.11,at_pad.z+2.53)))
	for tick in range(14):
		await physics_frame
	expect(pl.is_on_floor(),"real player settles onto the neutral walkway")
	Input.action_press(&"move_forward")
	for tick in range(23):
		await physics_frame
	Input.action_release(&"move_forward")
	expect(absf(pl.global_position.z-room.to_global(at_pad).z)<1.19 and pl.is_on_floor(),
		"the real player can walk from the neutral path onto the slightly raised pad")
	pl.relocate_player(room.to_global(Vector3(at_wall.x,0.6,at_wall.z+WORKSHOP.WALL_SIZE.z*.5+PLAYER.BODY_RADIUS+.06)))
	expect(pl._wall_climb_normal(Vector3.FORWARD).z>.95,"real player validates a sample's climb capsule contact")
	var grounded_start := room.to_global(Vector3(at_wall.x,0.10,at_wall.z+WORKSHOP.WALL_SIZE.z*.5+PLAYER.BODY_RADIUS+.08))
	pl.relocate_player(grounded_start)
	for tick in range(14):
		await physics_frame
	Input.action_press(&"jump")
	Input.action_press(&"move_forward")
	var climbed := false
	var climbed_top := false
	for tick in range(82):
		await physics_frame
		climbed = climbed or pl.is_wall_climbing
		if pl.is_mantling or pl.global_position.y>=room.global_position.y+WORKSHOP.WALL_SIZE.y-.04:
			climbed_top = true
			break
	Input.action_release(&"move_forward")
	Input.action_release(&"jump")
	expect(climbed and climbed_top,"jump + hold reaches the top of an actual workshop climbing surface")
	# The exact reported pose was on Step05 (Mineral brick). Across several
	# grout lines both shoes and weapon rays still share the original plane.
	var brick_id := CATALOG.id(&"brick_mineral")
	var marked := Vector3(-1.15,.24,21.34)
	for offset: float in [0.,.21,.42,.63,.84]:
		var p := marked+Vector3.RIGHT*offset
		var sample_hit := hit(room,p,p-Vector3.UP*.70,[pl.get_rid()])
		expect(not sample_hit.is_empty() and sample_hit.collider.get_meta(WORKSHOP.CONTACT_SURFACE,-1)==brick_id
			and absf(sample_hit.position.y-room.to_global(Vector3.UP*.035).y)<.002,
			"the marked mineral pavers still hold a smooth, continuous physical plane")
	var mineral_pad: Vector3 = room._stations[brick_id].pad
	pl.relocate_player(room.to_global(Vector3(mineral_pad.x,.11,mineral_pad.z+2.53)))
	for tick in 15:
		await physics_frame
	Input.action_press(&"move_forward")
	for tick in 25:
		await physics_frame
	Input.action_release(&"move_forward")
	expect(pl.is_on_floor() and room.surface_id_at(pl.global_position)==brick_id,
		"real player walks off the neutral deck and across the mineral pavers")
	pl.queue_free()
	room.queue_free()
	await process_frame
	if errors==0:
		print("CRACKSHOT SURFACE WORKSHOP PASS: 80 actual floor, wall, and summit contacts; enclosed shell, four atlas batches and ninety-four true relief faces")
	quit(1 if errors>0 else 0)
