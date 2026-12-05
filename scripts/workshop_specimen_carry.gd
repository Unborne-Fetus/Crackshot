extends RefCounted
## Temporary, local staging. A specimen keeps its original display model
## and slot in the detail budget; this is not a campaign or design edit.
const DisplayScale := preload("res://scripts/workshop_display_scale.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const STATION := Vector3(4.50,0,4.31)
const TABLE_HEIGHT := .88
const MODEL_LIMIT := Vector3(2.48,1.68,2.48)
const STATION_REACH := 2.32
const CARRY_RADIUS := 3.85
const SOURCE_KINDS := [&"fauna",&"canopy",&"understory",&"polisher"]

var specimen := -1
var stage := false
var _drop_at := Vector3.ZERO
var _node: Node3D

func build(room: Node3D, steel: Material, shell: Material, border: Material) -> void:
	room._box(STATION+Vector3.UP*.43,Vector3(2.75,.86,2.75),steel,"SpecimenStagingTable",true)
	room._box(STATION+Vector3.UP*.865,Vector3(2.72,.03,2.72),shell,"SpecimenStageInset")
	room._box(STATION+Vector3(0,.71,-1.38),Vector3(2.60,.042,.034),border,"SpecimenStageStripe")
	var plaque: Label3D = room._cloth_label("MODEL STAGING / V TO PICK UP OR SET DOWN",STATION+Vector3(0,1.11,-1.38),
		Color("#9fdfeb"),.006,12.0)
	plaque.rotation.y = PI
	SignFit.fit(plaque,Vector2(2.60,.26))

func _eligible(room: Node3D,id: int) -> bool:
	return id>=0 and id<room._factory.catalog.size()

func _at_drop(room: Node3D, feet: Vector3) -> bool:
	return room.to_local(feet).distance_to(_drop_at)<3.0

func _floor_drop(room: Node3D, feet: Vector3, eye: Transform3D) -> Variant:
	var direction := -eye.basis.z
	var horizontal := Vector3(direction.x,0,direction.z)
	if horizontal.length_squared()<.001:
		return null
	horizontal=horizontal.normalized()
	var near := feet+horizontal*1.25
	var space := room.get_world_3d().direct_space_state
	# Do not allow a carried model to teleport across an intervening wall.
	var obstruction := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet+Vector3.UP*.5,near+Vector3.UP*.5,1))
	if not obstruction.is_empty():
		return null
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(near+Vector3.UP*.45,near-Vector3.UP*1.25,1))
	if hit.is_empty() or hit.normal.y<.75:
		return null
	var bounds: AABB = room._authored_bounds[specimen]
	var size := bounds.size*DisplayScale.ratio(bounds)*_stage_scale(room)
	var volume := BoxShape3D.new()
	volume.size=Vector3(maxf(.03,size.x-.035),maxf(.03,size.y-.035),maxf(.03,size.z-.035))
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape=volume
	query.collision_mask=1
	query.transform=Transform3D(room.global_basis.orthonormalized(),Vector3(hit.position)+Vector3.UP*(.025+size.y*.5))
	if not space.intersect_shape(query,1).is_empty():
		return null
	return room.to_local(hit.position)+Vector3.UP*.025

func _stage_scale(room: Node3D) -> float:
	var bounds: AABB = room._authored_bounds[specimen]
	var size := bounds.size*DisplayScale.ratio(bounds)
	return minf(1.0,minf(MODEL_LIMIT.x/maxf(.01,size.x),minf(MODEL_LIMIT.y/maxf(.01,size.y),MODEL_LIMIT.z/maxf(.01,size.z))))

func _at_station(room: Node3D, feet: Vector3) -> bool:
	var local: Vector3 = room.to_local(feet)
	return absf(local.y)<.66 and local.distance_to(STATION)<STATION_REACH

func _at_source(room: Node3D, feet: Vector3) -> bool:
	var local: Vector3 = room.to_local(feet)
	var source: Vector3 = room._positions[specimen]
	return absf(local.y-source.y)<.66 and local.distance_to(source)<3.28

