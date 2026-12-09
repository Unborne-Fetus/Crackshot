extends SceneTree

const Game = preload("res://main.tscn")
const Room = preload("res://scripts/workshop_model_room.gd")
const DisplayScale := preload("res://scripts/workshop_display_scale.gd")
const Save = preload("res://scripts/campaign_save.gd")
const Fauna = preload("res://scripts/basin_fauna_actor.gd")
const FaunaSpecies = preload("res://scripts/basin_fauna_species.gd")
const DISPLAY_TOTAL := 128
const State := "user://qa_workshop_gallery.cfg"

func _initialize() -> void:
	call_deferred("_run")

func _check_preview_tints() -> void:
	var body := ShaderMaterial.new()
	body.shader = preload("res://shaders/motorcycle_body_finish.gdshader")
	body.set_shader_parameter(&"sugilite",true)
	assert(Room.PreviewBake.surface_tint(body)==Color("#642077"))
	body.set_shader_parameter(&"sugilite",false)
	assert(Room.PreviewBake.surface_tint(body)==Color("#ad7555"))
	var rosewood := ShaderMaterial.new()
	rosewood.shader = preload("res://shaders/motorcycle_rosewood.gdshader")
	assert(Room.PreviewBake.surface_tint(rosewood)==Color("#773729"))
	var pyrite := ShaderMaterial.new()
	pyrite.shader = preload("res://shaders/motorcycle_pyrite.gdshader")
	assert(Room.PreviewBake.surface_tint(pyrite)==Color("#b6a06f"))
	var standard := StandardMaterial3D.new()
	standard.albedo_color = Color(.2,.4,.6,.5)
	assert(Room.PreviewBake.surface_tint(standard).is_equal_approx(Color(.2,.4,.6,1.0)))
	standard.set_meta(&"workshop_bake_tint",Color("#d4ad75"))
	assert(Room.PreviewBake.surface_tint(standard)==Color("#d4ad75"))
	assert(Room.PreviewBake.surface_tint(null)==Color("#879aa4"))
	var custom := ShaderMaterial.new()
	custom.shader = Shader.new()
	custom.shader.code = "shader_type spatial; uniform vec4 pigment : source_color = vec4(1.0); void fragment() { ALBEDO = pigment.rgb; }"
	custom.set_shader_parameter(&"pigment",Color("#83bd60"))
	assert(Room.PreviewBake.surface_tint(custom).is_equal_approx(Color("#83bd60")))

func _check_preview_budget() -> void:
	var points := PackedVector3Array()
	var pigments := PackedColorArray()
	var budget: int = Room.PreviewBake.TARGET
	# Each separated triangle lands in three independent voxels; no
	# degeneracy or duplicate can accidentally keep this under the budget.
	for i in budget+1:
		var origin := Vector3(i*4.0,0.0,0.0)
		points.append_array(PackedVector3Array([origin,origin+Vector3.RIGHT,origin+Vector3.UP]))
		pigments.append_array(PackedColorArray([Color.SALMON,Color.LIME,Color.CORNFLOWER_BLUE]))
	assert(Room.PreviewBake._cluster(points,pigments,Vector3.ZERO,1.0,true).is_empty())
	var fallback := Room.PreviewBake._cluster(points,pigments,Vector3.ZERO,1.0,false)
	assert(fallback[Mesh.ARRAY_INDEX].size()==3*(budget+1),"the terminal resolution retains its original overflow fallback")
	assert(fallback[Mesh.ARRAY_COLOR]==pigments)
	points.resize(budget*3)
	pigments.resize(budget*3)
	var fits := Room.PreviewBake._cluster(points,pigments,Vector3.ZERO,1.0,true)
	assert(not fits.is_empty() and fits==Room.PreviewBake._cluster(points,pigments,Vector3.ZERO,1.0,false),
		"an exact-budget preview keeps every packed geometry channel and index")

func _wait_workshop_transfer(game: Node3D) -> void:
	for _frame in 240:
		if not game._workshop_transit:
			break
		await physics_frame
	assert(not game._workshop_transit,"workshop elevator transfer finishes within four physics seconds")


