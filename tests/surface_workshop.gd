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

func _run() -> void:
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
	expect(count==155,"only the two cobble pads and three brick fronts leave the atlas batches")
	var detail := room.get_node("MasonryDetail") as MeshInstance3D
	expect(detail!=null and detail.mesh.get_surface_count()==1 and detail.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"five masonry samples add a single non-shadow-casting mesh surface")
	var geometry := detail.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = geometry[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = geometry[Mesh.ARRAY_NORMAL]
	expect(vertices.size()>8000 and vertices.size()<22500 and vertices.size()==normals.size(),
		"hard cap on genuinely cut geometry; no repeat draw per stone")
	for sample: Dictionary in room._stations:
		var is_cobble: bool = String(sample.key).begins_with("cobble_")
		if not is_cobble and not String(sample.key).begins_with("brick_"):
			continue
		var center: Vector3 = sample.pad if is_cobble else sample.wall
		var dims: Vector3 = WORKSHOP.PAD_SIZE if is_cobble else WORKSHOP.WALL_SIZE
		var axis := Vector3.UP if is_cobble else Vector3.BACK
		var plane := (center+dims*.5).dot(axis)
		var recessed := 0
		var beveled := 0
		for j: int in range(vertices.size()):
			var loc := (vertices[j]-center).abs()
			if loc.x>dims.x*.5+.0001 or loc.y>dims.y*.5+.0001 or loc.z>dims.z*.5+.0001:
				continue
			var depth := plane-vertices[j].dot(axis)
			recessed += int(depth>.033 and depth<.037)
			var alignment := normals[j].dot(axis)
			beveled += int(depth>=-.0001 and depth<.033 and alignment>.07 and alignment<.98)
		expect(recessed>50 and beveled>50,"mesh has recessed joints and rounded edges for %s" % sample.key)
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
	pl.queue_free()
	room.queue_free()
	if errors==0:
		print("CRACKSHOT SURFACE WORKSHOP PASS: 80 actual floor, wall, and summit contacts; enclosed shell, four atlas batches and five true masonry relief faces")
	quit(1 if errors>0 else 0)
