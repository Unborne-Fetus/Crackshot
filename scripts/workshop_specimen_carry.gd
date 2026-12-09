extends RefCounted
## Temporary, local staging. A specimen keeps its original display model
## and slot in the detail budget; this is not a campaign or design edit.
const DisplayScale := preload("res://scripts/workshop_display_scale.gd")
const FieldAudio := preload("res://scripts/field_audio.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const STATION := Vector3(4.50,0,4.31)
const TABLE_HEIGHT := .88
const MODEL_LIMIT := Vector3(2.48,1.68,2.48)
const STATION_REACH := 2.32
const CARRY_RADIUS := 3.85
const SOURCE_KINDS := [&"fauna",&"canopy",&"understory",&"polisher"]

var specimen := -1
const MAX_LOANS := 8
var staged: Dictionary = {}
# Visual settling only: final placement is still validated and reserved.
const DROP_GRAVITY := 9.8
const DROP_MAX_HEIGHT := .65
const AIM_DROP_REACH := 3.8
var _settling: Dictionary = {}
var _node: Node3D

func build(room: Node3D, steel: Material, shell: Material, border: Material) -> void:
	room._box(STATION+Vector3.UP*.43,Vector3(2.75,.86,2.75),steel,"SpecimenStagingTable",true)
	room._box(STATION+Vector3.UP*.865,Vector3(2.72,.03,2.72),shell,"SpecimenStageInset")
	room._box(STATION+Vector3(0,.71,-1.38),Vector3(2.60,.042,.034),border,"SpecimenStageStripe")
	# Seat the instructions on the front fascia, below the stripe and
	# away from the tabletop's specimen handoff area.
	var plaque_center := STATION+Vector3(0,.49,-1.386)
	room._box(plaque_center,Vector3(2.66,.34,.036),shell,"SpecimenStageCaptionPlaque")
	var caption: Label3D = room._cloth_label("MODEL STAGING / V TO PICK UP OR SET DOWN",plaque_center+Vector3.FORWARD*.030,
		Color("#9fdfeb"),.006,12.0)
	caption.name = "SpecimenStageCaption"
	caption.rotation.y = PI
	SignFit.fit(caption,Vector2(2.60,.26))

func _eligible(room: Node3D,id: int) -> bool:
	return id>=0 and id<room._factory.catalog.size()

func reserved(id: int) -> bool:
	return id==specimen or staged.has(id)

func reserved_count() -> int:
	return staged.size()+int(specimen>=0)

func _stage_size(room: Node3D,id: int) -> Vector3:
	var bounds: AABB = room._authored_bounds[id]
	return bounds.size*DisplayScale.ratio(bounds)*_stage_scale(room,id)

func _clear_stage(room: Node3D,at: Vector3,id: int) -> bool:
	var size := _stage_size(room,id)
	var volume := AABB(at-Vector3(size.x*.5,0,size.z*.5),size).grow(.025)
	for other: int in staged:
		var position: Vector3 = staged[other]
		var dimensions := _stage_size(room,other)
		if volume.intersects(AABB(position-Vector3(dimensions.x*.5,0,dimensions.z*.5),dimensions)):
			return false
	return true

func _table_drop(room: Node3D) -> Variant:
	var size := _stage_size(room,specimen)
	for offset: Vector2 in [Vector2.ZERO,Vector2(-.85,-.85),Vector2(.85,-.85),Vector2(-.85,.85),Vector2(.85,.85),Vector2(-.9,0),Vector2(.9,0)]:
		if absf(offset.x)+size.x*.5>1.35 or absf(offset.y)+size.z*.5>1.35:
			continue
		var at := STATION+Vector3(offset.x,TABLE_HEIGHT,offset.y)
		if _clear_stage(room,at,specimen):
			return at
	return null

func _pick_staged(room: Node3D,feet: Vector3,eye: Transform3D,allow_nearest: bool) -> int:
	var best := .70
	var result := -1
	var nearest := -1
	var distance := 3.0
	for id: int in staged:
		var at: Vector3 = staged[id]
		var position: Vector3 = room.to_global(at)
		var reach := feet.distance_to(position)
		if reach>=3.0 or absf(position.y-feet.y)>1.55:
			continue
		var target := position+Vector3.UP*_stage_size(room,id).y*.5
		var hit := room.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye.origin,target,1))
		if not hit.is_empty():
			continue
		var aim := (-eye.basis.z).dot((target-eye.origin).normalized())
		if aim>best:
			best=aim
			result=id
		if reach<distance:
			distance=reach
			nearest=id
	return result if result>=0 or not allow_nearest else nearest