func _run() -> void:
	_check_preview_tints()
	_check_preview_budget()
	assert(Save.clear([State,State+".rewards"]))
	var game := Game.instantiate()
	game.campaign_save_path = State
	game.reward_save_path = State+".rewards"
	root.add_child(game)
	await process_frame
	var origin: Vector3 = game.player.global_position
	var enemies := get_nodes_in_group(&"arena_enemy").size()
	var wildlife := get_nodes_in_group(&"basin_fauna").size()
	var world_before: Node3D = game.arena.open_world
	# Full gallery movement/inspection regression retains its 40-sq-mi
	# witness; the separate frontier fixture verifies both map extents.
	world_before.expansion_mode = 0
	var completed_site: int = world_before.FORT_IDS[0]
	world_before._defeated["%d:0"%[world_before.COMMANDER_ID+completed_site]]=true
	var original_relays: Array = game.waypoint_towers.unlocked_ids()
	var relay_rows: Array = game.waypoint_towers.records().filter(
		func(row: Dictionary) -> bool: return world_before.map_bounds().grow(.01).has_point(row.map))
	assert(relay_rows.size()>1)
	game.waypoint_towers.set_unlocked([relay_rows[0].id])
	var build_start := Time.get_ticks_usec()
	game._workshop_button.pressed.emit()
	await _wait_workshop_transfer(game)
	var build_ms := (Time.get_ticks_usec()-build_start)/1000.0
	var room: Room = game._surface_workshop
	assert(is_equal_approx(game.player.camera.far,Room.CAMERA_FAR),"Museum camera covers the requested detail range")
	assert(room != null and room.workshop_context()=="Surface Workshop / Models")
	assert(game.playing and not game.menu.visible)
	assert(not game.arsenal.active and not game.arena.is_physics_processing())
	assert(game.arsenal.workshop_observer and not game.arsenal._view.visible and is_instance_valid(game._workshop_optics_model))
	assert(room.contains_position(game.player.global_position))
	for _frame in 5:
		await physics_frame
	var feet: Vector3 = game.player.global_position
	var space := room.get_world_3d().direct_space_state
	var deck_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet+Vector3.UP,feet-Vector3.UP,1,[game.player.get_rid()]))
	assert(not deck_hit.is_empty() and absf(deck_hit.position.y-room.global_position.y)<.02)
	var west_wall_start := room.to_global(Vector3(0,1,-Room.HALF_WIDTH-3.0))
	# The original ray now passes through a collidable museum specimen.
	# Test the structural shell independently, without disabling any collider
	# in the game. The carry suite separately tests specimen contact.
	var wall_exclusions: Array[RID] = [game.player.get_rid()]
	for exhibit: StaticBody3D in room._specimen_colliders:
		wall_exclusions.append(exhibit.get_rid())
	var wall_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(west_wall_start,west_wall_start+Vector3.RIGHT*12,1,wall_exclusions))
	assert(not wall_hit.is_empty() and absf(room.to_local(wall_hit.position).x-Room.HALF_WIDTH)<.05 and String(wall_hit.collider.name).begins_with("WingWall"),"structural wall behind the solid displays: "+str(wall_hit))
	# A physical 3D terrain mesh belongs to the central table, separate from the campaign atlas.
	var terrain := room.get_node("BasinRelief") as MeshInstance3D
	assert(terrain!=null and terrain.mesh.get_aabb().size.y>.4)
	assert(room.has_node("MeridianMapPin") and room.has_node("BasinMapTableBody"))
	var survey_title := room.get_node("BasinSurveyTitle") as Label3D
	var survey_plaque := room.get_node("BasinSurveyPlaque") as MeshInstance3D
	var title_extent := Room.SignFit.dimensions(survey_title)
	assert(survey_title.text in ["ASHFALL BASIN","BASIN + FRONTIER"] and survey_title.visibility_range_end==Room.SURVEY_TITLE_RANGE)
	assert(title_extent.x<=1.801 and title_extent.y<=.171 and survey_title.position.z>survey_plaque.position.z+.05)
	var map_table:=room.get_node("BasinMapTable") as MeshInstance3D
	var table_bounds:AABB=map_table.transform*map_table.get_aabb()
	var plaque_bounds:AABB=survey_plaque.transform*survey_plaque.get_aabb()
	assert(absf(plaque_bounds.end.y-table_bounds.position.y)<.001 and absf(plaque_bounds.end.z-table_bounds.end.z)<.001,"title fascia is seated against the table, not suspended below it")
	assert(survey_title.position.z-plaque_bounds.end.z>.003 and survey_title.position.z-plaque_bounds.end.z<.010,"title clears its own face by a small fixed margin")
	assert(survey_title.position.y+title_extent.y*.5<.96 and survey_title.position.z>Room.MODEL_SPAN*.5,"title is below the relief, not floating over it")
	var world: Node3D = game.arena.open_world
	var sites := room.get_node("BasinSiteMiniatures") as Node3D
	assert(sites.get_child_count()==7)
	assert(sites.get_meta(&"open_relays")==[relay_rows[0].id])
	assert(sites.get_node("OpenRelays").multimesh.instance_count==1)
	assert(sites.get_node("LockedRelays").multimesh.instance_count==relay_rows.size()-1)
	assert(Room.MAP_SITE_COLORS[5]==Color("#929ba2") and Room.MAP_SITE_COLORS[6]==Color("#4faaff"),"locked towers are gray while open towers remain blue")
	for group: int in [5,6]:
		var batch := sites.get_node("LockedRelays" if group==5 else "OpenRelays") as MultiMeshInstance3D
		var ids: Array = sites.get_meta(&"locked_relays" if group==5 else &"open_relays")
		var marker_finish := batch.multimesh.mesh.material as StandardMaterial3D
		assert(marker_finish.emission_enabled and marker_finish.emission==Room.MAP_SITE_COLORS[group],"waypoint state remains legible in hall lighting")
		var submitted: Array = batch.get_meta(&"submitted_poses")
		assert(submitted.size()==ids.size())
		for i in ids.size():
			var record: Dictionary = {}
			for row: Dictionary in relay_rows:
				if row.id==ids[i]:
					record=row
					break
			assert(not record.is_empty())
			var transform: Transform3D = submitted[i]
			var expected := (room._map_uv(record.map,world.map_bounds()).clamp(Vector2.ZERO,Vector2.ONE)-Vector2(.5,.5))*Room.MODEL_SPAN
			assert(Vector2(transform.origin.x,transform.origin.z).distance_to(expected)<.0001 and is_equal_approx(transform.basis.y.length(),.105+.0015*float(record.floors)),"pillar is tall and uses surveyed waypoint position: %s"%[transform])
			if DisplayServer.get_name()!="headless":
				assert(batch.multimesh.get_instance_transform(i).is_equal_approx(transform),"renderer retains submitted waypoint pose")
	game.waypoint_towers.set_unlocked(original_relays)
	assert(sites.get_meta(&"completed_outposts")==[completed_site])
	assert(sites.get_node("CompletedOutposts").multimesh.instance_count==3,"only the completed outpost receives one three-piece map icon")
	var rim_top:float=-INF
	var rim_bounds:Array[AABB]=[]
	for trim:MeshInstance3D in room.find_children("BasinMapTrim*","MeshInstance3D",false,false):
		var trim_bounds:AABB=trim.transform*trim.get_aabb()
		rim_bounds.append(trim_bounds)
		rim_top=maxf(rim_top,trim_bounds.end.y)
	assert(rim_bounds.size()==4,"four fitted rim rails")
	var rim_outline:AABB=rim_bounds[0]
	for i in rim_bounds.size():
		rim_outline=rim_outline.merge(rim_bounds[i])
		for j in range(i+1,rim_bounds.size()):
			var overlap:=rim_bounds[i].intersection(rim_bounds[j])
			assert(overlap.size.x<.0001 or overlap.size.z<.0001,"rim corners share no overlapping top faces")
	assert(absf(rim_outline.size.x-3.165)<.001 and absf(rim_outline.size.z-3.165)<.001,"original outer rim envelope retained")
	for rail:AABB in rim_bounds:
		if rail.size.x<.1:
			continue
		var joints:=0
		for side_rail:AABB in rim_bounds:
			if side_rail.size.x>=.1:
				continue
			var gap:=absf(rail.position.x-side_rail.end.x) if side_rail.get_center().x<0.0 else absf(rail.end.x-side_rail.position.x)
			if gap<.0001 and side_rail.position.z<=rail.position.z+.0001 and side_rail.end.z>=rail.end.z-.0001:
				joints+=1
		assert(joints==2,"both cross-rail ends meet the side rails without gaps")
	assert(is_finite(rim_top),"map has a physical brass rim")
	for cardinal: String in ["N","S","W","E"]:
		var compass:=room.get_node("BasinCompass"+cardinal) as Label3D
		var compass_extent:Vector2=Room.SignFit.dimensions(compass)
		var backing:=room.get_node("BasinCompassPlaque"+cardinal) as MeshInstance3D
		var compass_plaque_bounds:=backing.transform*backing.get_aabb()
		assert(compass.text==cardinal and compass.basis.z.dot(Vector3.UP)>.999)
		assert(absf(compass_plaque_bounds.position.y-rim_top)<.001,"compass plaque sits on its rail")
		var supported:=false
		for rail:AABB in rim_bounds:
			supported=supported or (compass_plaque_bounds.position.x<rail.end.x and compass_plaque_bounds.end.x>rail.position.x and compass_plaque_bounds.position.z<rail.end.z and compass_plaque_bounds.end.z>rail.position.z)
		assert(supported and compass_plaque_bounds.position.x>=table_bounds.position.x and compass_plaque_bounds.end.x<=table_bounds.end.x and compass_plaque_bounds.position.z>=table_bounds.position.z and compass_plaque_bounds.end.z<=table_bounds.end.z,"plaque overlaps a rail and stays within the tabletop")
		assert(maxf(absf(backing.position.x),absf(backing.position.z))-.066>Room.MODEL_SPAN*.5,"compass plaque clears terrain relief")
		assert(compass.position.y>compass_plaque_bounds.end.y+.003 and compass.position.y<compass_plaque_bounds.end.y+.010,"compass glyph clears its backing")
		assert(Vector2(compass.position.x,compass.position.z).is_equal_approx(Vector2(backing.position.x,backing.position.z)) and compass_extent.x<=compass_plaque_bounds.size.x-.019 and compass_extent.y<=compass_plaque_bounds.size.z-.019,"compass lettering fits its actual backing")
	for i in Room.MAP_SITE_LEGEND.size()-1:
		var legend := room.get_node("BasinMapLegend%d"%i) as Label3D
		var area: Vector2 = legend.get_meta(&"sign_safe_area")
		var extent: Vector2 = Room.SignFit.dimensions(legend)
		assert(legend.text==Room.MAP_SITE_LEGEND[i] and legend.modulate==Room.MAP_SITE_COLORS[i].lightened(.23))
		assert(extent.x<=area.x+.001 and extent.y<=area.y+.001 and legend.position.z>Room.MODEL_SPAN*.5,"legend fits the table rim and leaves the survey uncovered")
	world_before._defeated.erase("%d:0"%[world_before.COMMANDER_ID+completed_site])
	var survey_positions: Array = sites.get_meta(&"survey_positions")
	assert(survey_positions.size()==world.POIS.size())
	for i in survey_positions.size():
		assert(survey_positions[i]==world.POIS[i][1],"miniatures use actual POI coordinates")
	var fort_batch := sites.get_node("Outposts") as MultiMeshInstance3D
	var submitted: Array = fort_batch.get_meta(&"submitted_poses")
	var map_bounds: Rect2 = world.map_bounds()
	var map_scale := Room.MODEL_SPAN/map_bounds.size.x
	var mass_index := 0
	for id: int in world.FORT_IDS:
		for bin: Array in world._proxy_bins.values():
			for row: Array in bin:
				if int(row[1])!=id or int(row[2]) not in [7,8] or not map_bounds.has_point(row[0]):
					continue
				assert(mass_index<submitted.size(),"every indexed outpost mass appears in the Browser relief")
				var pose: Transform3D = submitted[mass_index]
				var center: Vector2 = (room._map_uv(row[0],map_bounds)-Vector2(.5,.5))*Room.MODEL_SPAN
				assert(Vector2(pose.origin.x,pose.origin.z).distance_to(center)<.0001)
				assert(absf(pose.basis.x.length()-row[3].x*map_scale)<.00001
					and absf(pose.basis.z.length()-row[3].z*map_scale)<.00001)
				mass_index += 1
	assert(mass_index>world.FORT_IDS.size()*5 and mass_index==fort_batch.multimesh.instance_count
		and mass_index==submitted.size() and fort_batch.multimesh.use_colors,
		"actual fitted outposts replace the old symbols without duplicate masses")
	var mesh := terrain.mesh as ArrayMesh
	var data := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var uvs: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var survey: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
	var terrain_material := mesh.surface_get_material(0) as ShaderMaterial
	assert(mesh.get_surface_count()==1 and terrain_material.shader==Room.BASIN_RELIEF_FINISH,
		"shared runtime atlas grain does not require another mesh, draw pass or scene")
	var ground_material: ShaderMaterial = world._terrain_mat
	var atlas_ids: PackedInt32Array = terrain_material.get_shader_parameter(&"region_surface_ids")
	assert(atlas_ids.size()==12 and atlas_ids==ground_material.get_shader_parameter(&"region_surface_ids"))
	assert(terrain_material.get_shader_parameter(&"dry_sand_id")==ground_material.get_shader_parameter(&"surface_dry_sand_id"))
	assert(terrain_material.get_shader_parameter(&"wet_sand_id")==ground_material.get_shader_parameter(&"surface_wet_sand_id"))
	assert(uvs.size()==vertices.size() and survey.size()==vertices.size() and terrain_material.get_shader_parameter(&"texture_influence")>.8)
	assert(is_equal_approx(float(terrain_material.get_shader_parameter(&"slope_transition")),.055))
	assert(is_equal_approx(float(terrain_material.get_shader_parameter(&"relief_shading")),.60))
	assert(is_equal_approx(float(terrain_material.get_shader_parameter(&"contour_detail")),.16))
	assert(is_equal_approx(float(terrain_material.get_shader_parameter(&"contour_interval")),80.0))
	assert(terrain_material.shader.code.contains("contour_integral(contour_center+contour_px*.5,.012)") and terrain_material.shader.code.contains("contour_integral(contour_center-contour_px*.5,.012)"),"contour ink integrates a centered footprint without widening the physical survey lines")
	assert(is_equal_approx(float(terrain_material.get_shader_parameter(&"water_detail")),.12))
	assert(terrain_material.shader.code.contains("survey_normal = -survey_normal") and not terrain_material.shader.code.contains("abs(normalize(cross(dFdx(survey)"),"survey relief retains signed hillside directions")
	assert(vertices.size()==Room.MAP_SAMPLES*Room.MAP_SAMPLES)
	assert(mesh.surface_get_array_index_len(0)==(Room.MAP_SAMPLES-1)*(Room.MAP_SAMPLES-1)*6)
	assert(Vector3(data[Mesh.ARRAY_NORMAL][0]).dot(Vector3.UP)>.6,"relief faces a standing player's camera")
	var water_ink := 0
	var flooded_height := INF
	for i in vertices.size():
		var vertex := vertices[i]
		var uv := Vector2(vertex.x,vertex.z)/Room.MODEL_SPAN+Vector2(.5,.5)
		var point := room._map_world(uvs[i],world.map_bounds())
		var raw: float = world.height_at(point)
		var flooded: bool = raw<world.WATER_LEVEL and world._water_depth(point,world._cell(point))>0.0
		assert(uv.is_equal_approx(uvs[i]) and absf(survey[i].x-raw)<.001 and colors[i].a==float(not flooded),
			"the shader receives the exact survey footprint, unscaled bed height and water mask")
		if flooded:
			assert(colors[i].b>colors[i].r+.15,"actual flooded sites use recognizable water ink")
			if not is_finite(flooded_height):
				flooded_height = vertex.y
			assert(is_equal_approx(vertex.y,flooded_height),"lake relief stays level at the real waterline")
			water_ink += 1
	assert(water_ink>50,"real Basin lakes are visible across the table")
	var inlay := room.get_node("BasinRouteInlay") as MeshInstance3D
	var inlay_mesh := inlay.mesh as ArrayMesh
	var road_data := inlay_mesh.surface_get_arrays(0)
	var road_vertices: PackedVector3Array = road_data[Mesh.ARRAY_VERTEX]
	var road_indices: PackedInt32Array = road_data[Mesh.ARRAY_INDEX]
	var expected_steps := 0
	var first_start := Vector2.INF
	for route: PackedVector2Array in world._road_courseways.values():
		for i in range(1,route.size()):
			var distance := route[i-1].distance_to(route[i])
			if distance<.1:
				continue
			if not first_start.is_finite():
				first_start = route[i-1]
			expected_steps += ceili(distance/Room.MAP_ROUTE_STEP)
	assert(expected_steps<Room.MAP_MAX_ROUTE_STEPS and road_indices.size()==expected_steps*6 and road_vertices.size()<=expected_steps*4,"every surveyed courseway fits in one bounded route mesh")
	var start_uv := Vector2((road_vertices[0].x+road_vertices[1].x)*.5,(road_vertices[0].z+road_vertices[1].z)*.5)/Room.MODEL_SPAN+Vector2(.5,.5)
	assert(start_uv.distance_to(room._map_uv(first_start,world.map_bounds()))<.0001,"route starts at the real game's survey coordinate")
	assert((road_vertices[road_indices[1]]-road_vertices[0]).cross(road_vertices[road_indices[2]]-road_vertices[0]).y<0.0,
		"the route triangles are clockwise from above and render on the relief")
	print("WORKSHOP TERRAIN RELIEF: %d indexed terrain vertices / %d waterline samples / %d surveyed route segments, %.1f ms total gallery entry"%
		[vertices.size(),water_ink,expected_steps,build_ms])
	var table_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(room.to_global(Vector3(0,2,0)),room.to_global(Vector3(0,.2,0)),1,[game.player.get_rid()]))
	assert(not table_hit.is_empty() and table_hit.collider.name==&"BasinMapTableBody")
	assert(game.capture_confirmed and game.player.active)
	for wing in Room.AXES.size():
		var axis: Vector3 = Room.AXES[wing]
		game.player.relocate_player(room.to_global(axis*(Room.HALF_WIDTH-1.7)+Vector3.UP*.12))
		game.player.rotation.y = atan2(-axis.x,-axis.z)
		Input.action_press(&"move_forward")
		for _frame in 55:
			await physics_frame
		Input.action_release(&"move_forward")
		var point := room.to_local(game.player.global_position)
		assert(point.dot(axis)>Room.HALF_WIDTH+3.0,str([wing,point]))
		assert(room.contains_position(game.player.global_position))
		assert(absf(point.y)<.08 and absf(point.dot(room._cross_axis(wing)))<.15 and not game.player.is_ladder_climbing,
			"a level unobstructed seam connects each wing: %s / %s"%[wing,point])
	game.player.relocate_player(room.inspect_position(0))
	room.update_case(game.player.global_position)
	assert(room._active_id==0)
	assert(room._positions.size()==DISPLAY_TOTAL and room._mounts.size()==DISPLAY_TOTAL)
	assert(room._authored_bounds.size()==DISPLAY_TOTAL and room._pad_sizes.size()==DISPLAY_TOTAL
		and room._display_half_widths.size()==DISPLAY_TOTAL and room._static_specimens.size()==DISPLAY_TOTAL,
		"every gallery specimen has initialized display metadata")
	assert(room._distant.get_item_list().size()>=DISPLAY_TOTAL,"the mesh library contains every catalog item")
	var labels := room.get_children().filter(func(node): return node is Label3D)
	assert(labels.all(func(node): return not node.double_sided and not node.no_depth_test),"signs must never render mirror text through their backs")
	var exit_caption := room.get_node_or_null("MuseumExitWayfinding") as Label3D
	assert(exit_caption!=null and exit_caption.has_meta(&"sign_safe_area"),"exit wayfinding has an explicit fitted area")
	for node: Node in room.find_children("*","Label3D",true,false):
		var caption := node as Label3D
		if not caption.has_meta(&"sign_safe_area"):
			continue
		var safe: Vector2 = caption.get_meta(&"sign_safe_area")
		var measured: Vector2 = Room.SignFit.dimensions(caption)
		assert(safe.is_finite() and safe.x>0.0 and safe.y>0.0 and measured.is_finite()
			and measured.x<=safe.x+.001 and measured.y<=safe.y+.001,
			"fitted museum caption stays within its authored area: "+str(caption.get_path()))
	for wing in Room.AXES.size():
		var axis: Vector3 = Room.AXES[wing]
		var backing := room.get_node("WingDirectoryBack%d"%wing) as MeshInstance3D
		var entry := room.get_node("WingDirectoryEntry%d"%wing) as Label3D
		var return_title := room.get_node("WingDirectoryReturn%d"%wing) as Label3D
		assert(entry.text==("EAST / HOSTILES, DUMMIES & MATERIALS" if wing==Room.EAST else Room.WING_LABELS[wing]) and return_title.text=="CENTRAL ATRIUM / BASIN MAP","both travel directions have the correct destination")
		assert(entry.basis.z.dot(-axis)>.99 and return_title.basis.z.dot(axis)>.99,"directory faces the approaching visitor")
		assert((entry.position-backing.position).dot(-axis)>.04 and (return_title.position-backing.position).dot(axis)>.04,"both text faces clear the backing")
		assert(entry.visibility_range_end==22.0 and return_title.visibility_range_end==22.0,"wayfinding visible before reaching the junction")
		assert(backing.position.y-(backing.mesh as BoxMesh).size.y*.5>3.0 and room.get_node_or_null("WingDirectoryBack%dBody"%wing)==null,"no physical obstruction at the junction")
		for face in [entry,return_title]:
			var extent: Vector2=Room.SignFit.dimensions(face)
			assert(extent.x<=Room.HALF_WIDTH*1.75+.001 and extent.y<=.491,"directional caption fits its own face")
	var scales := labels.filter(func(node): return node.has_meta(&"specimen_scale_caption"))
	assert(scales.size()==2*DISPLAY_TOTAL and scales.all(func(node): return is_equal_approx(node.visibility_range_end,Room.SPECIMEN_SIZE_RANGE)),"all secondary scale captions are close-inspection only")
	var header := labels.filter(func(node): return node.text=="SURFACE WORKSHOP / MODELS")
	assert(header.size()==1 and header[0].basis.z.is_equal_approx(Vector3.BACK),"the gallery header faces the arrival aisle only")
	for pair: Array in [["CentralHeaderBack","CentralHeaderCaption"],["MuseumExitWayfindingBack","MuseumExitWayfinding"]]:
		var backing:=room.get_node(pair[0]) as MeshInstance3D
		var caption:=room.get_node(pair[1]) as Label3D
		var extent:=Room.SignFit.dimensions(caption)
		var dimensions:Vector3=(backing.mesh as BoxMesh).size
		assert(extent.x<=dimensions.x-.39 and extent.y<=dimensions.y-.13,"central caption fits physical panel")
		assert((caption.position-backing.position).dot(caption.basis.z)>dimensions.z*.5 and not caption.double_sided and not caption.no_depth_test,"central caption sits in front of the intended panel face")
		assert(backing.position.y-dimensions.y*.5>2.9 and room.get_node_or_null(pair[0]+"Body")==null,"central sign panel cannot block pedestrian traffic")
		var hanger_prefix: String = "CentralHeaderHanger" if pair[0]=="CentralHeaderBack" else "MuseumExitHanger"
		for suffix:String in ["Left","Right"]:
			var hanger:=room.get_node(hanger_prefix+suffix) as MeshInstance3D
			var hanger_size:Vector3=(hanger.mesh as BoxMesh).size
			assert(absf(hanger.position.y-hanger_size.y*.5-(backing.position.y+dimensions.y*.5))<.001 and absf(hanger.position.y+hanger_size.y*.5-Room.ROOF)<.001,"sign hanger meets both plaque and ceiling")
			assert(absf(hanger.position.x)+hanger_size.x*.5<dimensions.x*.5 and is_equal_approx(hanger.position.z,backing.position.z),"sign hanger fits the panel footprint")

	for id in DISPLAY_TOTAL:
		var stand: Vector3 = room._positions[id]
		var visitor_offset: Vector3 = room.to_local(room.inspect_position(id))-stand
		visitor_offset.y=0.0
		var inward: Vector3 = visitor_offset.normalized()
		assert(inward.length_squared()>.99 and (-room._mounts[id].basis.z).dot(inward)>.999,"display mount faces its actual inspection aisle: %d"%id)
		var display_name: String = String(room._factory.catalog[id].title).to_upper()
		var faces := labels.filter(func(node): return node.has_meta(&"specimen_name_caption") and node.get_meta(&"specimen_id")==id)
		assert(faces.size()==2 and faces[0].basis.z.dot(faces[1].basis.z)<-.99,"both walking directions get a correctly oriented plinth name")
		for label: Label3D in faces:
			var normal := label.basis.z
			var pad: Vector3 = room._pad_sizes[id]
			var depth := (pad.x if absf(normal.x)>.5 else pad.z)*.5
			var extent := Room.SignFit.dimensions(label)
			assert(label.text==display_name and is_equal_approx(label.position.y,stand.y+Room.SPECIMEN_NAME_Y))
			assert(absf((label.position-stand).dot(normal)-depth-Room.SPECIMEN_LABEL_OFFSET)<.001 and extent.y<=.161)
			assert(is_equal_approx(label.visibility_range_end,Room.SPECIMEN_NAME_RANGE) and label.position.y+extent.y*.5<stand.y+.66,"name is fitted below the model on its physical plinth")

	var triangles := 0
	var minis := 0
	var architecture_shapes := {}
	for id in DISPLAY_TOTAL:
		var item := room._static_specimens[id]
		var authored: AABB = room._authored_bounds[id]
		assert(item.mesh.get_surface_count()>=1 and item.get_parent()==room._mounts[id])
		if room._factory.catalog[id].id=="field_suit":
			continue
		assert(item.visible!=room._payloads.has(id),"always exactly one representation of specimen %d"%id)
		assert(room._distant.get_item_name(id)==room._factory.catalog[id].id)
		if room._factory.catalog[id].source==&"fauna":
			assert(item.mesh.get_meta(&"source_visual_revision",0)==194,"each wildlife proxy is baked from current authored geometry and pigments")
			assert(item.mesh.surface_get_array_index_len(0)>0 and item.mesh.surface_get_array_index_len(0)<=1500,"each refreshed wildlife silhouette stays within the existing triangle budget")
			assert(room.PreviewBake.build(room._factory,room,room._factory.catalog[id])==item.mesh,"repeated inspection reuses the refreshed mesh cache")
		if room._factory.catalog[id].source in [&"canopy",&"understory"]:
			assert(item.mesh.get_meta(&"source_visual_revision",0)==197,"original plant proxy uses current authored geometry, not a stale library mesh")
			assert(item.mesh.surface_get_array_index_len(0)>0 and item.mesh.surface_get_array_index_len(0)<=1500,"plant proxy remains within original triangle budget")
			assert(room._distant.get_item_mesh(id)==item.mesh and room.PreviewBake.build(room._factory,room,room._factory.catalog[id])==item.mesh,"visible plant, mesh library and bake cache agree")
		if room._factory.catalog[id].source==&"secondary_plant":
			var plants := Room.Gallery.Flora.new()
			var kind: int = room._factory.catalog[id].variant
			assert(item.mesh.get_meta(&"source_visual_revision",0)==Room.Gallery.Flora.EXTRA_DISPLAY_REVISION)
			assert(item.mesh==plants.extra_display_mesh(kind) and room._distant.get_item_mesh(id)==item.mesh,"newer plant exhibit uses current cached geometry")
		var actual_envelope: Vector3 = item.mesh.get_meta(&"source_visual_size")
		assert(item.mesh.get_aabb().size.distance_to(actual_envelope)<maxf(.10,actual_envelope.length()*.136),
			"baked geometry preserves the practical distant silhouette: "+room._factory.catalog[id].id)
		if room._factory.catalog[id].source==&"architecture":
			var faces := item.mesh.get_faces()
			assert(faces.size()>0 and faces.size()<=3600,"bounded architecture geometry")
			architecture_shapes[hash(faces)]=true
		elif room._factory.catalog[id].source in [&"nature",&"secondary_plant"]:
			var face_budget := 3000 if room._factory.catalog[id].source==&"nature" else 6000
			assert(item.mesh.get_faces().size()>0 and item.mesh.get_faces().size()<=face_budget)
		elif room._factory.catalog[id].source==&"cloth" or (room._factory.catalog[id].source==&"remnant" and room._factory.catalog[id].variant>=3):
			assert(item.mesh.surface_get_array_index_len(0)>0 and item.mesh.surface_get_array_index_len(0)<=1500)
		else:
			triangles+=int(item.mesh.surface_get_array_index_len(0)/3.0)
		if DisplayScale.ratio(authored)<1.0:
			minis+=1
	assert(architecture_shapes.size()==30,"all 30 architectural exhibits have distinct geometry")
	assert(triangles>14000 and triangles<=63*520 and minis>=7,
		"original distant meshes retain their budget; new formations have independently bounded geometry")
	var arch_id := -1
	for id in DISPLAY_TOTAL:
		if room._factory.catalog[id].id=="basin_arch":
			arch_id=id
			break
	assert(arch_id>=0 and room._static_specimens[arch_id].visible and not room._payloads.has(arch_id),
		"the distant arch exists before the player visits its wing")

	var batches := room.get_children().filter(func(node): return node is MultiMeshInstance3D)
	assert(batches.size()==4 and room.find_children("CaseChannels*","MultiMeshInstance3D",false,false).is_empty(),
		"four bounded display batches and no duplicate case detail")
	assert(room.get_node("InfrastructureLadderRungs").multimesh.instance_count==
		2*ceili((room.Upper.HEIGHT+.65-room.Upper.FIRST_RUNG)/room.Upper.RUNG_SPACING))
	assert(room.get_node("InspectionPlinths").multimesh.instance_count==DISPLAY_TOTAL
		and room.get_node("TurntableTops").multimesh.instance_count==DISPLAY_TOTAL
		and room.get_node("InspectionPlaques").multimesh.instance_count==DISPLAY_TOTAL*2,
		"each exhibit has a plinth, turntable top, and one two-piece plaque")
	var real_plinth := room.get_node("InspectionPlinth0Body") as StaticBody3D
	assert(real_plinth!=null and real_plinth.get_child(0) is CollisionShape3D)

	assert(not game.navigation_hint.text.contains("NEXT"))
	_key(KEY_R,true)
	await process_frame
	_key(KEY_R,false)
	_key(KEY_I,true)
	await process_frame
	_key(KEY_I,false)
	assert(room._active_id==0,"keyboard does not page or swap fixed specimens")

	var distinct := {}
	var families := {}
	# No horizontal look direction (e.g. directly overhead) must retain
	# the same immediate surface guarantee as ordinary facing selection.
	assert(Room.unoriented_detail_score(Vector2(15,0),Vector2(12,1))<0.0)
	assert(Room.unoriented_detail_score(Vector2(-15,0),Vector2(12,1))<0.0)
	assert(Room.unoriented_detail_score(Vector2(0,15),Vector2(1,12))<0.0)
	assert(Room.unoriented_detail_score(Vector2(1,1),Vector2(2,2))<0.0)
	assert(is_equal_approx(Room.unoriented_detail_score(Vector2(8,0),Vector2(1,1)),64.0))
	assert(is_inf(Room.unoriented_detail_score(Vector2(15,0),Vector2(1,1))))
	assert(is_inf(Room.unoriented_detail_score(Vector2(16,0),Vector2(12,1))))
	assert(Room.unoriented_detail_score(Vector2(14,0),Vector2(12,1))<Room.unoriented_detail_score(Vector2(15,0),Vector2(12,1)))
	var max_loaded := 0
	var taxa := {}
	var plants := 0
	for id in room._positions.size():
		var witness := room.inspect_position(id)
		var resident_before := room._payloads.keys()
		room.update_case(witness)
		assert(room._active_id==id,str([id,room._active_id,witness]))
		var added := room._payloads.keys().filter(func(key): return key not in resident_before)
		assert(added.size()<=Room.IMMEDIATE_LOAD_BUDGET)
		if added.size()>1:
			var local_eye: Vector3 = room.to_local(witness)
			for added_id: int in added:
				var center: Vector3 = room._positions[added_id]
				var offset := Vector2(center.x-local_eye.x,center.z-local_eye.z)
				assert(Room.unoriented_detail_score(offset,room._display_half_widths[added_id])<0.0,"extra loads are reserved for immediately adjacent specimens")
		var entry: Dictionary = room._factory.catalog[id]
		var payload: Node3D = room._payloads[id]
		assert(not distinct.has(entry.id),entry.id)
		distinct[entry.id] = true
		families[entry.group] = true
		assert(payload != null and payload.get_parent()==room._mounts[id] and room.active_title()==entry.title)
		var uses_shared_light: bool = Room._is_painted_weapon_display(entry)
		assert(((room._static_specimens[id].layers & Room.WEAPON_DISPLAY_MASK)!=0)==uses_shared_light,
			"only weapon and Super previews use the shared lights")
		assert(not payload.has_node("BreakbeamDisplayLights"),"no dedicated shotgun lights")
		for part: MeshInstance3D in payload.find_children("*","MeshInstance3D",true,false):
			if part.is_visible_in_tree() and part.layers!=0:
				assert(((part.layers & Room.WEAPON_DISPLAY_MASK)!=0)==uses_shared_light,
					"streamed detail uses the same lighting category as the preview")
		if entry.id in ["arsenal_0","super_0"]:
			assert(room._static_specimens[id].mesh==Room.PreviewBake.build(room._factory,room,entry),"distant Breakbeam reflects current materials and geometry")

		var bounds: AABB = room._factory._bounds(payload,Transform3D.IDENTITY)
		assert(bounds.has_volume() and bounds.get_center().is_finite(),entry.id)
		var content := payload.get_child(0) as Node3D
		var authored: AABB = room._authored_bounds[id]
		var ratio := DisplayScale.ratio(authored)
		assert(not room._static_specimens[id].visible
			and content.scale.is_equal_approx(Vector3.ONE*ratio),"switch bounds and display ratio "+str(entry.id))
		if entry.id!="field_suit":
			assert(bounds.size.distance_to(authored.size*ratio)<.025,"detail does not jump scale "+str(entry.id)+" live="+str(bounds.size)+" baked="+str(authored.size*ratio))
		if entry.id=="dummy":
			assert(is_equal_approx(authored.size.y,room._factory.PlayerHeight.STAND_HEIGHT) and absf(bounds.size.y-1.82)<.025,"museum dummy follows standing player reference")
		if entry.id=="warden_rotor":
			var proxy: Mesh = room._static_specimens[id].mesh
			assert(proxy==Room.PreviewBake.build(room._factory,room,entry) and proxy==room._distant.get_item_mesh(id),
				"Warden distant mesh comes from the current display and shares its bounds")
			assert(proxy.surface_get_array_index_len(0)>0 and proxy.surface_get_array_index_len(0)<=1500,
				"the refreshed exhibit retains the existing distant triangle budget")
			assert(authored.size.is_equal_approx(bounds.size/ratio),
				"current Warden carry-loop envelope matches the detail at the switch")
		if entry.id=="hub_polisher":
			assert(room._static_specimens[id].mesh==Room.PreviewBake.build(room._factory,room,entry),
				"distant Cleaning Spray uses the current model, not the retired Polisher")
		if entry.id in ["arsenal_2","super_2","arsenal_3","super_3"]:
			assert(room._static_specimens[id].mesh==Room.PreviewBake.build(room._factory,room,entry),
				"distant Colt Navy and Crimson Jasper show the currently shipped models")
		if entry.id=="cleaning_cloth":
			assert(absf(authored.size.x-.621)<.005 and absf(authored.size.z-.504)<.005,"the distant cloth matches the enlarged live exhibit")
		if entry.id=="basin_arch":
			assert(ratio<.4 and authored.size.x>10.0)
		if entry.source==&"weapon" or entry.source==&"super" or entry.id=="dummy":
			assert(content.scale.is_equal_approx(Vector3.ONE), "small equipment and dummies are not enlarged")
		if entry.id=="sugilite_cruiser":
			# Plinth dimensions are in room axes; the north-wing mount rotates
			# the specimen by a quarter turn. Compare both in specimen axes.
			var model_pad: Vector3 = (room._mounts[id].basis.inverse()*room._pad_sizes[id]).abs()
			assert(content.scale.is_equal_approx(Vector3.ONE) and bounds.size.z>3.0 and model_pad.z>3.15
				and model_pad.x>=bounds.size.x+DisplayScale.PAD_MARGIN-.025
				and model_pad.z>=bounds.size.z+DisplayScale.PAD_MARGIN-.025,
				"the bike retains its real size and fits its rotated pad: "+str([bounds.size,model_pad]))
			var bike: Node3D = payload.get_child(0).get_child(0)
			assert(bike.parked_display and bike.visible)
			assert(bike.find_children("*GripContact*","Node3D",true,false).all(func(node): return node.get_child_count()==0))
			assert(bike.find_children("*Rider*","MeshInstance3D",true,false).all(func(node): return node.name==&"RiderSaddle"))
			assert(bike.find_children("*","SubViewport",true,false).size()<=1)
			bike.tick_parked_mirrors(.016,bike.global_position,true)
			assert(bike._view_live and bike._mirrors.size()==2 and is_instance_valid(bike._rear_view) and not is_instance_valid(bike._rear_spare),"nearby workshop bike mirrors share one feed")
			bike.tick_parked_mirrors(.016,bike.global_position,false)
			assert(not bike._view_live and bike._rear_view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"mirror quality Off releases render work")
		if entry.source in [&"canopy",&"understory",&"secondary_plant"]:
			plants += 1
			var specimen := content.get_child(0) as MeshInstance3D
			assert(specimen!=null and specimen.mesh!=null,"live plant mesh exists")
			var skin := specimen.get_active_material(0) as ShaderMaterial
			assert(skin!=null and skin.get_shader_parameter(&"museum_preview")==true,"field texture with stationary museum geometry")
			var expected := "res://shaders/canopy_bark.gdshader" if entry.source==&"canopy" else "res://shaders/basin_understory.gdshader"
			assert(skin.shader.resource_path==expected,"live exhibit uses its field shader")
			assert(skin.get_meta(&"workshop_bake_tint")==Color.WHITE,"static bake retains species pigment")
			var plant_arrays := specimen.mesh.surface_get_arrays(0)
			assert(plant_arrays[Mesh.ARRAY_TEX_UV]!=null and plant_arrays[Mesh.ARRAY_TEX_UV].size()==plant_arrays[Mesh.ARRAY_VERTEX].size(),"leaf and bark UVs survive in museum")
			if entry.source==&"canopy":
				assert(skin.get_shader_parameter(&"bark_relief")!=null,"same mipmapped bark atlas is bound")
		if entry.source==&"fauna":
			var animal: Fauna = payload.get_child(0).get_child(0)
			assert(animal.species==entry.variant and animal.species_name.to_lower()==String(entry.title).to_lower(),entry.id)
			assert(animal._rig!=null and not animal.is_physics_processing())
			assert(not animal.is_in_group(&"basin_fauna") and animal.collision_layer==0 and animal.collision_mask==0)
			assert(is_equal_approx(animal.rotation.y,deg_to_rad(29.0)) if entry.variant>=FaunaSpecies.FIRST else is_zero_approx(animal.rotation.y))
			var initial_position: Vector3 = animal._rig.position
			var initial_rotation: Vector3 = animal._rig.rotation
			var peak_motion := 0.0
			var skin := animal._rig.get_node("Body").material_override as ShaderMaterial
			assert(skin!=null and skin.shader.resource_path=="res://shaders/fauna_surface.gdshader","live fauna uses detailed skin")
			assert(is_equal_approx(float(skin.get_shader_parameter(&"micro_relief")),.65),"bounded pore relief is enabled")
			assert(content.get_meta(&"preview_actor")==animal,"live model uses the gallery animation binding")
			# A slow display frame must advance the secondary idle clock by
			# its elapsed time, not silently run the gesture at half speed.
			var slow_start:float=animal._idle_break_phase
			var break_rate:=.19+.037*float(animal.species%7)
			Room.Gallery.animate_asset(content,.10)
			assert(absf(wrapf(animal._idle_break_phase-slow_start,-PI,PI)-.10*break_rate)<.00001,"slow preview frame retains authored gesture cadence")
			var stall_start:float=animal._idle_break_phase
			Room.Gallery.animate_asset(content,5.0)
			assert(absf(wrapf(animal._idle_break_phase-stall_start,-PI,PI)-.25*break_rate)<.00001,"preview stall catch-up remains bounded")
			var still_phase:float=animal._idle_break_phase
			Room.Gallery.animate_asset(content,NAN)
			assert(is_equal_approx(animal._idle_break_phase,still_phase),"invalid preview time cannot corrupt idle clock")
			for _step in 180:
				Room.Gallery.animate_asset(content,1.0/60.0)
				peak_motion = maxf(peak_motion,animal._rig.position.distance_to(initial_position)+animal._rig.rotation.distance_to(initial_rotation))
			assert(peak_motion>.006 and animal._rig.position.is_finite() and animal._rig.rotation.is_finite(),"live idle gesture for "+str(entry.id))
			# The actual preview actor must express its authored secondary
			# pose at the peak, fade it completely during locomotion and
			# remain smooth at the bounded clock wrap.
			var saved_break_phase:float=animal._idle_break_phase
			var saved_moving_mix:float=animal._moving_mix
			var saved_alert_mix:float=animal._alert_mix
			animal._moving_mix=0.0
			animal._alert_mix=0.0
			animal._idle_break_phase=0.0
			var baseline_break:Vector4=animal._resting_gesture(0.0)
			animal._idle_break_phase=PI*.5
			# At full accent the secondary replaces, not adds to, the regular idle.
			var peak_break:Vector4=animal._resting_gesture(0.0)
			assert(peak_break.is_equal_approx(Fauna.IDLE_BREAK_GESTURES[animal.species]),"preview expresses its authored idle break")
			animal._moving_mix=1.0
			assert(animal._resting_gesture(0.0).is_equal_approx(Vector4.ZERO),"idle break fades out during locomotion")
			animal._moving_mix=0.0
			animal._idle_break_phase=TAU-.0001
			assert(animal._resting_gesture(0.0).is_equal_approx(baseline_break),"rest break clock wraps smoothly")
			animal._idle_break_phase=saved_break_phase
			animal._moving_mix=saved_moving_mix
			animal._alert_mix=saved_alert_mix
			# Exercise both the obsolete and exact common body-clock
			# boundaries for every fauna specimen, including crawl and wings.
			var saved_body_phase:float=animal._phase
			var body_period:=TAU*(1000.0 if animal.species==Fauna.PASSIVE else 10000.0)
			for boundary:float in [TAU*128.0,body_period]:
				animal._phase=boundary-.0002
				animal.preview_idle(.00001)
				var prior_body_rotation:Vector3=animal._rig.rotation
				var prior_body_position:Vector3=animal._rig.position
				animal.preview_idle(.0001)
				assert(animal._rig.rotation.distance_to(prior_body_rotation)<.002 and animal._rig.position.distance_to(prior_body_position)<.002,"specimen pose is continuous across the body clock boundary: "+str(entry.id))
				assert(animal._phase>=0.0 and animal._phase<body_period,"visual body clock stays bounded")
			animal._phase=saved_body_phase
			taxa[animal.species] = true
		assert(get_nodes_in_group(&"arena_enemy").size()==enemies)
		assert(get_nodes_in_group(&"basin_fauna").size()==wildlife)
		assert(not FileAccess.file_exists(State))
		assert(room.contains_position(witness))
		max_loaded = maxi(max_loaded,room._payloads.size())
	for i in Room.MAX_VISIBLE:
		room.update_case(room.inspect_position(12))
		max_loaded = maxi(max_loaded,room._payloads.size())
	assert(distinct.size()==DISPLAY_TOTAL and families.size()==5)
	assert(plants==24,"all 24 unique plant species are displayed")
	assert(taxa.size()==20 and 0 in taxa and 19 in taxa)
	var gesture_profiles := {}
	for profile: Vector4 in Fauna.IDLE_GESTURES:
		gesture_profiles[profile] = true
	assert(Fauna.IDLE_GESTURES.size()==taxa.size() and gesture_profiles.size()==taxa.size(),"each fauna species has a separate gesture profile")
	var break_profiles:Dictionary={}
	for profile:Vector4 in Fauna.IDLE_BREAK_GESTURES:
		assert(profile.length()>.04 and profile.length()<.16 and absf(profile.w)<=.055,"bounded authored idle break")
		break_profiles[profile]=true
	assert(Fauna.IDLE_BREAK_GESTURES.size()==taxa.size() and break_profiles.size()==taxa.size(),"all twenty species have distinct secondary rest poses")
	assert(room._payloads.has(11) and room._payloads.has(12))
	var witness: Vector3 = room.inspect_position(12)
	var held: Node3D = room._payloads[12]
	for height: float in [1.5,2.9,3.8,4.5,2.1,.1]:
		room.update_case(witness+Vector3.UP*height)
		assert(room._payloads.get(12)==held,"a jump above a plinth keeps its exact live detail payload")
		assert(not room._static_specimens[12].visible,"jumping does not substitute the baked silhouette")
	var upper_id := -1
	for id in room._positions.size():
		if room._positions[id].y>=room.ROOF:
			upper_id=id
			break
	assert(upper_id>=0)
	var upper_witness: Vector3 = room.inspect_position(upper_id)
	for i in 4:
		room.update_case(upper_witness)
	assert(room._payloads.has(upper_id) and not room._payloads.has(12),"upper deck selects its own live models")
	var upper_payload: Node3D = room._payloads[upper_id]
	room.update_case(upper_witness+Vector3.UP*3.5)
	assert(room._payloads.get(upper_id)==upper_payload,"upper deck jumping also preserves detail")
	# Walk deeper into the extended wildlife hall with the real controller.
	var wildlife_port: Vector3 = room._sections[2]
	game.player.relocate_player(room.to_global(wildlife_port+Vector3.UP*.12))
	game.player.rotation.y = PI*.5
	Input.action_press(&"move_forward")
	for _frame in 110:
		await physics_frame
	Input.action_release(&"move_forward")
	var walkway_position := room.to_local(game.player.global_position)
	assert(walkway_position.x<wildlife_port.x-6.0 and absf(walkway_position.z)<.1)
	assert(absf(walkway_position.y)<.08 and room.contains_position(game.player.global_position))
	assert(room._payloads.keys().any(func(id): return room._factory.catalog[id].source==&"fauna" and room._factory.catalog[id].variant>=FaunaSpecies.FIRST))

	assert(max_loaded>=4 and max_loaded<=Room.MAX_VISIBLE)
	room.update_case(room.entry_position())
	assert(room.active_title().is_empty() and not room._payloads.has(12))
	assert(room._static_specimens[12].visible,"the distant original silhouette returns immediately after eviction")
	assert(not game._save_campaign(false) and not FileAccess.file_exists(State))
	_key(KEY_ESCAPE,true)
	await process_frame
	_key(KEY_ESCAPE,false)
	assert(is_instance_valid(room) and game.menu_card.visible)
	game.main_menu_button.pressed.emit()
	await _wait_workshop_transfer(game)
	assert(not is_instance_valid(game._surface_workshop) and (not is_instance_valid(room) or room.is_queued_for_deletion()),"leave clears the active room after the enclosed transfer")
	# queue_free runs at the end of the frame, not at the process_frame signal.
	await process_frame
	await process_frame
	assert(not is_instance_valid(room),"the queued room is released")
	assert(game.menu.visible and game._title_screen.visible and not game.menu_card.visible,"leaving a title-launched workshop restores the actual title screen")
	assert(not game.playing and not game.started and not FileAccess.file_exists(State))
	assert(game.player.global_position.is_equal_approx(origin))
	game._workshop_button.pressed.emit()
	await _wait_workshop_transfer(game)
	await process_frame
	assert(game.playing and game._surface_workshop.contains_position(game.player.global_position))
	game._pause(false)
	assert(is_instance_valid(game._surface_workshop) and game.menu_card.visible)
	game.main_menu_button.pressed.emit()
	await _wait_workshop_transfer(game)
	assert(game.player.global_position.is_equal_approx(origin))
	assert(not FileAccess.file_exists(State))
	print("CRACKSHOT WORKSHOP GALLERY PASS: ",distinct.size()," fixed models, ",families.size()," walkable sections, always-visible baked geometry, actual scale fit, bounded nearby originals, no campaign writes")
	game.free()
	quit(0)

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
