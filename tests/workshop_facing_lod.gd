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
	var id := -1
	for index in room._factory.catalog.size():
		if room._factory.catalog[index].title=="Scourge Of The Caldera":
			id=index
			break
	assert(id>=0)
	# The report strips exact room coordinates. This reproducible same-wing
	# witness faces Scourge down the aisle, with closer stands behind and
	# across the lane. Distance-only selection fails at this settled pose.
	var feet := room.to_global(Vector3(24.,.1,1.))
	var facing := feet.direction_to(room._mounts[id].global_position)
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
