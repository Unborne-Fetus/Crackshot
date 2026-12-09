extends SceneTree

const Room := preload("res://scripts/workshop_model_room.gd")

func _initialize() -> void:
	call_deferred("_run")

func _fill(room: Room, at: Vector3, look: Vector3 = Vector3.ZERO) -> void:
	for i in Room.MAX_VISIBLE:
		var previous := room._payloads.keys()
		room.update_case(at,look)
		assert(room._payloads.size()<=Room.MAX_VISIBLE)
		var added := room._payloads.keys().filter(func(id: int) -> bool: return not id in previous)
		assert(added.size()<=Room.IMMEDIATE_LOAD_BUDGET,"respect immediate-load budget")
		if added.size()>1:
			var local := room.to_local(at)
			for id: int in added:
				var base: Vector3 = room._positions[id]
				var delta := Vector2(base.x-local.x,base.z-local.z)
				var shell := (delta.abs()-room._display_half_widths[id]).max(Vector2.ZERO).length()
				assert(shell<Room.IMMEDIATE_SHELL,"only immediate neighbors may load in batches")

func _run() -> void:
	assert(is_equal_approx(Room.FACING_LOAD_RADIUS,400.0) and Room.MAX_VISIBLE==40 and is_equal_approx(Room.CAMERA_FAR,1000.0),"requested 400 m detail range, 40-model cap and 1000 m camera")
	var room := Room.new()
	root.add_child(room)
	# Track the original report exhibit across presentation-title changes
	# (Scourge Of The Caldera became The Paper Volcano in Field Test 767).
	const REPORT_SPECIMEN_ID := "commander_7"
	var id := -1
	for index in room._factory.catalog.size():
		if room._factory.catalog[index].id==REPORT_SPECIMEN_ID:
			id=index
			break
	assert(id>=0,"the original report exhibit must remain in the Workshop catalog")
	# Use the current catalog layout, not a coordinate that may become
	# adjacent to the exhibit when a museum wing is reorganized.
	var target: Vector3 = room._positions[id]
	var axis: Vector3 = Room.AXES[room._case_wings[id]]
	var cross := Vector3(-axis.z,0.0,axis.x)
	var feet := Vector3.ZERO
	var facing := Vector3.ZERO
	for offset: float in [24.,32.,40.,48.,56.,64.]:
		for side: float in [1.1,-1.7,2.3,-.6]:
			var local := -axis*offset+cross*side+Vector3.UP*.1
			var delta := Vector2(target.x-local.x,target.z-local.z)
			if not room.contains_position(room.to_global(local)):
				continue
			if delta.length()<=Room.DISTANT_INSPECTION_START or delta.length()>Room.FACING_LOAD_RADIUS:
				continue
			if is_finite(Room.unoriented_detail_score(delta,room._display_half_widths[id])):
				continue
			var direction := delta.normalized()
			var uniquely_centered := true
			for other: int in room._positions.size():
				if other==id or room._positions[other].y>=Room.ROOF:
					continue
				var p: Vector3 = room._positions[other]
				var ray := Vector2(p.x-local.x,p.z-local.z)
				if ray.length()>Room.DISTANT_INSPECTION_START and direction.dot(ray.normalized())>.99999:
					uniquely_centered=false
					break
			if uniquely_centered:
				feet=room.to_global(local)
				facing=(room.global_basis*Vector3(direction.x,0.0,direction.y)).normalized()
				break
		if not facing.is_zero_approx():
			break
	assert(not facing.is_zero_approx(),"find a walkable distant inspection pose in the current catalog")
	_fill(room,feet)
	assert(room._static_specimens[id].visible and not room._payloads.has(id),"proved distance-only cap hides the original")
	var nearest_name := room.active_title()
	_fill(room,feet,facing)
	assert(room._payloads.has(id) and not room._static_specimens[id].visible,"observable specimen promotes to the detailed original")
	assert(room.active_title()==nearest_name,"render prioritization does not change the nearest plinth caption or report context")
	var found := {}
	var old := room._payloads.keys()
	for i in 6:
		room.update_case(feet,facing.rotated(Vector3.UP,deg_to_rad(-.5 if i%2==0 else .5)))
		var swap := room._payloads.keys().filter(func(other: int) -> bool: return not other in old)
		assert(swap.is_empty(),"small panning must not churn the fine-model roster")
		assert(room._payloads.has(id))
		fill_visibility(room)
	var anchor: Vector2 = room._last_planar_look
	assert(anchor.is_equal_approx(Vector2(facing.x,facing.z).normalized()),"sub-degree pan preserves anchored heading")
	var intentional := facing.rotated(Vector3.UP,deg_to_rad(2.0))
	room.update_case(feet,intentional)
	assert(not room._last_planar_look.is_equal_approx(anchor),"deliberate turning updates the anchor")
	_fill(room,feet,facing)
	# Real camera pitch must not collapse the forty-exhibit detail budget.
	# Preserve actual node identity, not merely the selected model name.
	var retained := room._payloads.duplicate()
	for pitch: Vector3 in [Vector3.UP,Vector3.DOWN,(Vector3.DOWN+facing*.05).normalized(),Vector3.UP]:
		room.update_case(feet+Vector3.UP*2.0,pitch)
		assert(room._payloads.size()==Room.MAX_VISIBLE,"near-vertical camera keeps the detailed roster")
		assert(room._payloads.has(id) and room._payloads[id]==retained[id],"pitching during a jump retains the inspected original")
		for loaded_id: int in retained:
			assert(room._payloads.get(loaded_id)==retained[loaded_id],"pitching alone must not reload settled models")
		fill_visibility(room)
	room.update_case(feet,Vector3.ZERO)
	assert(room._payloads.size()<Room.MAX_VISIBLE,"explicit proximity-only callers retain the old bounded behavior")
	_fill(room,feet,facing)
	var eligible := 0
	var local_feet := room.to_local(feet)
	for position: Vector3 in room._positions:
		if absf(position.y-local_feet.y)<=2.8 and Vector2(position.x-local_feet.x,position.z-local_feet.z).length_squared()<=Room.FACING_LOAD_RADIUS*Room.FACING_LOAD_RADIUS:
			eligible+=1
	assert(eligible>=Room.MAX_VISIBLE and room._payloads.size()==Room.MAX_VISIBLE,"the expanded budget fills with forty eligible live models")
	var nearby := room.inspect_position(id)
	_fill(room,nearby,-facing)
	assert(room._payloads.has(id) and not room._static_specimens[id].visible and room._active_id==id,
		"the model beside the player stays fully detailed even when looking down the aisle")
	for i in room._positions.size():
		if room._positions[i].y>=Room.ROOF:
			assert(not room._payloads.has(i),"never load full-detail infrastructure through the ceiling")
		if room._static_specimens[i].visible:
			found[i] = true
	assert(found.size()==room._positions.size()-room._payloads.size())
	print("CRACKSHOT WORKSHOP FACING LOD PASS: report-wing baseline proxy replaced when viewed; nearby full detail, forty-model cap and no jitter churn")
	quit()

func fill_visibility(room: Room) -> void:
	for i in room._positions.size():
		assert(room._static_specimens[i].visible!=room._payloads.has(i))