func _floor_drop(room: Node3D, feet: Vector3, eye: Transform3D) -> Variant:
	var direction := -eye.basis.z
	var horizontal := Vector3(direction.x,0,direction.z)
	if horizontal.length_squared()<.001:
		return null
	horizontal=horizontal.normalized()
	var space := room.get_world_3d().direct_space_state
	# Prefer the clear surface under the reticle. The first solid hit
	# prevents placing a model through a wall or onto a hidden shelf.
	if direction.y<-.08:
		var aimed:=space.intersect_ray(PhysicsRayQueryParameters3D.create(eye.origin,eye.origin+direction.normalized()*AIM_DROP_REACH,1))
		if not aimed.is_empty() and aimed.normal.y>=.75 and Vector2(aimed.position.x-feet.x,aimed.position.z-feet.z).length()>=.75:
			var target:Variant=_validate_drop(room,aimed)
			if target!=null:
				return target
	var near := feet+horizontal*1.25
	# Do not allow a carried model to teleport across an intervening wall.
	var obstruction := space.intersect_ray(PhysicsRayQueryParameters3D.create(feet+Vector3.UP*.5,near+Vector3.UP*.5,1))
	if not obstruction.is_empty():
		return null
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(near+Vector3.UP*.45,near-Vector3.UP*1.25,1))
	return _validate_drop(room,hit)

func _validate_drop(room:Node3D,hit:Dictionary) -> Variant:
	if hit.is_empty() or hit.normal.y<.75:
		return null
	var space:=room.get_world_3d().direct_space_state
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
	var at: Vector3 = room.to_local(hit.position)+Vector3.UP*.025
	return at if _clear_stage(room,at,specimen) else null

func _stage_scale(room: Node3D,id: int = -1) -> float:
	var bounds: AABB = room._authored_bounds[specimen if id<0 else id]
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
		if reserved(id):
			continue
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
		if _at_source(room,feet):
			return "V: RETURN TO PLINTH"
		if _at_station(room,feet) and _table_drop(room)!=null:
			return "V: SET MODEL ON TABLE"
		return "V: SET MODEL DOWN" if _floor_drop(room,feet,eye)!=null else "FIND A CLEAR SURFACE TO SET MODEL DOWN"
	var id := _faced_case(room,feet,eye)
	if _pick_staged(room,feet,eye,id<0)>=0:
		return "V: PICK UP STAGED MODEL"
	if id>=0 and _eligible(room,id):
		return "V: PICK UP MODEL" if reserved_count()<MAX_LOANS else "RETURN A STAGED MODEL FIRST"
	return ""

func _drop_height(room: Node3D,at: Vector3,id: int) -> float:
	# Validate the entire vertical swept volume, not just the landing.
	# If a low ceiling/fixture prevents settling, use the exact safe pose.
	var size := _stage_size(room,id)
	for height: float in [DROP_MAX_HEIGHT,.32,.12]:
		var swept := size+Vector3.UP*height
		var volume := AABB(at-Vector3(size.x*.5,0,size.z*.5),swept)
		var occupied := false
		for other: int in staged:
			var position: Vector3 = staged[other]
			var dimensions := _stage_size(room,other)
			if volume.intersects(AABB(position-Vector3(dimensions.x*.5,0,dimensions.z*.5),dimensions)):
				occupied=true
				break
		if occupied:
			continue
		var shape := BoxShape3D.new()
		shape.size=Vector3(maxf(.03,swept.x-.035),maxf(.03,swept.y-.035),maxf(.03,swept.z-.035))
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape=shape
		query.collision_mask=1
		query.transform=Transform3D(room.global_basis.orthonormalized(),room.to_global(at+Vector3.UP*swept.y*.5))
		if room.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
			return height
	return 0.0

