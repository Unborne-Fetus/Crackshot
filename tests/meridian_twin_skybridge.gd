extends SceneTree

const Arena := preload("res://scripts/arena.gd")
const Player := preload("res://scripts/player.gd")
const Hub := preload("res://scripts/meridian_twin_keels.gd")
var failures := 0

func _initialize() -> void:
	call_deferred(&"_run")

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("TWIN KEELS BRIDGE FAIL: ",message)

func _trace(hub: Node3D,a: Vector3,b: Vector3,exclude: RID) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(hub.to_global(a),hub.to_global(b),1,[exclude])
	return hub.get_world_3d().direct_space_state.intersect_ray(ray)

func _walk(hub: Node3D,actor: CharacterBody3D,target: Vector3) -> bool:
	var goal := hub.to_global(target)
	for _frame in 970:
		await physics_frame
		var level := hub.to_local(actor.global_position)
		var flat := goal-actor.global_position
		flat.y = 0.0
		if flat.length()<.28 and absf(level.y-target.y)<.19 and actor.is_on_floor():
			return true
		if level.y<target.y-.45:
			return false
		var move := flat.normalized()*minf(12.0,flat.length()*22.0)
		actor.velocity = Vector3(move.x,maxf(actor.velocity.y-.5,-20.0),move.z)
		actor.move_and_slide()
	printerr("Bridge traversal stopped near ",hub.to_local(actor.global_position)," headed to ",target)
	return false

func _bridge_wayfinding(hub: Node3D, bridge: Node, exclude: RID) -> void:
	var board := bridge.get_node_or_null("BridgeRouteBoard") as MeshInstance3D
	var mounts := bridge.find_children("BridgeRouteMount*","MeshInstance3D",false,false)
	_check(board!=null and mounts.size()==2,"center bridge clearance has one backed panel and two mount tabs")
	if board==null:
		return
	var bounds := board.transform*board.get_aabb()
	var support := bridge.get_node("BridgeRouteBoardBody")
	_check(bounds.position.y>Hub.DECK_Y+3.5,"route board leaves the existing minimum headroom")
	for side: float in [-1.,1.]:
		var label_name := "BridgePortDestination" if side>0.0 else "BridgeStarboardDestination"
		var label := bridge.get_node_or_null(label_name) as Label3D
		_check(label!=null,"destination available from side %s" % side)
		if label==null:
			continue
		var source := label.position + Vector3.RIGHT*side*22.0 + Vector3.DOWN*2.2
		var hit := _trace(hub,source,label.position+Vector3.LEFT*side*.05,exclude)
		var before := _trace(hub,source,label.position,exclude)
		_check(before.is_empty() and hit.get("collider")==support,
			"destination is legible from the previous corridor and seated on solid backing")
		var measured := preload("res://scripts/physical_sign_fit.gd").dimensions(label)
		_check(label.basis.z.dot(Vector3.RIGHT*side)>.999 and not label.double_sided and not label.no_depth_test
			and measured.x<=bounds.size.z-.36 and measured.y<=bounds.size.y-.10,
			"one-sided destination lettering fits its physical face")
	for mount:MeshInstance3D in mounts:
		var box := mount.transform*mount.get_aabb()
		_check(absf(box.position.y-bounds.end.y)<.002 and absf(box.end.y-(Hub.DECK_Y+4.66))<.002
			and absf(box.get_center().x-bounds.get_center().x)<.002,
			"mount bridges the exact board top and transverse rib underside")
	_check(_trace(hub,Vector3(-18.,Hub.DECK_Y+3.5,0),Vector3(18.,Hub.DECK_Y+3.5,0),exclude).is_empty(),
		"new board does not obstruct the center clearance")