func _faced_case(room: Node3D, feet: Vector3, eye: Transform3D) -> int:
	var local: Vector3 = room.to_local(feet)
	var best := .80
	var result := -1
	for id in room._positions.size():
		var stand: Vector3 = room._positions[id]
		if absf(stand.y-local.y)>.66 or stand.distance_squared_to(local)>CARRY_RADIUS*CARRY_RADIUS:
			continue
		var bounds: AABB = room._authored_bounds[id]
		var point: Vector3 = room.to_global(stand+Vector3.UP*(.73+minf(bounds.size.y*.5,1.4)))
		var similarity := (-eye.basis.z).dot((point-eye.origin).normalized())
		if similarity>best:
			var space := room.get_world_3d().direct_space_state
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye.origin,point,1))
			if not hit.is_empty() and hit.collider.name!=StringName("InspectionPlinth%dBody"%id) and hit.collider.name!=StringName("Specimen%dBody"%id):
				continue
			result = id
			best = similarity
	return result

func hint(room: Node3D, feet: Vector3, eye: Transform3D) -> String:
	if is_instance_valid(_node):
		if stage:
			return "V: PICK UP STAGED MODEL" if _at_drop(room,feet) else ""
		if _at_station(room,feet):
			return "V: SET MODEL ON TABLE"
		if _at_source(room,feet):
			return "V: RETURN TO PLINTH"
		return "V: SET MODEL DOWN" if _floor_drop(room,feet,eye)!=null else "FIND A CLEAR SURFACE TO SET MODEL DOWN"
	var id := _faced_case(room,feet,eye)
	return "V: PICK UP MODEL" if id>=0 and _eligible(room,id) else ""

func toggle(room: Node3D,feet: Vector3,eye: Transform3D) -> void:
	if is_instance_valid(_node):
		if stage:
			if _at_drop(room,feet):
				stage = false
				follow(room,eye)
		elif _at_station(room,feet):
			stage = true
			_drop_at = STATION+Vector3.UP*TABLE_HEIGHT
			_node.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*_stage_scale(room)),_drop_at)
		elif _at_source(room,feet):
			restore(room)
		else:
			var at: Variant = _floor_drop(room,feet,eye)
			if at!=null:
				stage = true
				_drop_at = at
				_node.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*_stage_scale(room)),_drop_at)
		return
	var id := _faced_case(room,feet,eye)
	if id<0 or not _eligible(room,id):
		return
	if not room._payloads.has(id):
		# The looked-at eligible model is allowed to load even if the normal
		# proximity streamer has not reached its slot yet.
		if room._payloads.size()>=room.MAX_VISIBLE:
			var farthest := -1
			var farthest_distance := -1.0
			for loaded: int in room._payloads.keys():
				var distance: float = room.to_global(room._positions[loaded]).distance_squared_to(feet)
				if distance>farthest_distance:
					farthest_distance = distance
					farthest = loaded
			if farthest>=0:
				var evicted: Node3D = room._payloads[farthest]
				evicted.get_parent().remove_child(evicted)
				evicted.queue_free()
				room._payloads.erase(farthest)
				room._static_specimens[farthest].show()
		room._build_specimen(id)
	_node = room._payloads[id] as Node3D
	specimen = id
	room._specimen_colliders[id].collision_layer = 0
	_node.reparent(room,false)
	follow(room,eye)

func follow(room: Node3D, eye: Transform3D) -> void:
	if not is_instance_valid(_node) or stage:
		return
	var bounds: AABB = room._authored_bounds[specimen]
	# Use a compact hand-held preview so the full tabletop model does
	# not obscure traversal. It returns to exact display scale on stage.
	var displayed := bounds.size*DisplayScale.ratio(bounds)
	var extent := maxf(displayed.x,maxf(displayed.y,displayed.z))
	var preview := minf(1.,.66/maxf(.10,extent))
	_node.global_transform = Transform3D(eye.basis.orthonormalized().scaled(Vector3.ONE*preview),
		eye*Vector3(.44,-.39,-.94))

func restore(room: Node3D) -> void:
	if is_instance_valid(_node):
		_node.reparent(room._mounts[specimen],false)
		_node.transform = Transform3D.IDENTITY
	if specimen>=0:
		room._specimen_colliders[specimen].collision_layer = 1
	_node = null
	specimen = -1
	stage = false