func _put_down(room: Node3D,at: Vector3,settle: bool = false) -> void:
	var height := _drop_height(room,at,specimen) if settle else 0.0
	_node.transform=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*_stage_scale(room)),at+Vector3.UP*height)
	staged[specimen]=at
	if height>0.0:
		_settling[specimen]=Vector2(height,0.0)
	elif settle:
		_play_landing(room,at)
	specimen=-1
	_node=null

func _play_landing(room: Node3D,at: Vector3) -> void:
	# The quiet mechanical tap belongs to the validated contact, not the player.
	var voice := FieldAudio.spatial(room,&"lift_latch",room.to_global(at+Vector3.UP*.035),-22.0,7.0)
	if is_instance_valid(voice):
		voice.name = &"SpecimenLandingFoley"
		voice.unit_size = 1.85
		voice.pitch_scale = .83

func advance_drops(room: Node3D,delta: float) -> void:
	if not is_finite(delta) or delta<=0.0:
		return
	for id: int in _settling.keys():
		var payload: Node3D = room._payloads.get(id)
		if not is_instance_valid(payload) or not staged.has(id):
			_settling.erase(id)
			continue
		var state: Vector2 = _settling[id]
		var elapsed := state.y+delta
		var remaining := maxf(0.0,state.x-.5*DROP_GRAVITY*elapsed*elapsed)
		var at: Vector3 = staged[id]
		payload.position=at+Vector3.UP*remaining
		if remaining<=0.0:
			_settling.erase(id)
			_play_landing(room,at)
		else:
			_settling[id]=Vector2(state.x,elapsed)

func toggle(room: Node3D,feet: Vector3,eye: Transform3D) -> void:
	if is_instance_valid(_node):
		if _at_source(room,feet):
			_restore_one(room,specimen)
			specimen=-1
			_node=null
			return
		var at: Variant = _table_drop(room) if _at_station(room,feet) else null
		var floor_placement := at==null
		if floor_placement:
			at=_floor_drop(room,feet,eye)
		if at!=null:
			_put_down(room,at,true)
		return
	var id := _faced_case(room,feet,eye)
	var staged_id := _pick_staged(room,feet,eye,id<0)
	if staged_id>=0:
		specimen=staged_id
		_node=room._payloads[specimen] as Node3D
		staged.erase(specimen)
		_settling.erase(specimen)
		follow(room,eye)
		return
	if id<0 or not _eligible(room,id) or reserved_count()>=MAX_LOANS:
		return
	if not room._payloads.has(id):
		# The looked-at eligible model is allowed to load even if the normal
		# proximity streamer has not reached its slot yet.
		if room._payloads.size()>=room.MAX_VISIBLE:
			var farthest := -1
			var farthest_distance := -1.0
			for loaded: int in room._payloads.keys():
				if reserved(loaded):
					continue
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
	if not is_instance_valid(_node):
		return
	var bounds: AABB = room._authored_bounds[specimen]
	# Use a compact hand-held preview so the full tabletop model does
	# not obscure traversal. It returns to exact display scale on stage.
	var displayed := bounds.size*DisplayScale.ratio(bounds)
	var extent := maxf(displayed.x,maxf(displayed.y,displayed.z))
	var preview := minf(1.,.66/maxf(.10,extent))
	_node.global_transform = Transform3D(eye.basis.orthonormalized().scaled(Vector3.ONE*preview),
		eye*Vector3(.44,-.39,-.94))

func _restore_one(room: Node3D,id: int) -> void:
	if id<0:
		return
	var payload: Node3D = room._payloads.get(id)
	if is_instance_valid(payload):
		payload.reparent(room._mounts[id],false)
		payload.transform=Transform3D.IDENTITY
	room._specimen_colliders[id].collision_layer=1

func restore(room: Node3D) -> void:
	for id: int in staged:
		_restore_one(room,id)
	staged.clear()
	_settling.clear()
	_restore_one(room,specimen)
	_node=null
	specimen=-1