# Check the exterior roof bay captured by the playtest, separately from
# the enclosed corridor below. Keep both a walkable top and a solid bowl.
func _marked_roof_bay(hub: Node3D,bridge: Node,exclude: RID) -> void:
	var roof: StaticBody3D = bridge.get_node("BridgeRoofBody")
	var bowl: StaticBody3D = hub.get_node("OpenSkyCircularTrack/StructuralRaceBowlBody")
	var feet_y := Hub.DECK_Y+5.495
	var shape := CapsuleShape3D.new()
	shape.height = Player.STAND_HEIGHT
	shape.radius = Player.BODY_RADIUS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	query.exclude = [exclude]
	var state := hub.get_world_3d().direct_space_state
	var clear := 0
	var total := 0
	for col in range(-12,13):
		for row in range(-5,6):
			var p := Vector3(-57.11+float(col)*.2,feet_y,2.048+float(row)*.2)
			var foot := _trace(hub,p+Vector3.UP*.4,p-Vector3.UP*.4,exclude)
			var above := _trace(hub,p+Vector3.UP*.4,p+Vector3.UP*12.0,exclude)
			total += 1
			if foot.get("collider")!=roof or absf(hub.to_local(foot.position).y-feet_y)>.03 or above.get("collider")!=bowl:
				continue
			# The same concave bowl is solid from its other side too; the
			# top roadway can be hit first by a ray from above the structure.
			var hit: Vector3 = hub.to_local(above.position)
			var below := _trace(hub,hit+Vector3.UP*.10,hit-Vector3.UP*.10,exclude)
			if below.get("collider")!=bowl or hit.y-feet_y<Player.STAND_HEIGHT+.1:
				continue
			var center := p+Vector3.UP*(Player.STAND_HEIGHT*.5+.06)
			query.transform = Transform3D(Basis.IDENTITY,hub.to_global(center))
			query.motion = Vector3.ZERO
			if not state.intersect_shape(query,1).is_empty():
				continue
			var free := true
			for heading in 8:
				var theta := TAU*float(heading)/8.0
				query.motion = hub.global_basis*Vector3(cos(theta),0,sin(theta))*.23
				if state.cast_motion(query)[0]<.999:
					free = false
					break
			clear += int(free)
	_check(clear==total,"marked roof bay: %d/%d solid floor, two-sided bowl and eight-way standing clearance"%[clear,total])


func _run() -> void:
	var arena := Arena.new()
	root.add_child(arena)
	arena.build()
	arena.set_ai_active(false)
	var hub: Node3D = arena.open_world.base._new_hub
	_check(is_instance_valid(hub) and hub.has_node("SkybridgeBelowTrack"),
		"the current Meridian scene contains its live skybridge")
	if not is_instance_valid(hub) or not hub.has_node("SkybridgeBelowTrack"):
		quit(1)
		return
	var bridge := hub.get_node("SkybridgeBelowTrack")
	var actor := CharacterBody3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .32
	capsule.height = 1.72
	var shape := CollisionShape3D.new()
	shape.position.y = .86
	shape.shape = capsule
	actor.floor_snap_length = .30
	actor.collision_mask = 1
	actor.collision_layer = 0
	actor.add_child(shape)
	root.add_child(actor)
	actor.global_position = hub.to_global(Vector3(-62.0,Hub.DECK_Y+.04,0.0))
	for frame in 5:
		await physics_frame
		actor.velocity.y -= .20
		actor.move_and_slide()
	var excluded := actor.get_rid()
	_bridge_wayfinding(hub,bridge,excluded)
	_marked_roof_bay(hub,bridge,excluded)
	var rays := 0
	for x: float in [-66.54,-54.0,-38.0,-21.0,2.0,22.0,44.0,65.0,69.5]:
		for z: float in [-3.2,0.0,3.2]:
			var sample := Vector3(x,Hub.DECK_Y,z)
			var floor_hit := _trace(hub,sample+Vector3.UP*.28,sample-Vector3.UP*.16,excluded)
			var roof_hit := _trace(hub,sample+Vector3.UP*4.4,sample+Vector3.UP*5.57,excluded)
			_check(not floor_hit.is_empty() and absf(hub.to_local(floor_hit.position).y-Hub.DECK_Y)<.04,
				"level walkway contact across necks and span %s"%str(sample))
			_check(not roof_hit.is_empty() and bridge.is_ancestor_of(roof_hit.collider),
				"solid bridge soffit across necks and span %s"%str(sample))
			rays += 2
		for side: float in [-1.,1.]:
			var eye := Vector3(x,Hub.DECK_Y+1.58,0.0)
			var wall := _trace(hub,eye,eye+Vector3.BACK*side*4.7,excluded)
			_check(not wall.is_empty() and bridge.is_ancestor_of(wall.collider),
				"both boundaries actually stop a crossing %s / %s"%[x,side])
			rays += 1
	_check(await _walk(hub,actor,Vector3(73.1,Hub.DECK_Y,0.0)),
		"real standing capsule walks through the museum doorway")
	_check(await _walk(hub,actor,Vector3(-67.0,Hub.DECK_Y,0.0)),
		"real standing capsule walks equally well toward the port return")
	# Walk the live exterior too, not just the 2.4 m patch surrounding
	# the marked frame. Stay between the two existing solid end caps.
	var roof_y := Hub.DECK_Y+5.495
	var port := Vector3(-65.5,roof_y,0.0)
	var starboard := Vector3(70.5,roof_y,0.0)
	actor.global_position = hub.to_global(port+Vector3.UP*.04)
	actor.velocity = Vector3.ZERO
	_check(await _walk(hub,actor,starboard),"real standing capsule can cross the full exterior roof to starboard")
	_check(await _walk(hub,actor,port),"same exterior roof remains clear in the reverse direction")
	if failures==0:
		print("CRACKSHOT TWIN KEELS BRIDGE PASS: live capsule both ways inside and on the roof, ",rays," solid boundary traces")
	quit(int(failures>0))
