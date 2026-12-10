extends SceneTree

const Arena := preload("res://scripts/commander_arena.gd")
const Boss := preload("res://scripts/commander.gd")
var failures := 0

class Runner extends CharacterBody3D:
	var active := true
	var health := 1000.0
	var is_crouched := false
	var commander: CharacterBody3D
	var hits: Array[int] = []
	var visible_sources: Array[bool] = []
	func take_damage(amount: float) -> void:
		health -= amount
		hits.append(Engine.get_physics_frames())
		visible_sources.append(is_instance_valid(commander._impact_field) and
			commander._impact_field.visible and commander._impact_field.get_child_count()>0)

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,note: String) -> void:
	if not ok:
		failures += 1
		printerr("COMMANDER SERIAL FAIL: ",note)

func _runner(room: Arena) -> Runner:
	var actor := Runner.new()
	actor.name = "ControlledRunner"
	var shell := CapsuleShape3D.new()
	shell.height = 1.8
	shell.radius = .33
	var collider := CollisionShape3D.new()
	collider.position.y = .9
	collider.shape = shell
	actor.add_child(collider)
	actor.position = Vector3(0,.04,19)
	room.add_child(actor)
	actor.add_to_group(&"player")
	return actor

func _check_warning_lock(boss: Boss,actor: Runner,wave: Dictionary,mark: Node3D,old_target: Vector3,acquired: Vector3) -> void:
	check(mark.visible and old_target.distance_to(acquired)>9.9
		and absf(acquired.x-actor.global_position.x-2.7)<.01 and not wave.has("unrevealed_flank"),
		"second ground warning chooses the player's current rooftop lane only as it appears")
	actor.global_position += Vector3(0,0,-8.0)
	boss._tick_pattern_queue(1.0/60.0)
	check((wave.target as Vector3).is_equal_approx(acquired) and mark.global_position.is_equal_approx(acquired+Vector3.UP*.075)
		and float(wave.time)>.65,
		"a visible ring stays on the same tile and still gives its normal full warning")

func _check_long_wake_warning(room: Arena,actor: Runner) -> void:
	var boss := Boss.new()
	boss.configure_commander(4)
	boss.position = Arena.BOSS
	room.add_child(boss)
	boss.set_arena_combat(0,room.global_position)
	boss.set_physics_process(false)
	boss.active = true
	boss.player = actor
	actor.commander = boss
	await physics_frame
	var original := actor.global_position
	boss._queue_signature(boss.global_position,original,original,Vector3.FORWARD,Vector3.RIGHT)
	check(boss._events.size()==2,"Long Wake uses its authored two-wave arena cue")
	var first: Dictionary = boss._events[0]
	var follow: Dictionary = boss._events[1]
	var mark := follow.marker as Node3D
	var old: Vector3 = follow.target
	check(first.marker.visible and not mark.visible and follow.has("unrevealed_flank"),"only the Long Wake follow-up waits for a live floor tile")
	actor.global_position += Vector3.LEFT*11.0
	var current := actor.global_position
	for i in 100:
		boss._tick_pattern_queue(1.0/60.0)
		if mark.visible:
			break
	var locked: Vector3 = follow.target
	check(mark.visible and locked.distance_to(old)>10.9 and absf(locked.x-current.x-3.8)<.01
		and float(follow.time)>.65,"delayed Long Wake ring reveals on the current lane with a full warning")
	actor.global_position += Vector3.FORWARD*7.0
	boss._tick_pattern_queue(1.0/60.0)
	check(locked.is_equal_approx(follow.target) and mark.global_position.is_equal_approx(locked+Vector3.UP*.075),
		"Long Wake visible warning stays locked to its impact tile")
	boss._clear_patterns()
	boss.free()
	actor.global_position = original
	actor.hits.clear()
	actor.visible_sources.clear()
	await physics_frame


func _check_delayed_floor_warning(room: Arena,actor: Runner,profile:int,signature:bool,kind:String,offset:Vector3) -> void:
	var boss := Boss.new()
	boss.configure_commander(profile)
	boss.position = Arena.BOSS
	room.add_child(boss)
	boss.set_arena_combat(0,room.global_position)
	boss.set_physics_process(false)
	boss.active = true
	boss.player = actor
	actor.commander = boss
	await physics_frame
	var original := actor.global_position
	if signature:
		boss._queue_signature(boss.global_position,original,original,Vector3.FORWARD,Vector3.RIGHT)
	else:
		# Odd Long Wake volleys use DOUBLE SURGE, not the signature.
		boss._sequence = 0
		boss._arena_driving_volley = true
		boss._shoot(original+Vector3.UP)
		boss._arena_driving_volley = false
	var label := "%d/%s %s" % [profile,signature,kind]
	var follow: Dictionary = {}
	for wave: Dictionary in boss._events:
		if String(wave.kind)==kind:
			follow = wave
			break
	check(not follow.is_empty(),label+" actually queues a follow-up")
	if not follow.is_empty():
		var mark := follow.marker as Node3D
		var old: Vector3 = follow.target
		check(not mark.visible,label+" starts hidden")
		actor.global_position = original+Vector3.LEFT*11.0
		var expected := actor.global_position+offset
		for frame in 250:
			boss._tick_pattern_queue(1.0/60.0)
			if mark.visible:
				break
		var locked: Vector3 = follow.target
		check(mark.visible and old.distance_to(locked)>10.9
			and Vector2(locked.x,locked.z).distance_to(Vector2(expected.x,expected.z))<.05
			and float(follow.time)>.65,label+" reveals at the current lane with a full warning")
		actor.global_position += Vector3.FORWARD*7.0
		boss._tick_pattern_queue(1.0/60.0)
		check(locked.is_equal_approx(follow.target) and mark.global_position.is_equal_approx(locked+Vector3.UP*.075),
			label+" cannot move after the mark appears")
	boss._clear_patterns()
	boss.free()
	actor.global_position = original
	actor.hits.clear()
	actor.visible_sources.clear()
	await physics_frame


func _run() -> void:
	var room := Arena.new()
	root.add_child(room)
	room.build("Controlled Ghostlight",Color.WHITE)
	var actor := _runner(room)
	await _check_long_wake_warning(room,actor)
	await _check_delayed_floor_warning(room,actor,4,false,"ring",Vector3.ZERO)
	await _check_delayed_floor_warning(room,actor,9,true,"draw",Vector3.BACK*2.7)
	var boss := Boss.new()
	boss.configure_commander(Boss.GHOSTLIGHT_PROFILE)
	boss.commander_title += " / RELAY GUARD"
	boss.position = Arena.BOSS
	room.add_child(boss)
	boss.set_arena_combat(0,room.global_position)
	boss.set_physics_process(false)
	boss.active = true
	boss.player = actor
	actor.commander = boss
	await physics_frame
	# Two deliberately overlapping damage shapes used to be readable as a
	# stack and could both hit in the same tick. Exercise their production tick.
	var feet := actor.global_position
	boss._queue_zone(feet,.75,3.7,22,"arena_pulse")
	boss._queue_zone(feet,.75,3.7,22,"arena_pulse")
	check(boss._events[0].marker.visible and not boss._events[1].marker.visible,
		"only the current warning is visible when both would overlap")
	var first_mark_frames := 0
	var second_mark_frames := 0
	var overlap_frames := 0
	for i in 140:
		await physics_frame
		var showing := 0
		for n in boss._events.size():
			if boss._events[n].marker.visible:
				showing+=1
				if actor.hits.is_empty():
					first_mark_frames+=1
				else:
					second_mark_frames+=1
		if showing>1:
			overlap_frames+=1
		boss._tick_pattern_queue(1.0/60.0)
	check(overlap_frames==0 and first_mark_frames>=42 and second_mark_frames>=40,"both beats have a full warning and never overlap")
	check(actor.hits.size()==2,"standing in both clearly separated impacts still deals both hits")
	if actor.hits.size()==2:
		check(actor.hits[1]-actor.hits[0]>=56 and actor.visible_sources==[true,true],"hits are spaced, with live source geometry before the damage callback")
	boss._clear_patterns()
	await physics_frame
	boss._sequence = 0
	boss._arena_driving_volley = true
	boss._shoot(actor.global_position+Vector3.UP)
	boss._arena_driving_volley = false
	var hook_count := 0
	for queued: Dictionary in boss._events:
		if queued.has("unrevealed_flank"):
			hook_count += 1
			check(not queued.marker.visible,"the production flank is hidden behind the arena's opening warning")
	check(hook_count==2,"Ghostlight's actual authored flank volley opts its two delayed floor rings in")
	boss._clear_patterns()
	boss._sequence = 0
	# Reproduce a delayed rooftop flank behind a different warning.
	var first_anchor := actor.global_position
	boss._queue_zone(first_anchor+Vector3.LEFT*12.0,.75,2.0,20.0,"arena_pulse")
	boss._queue_zone(first_anchor+Vector3.RIGHT*2.7,.76,2.95,24.0,"zone",Vector3.RIGHT*2.7)
	var follow: Dictionary = boss._events.back()
	var old_target: Vector3 = follow.target
	actor.global_position = first_anchor+Vector3.LEFT*10.0
	for i in 95:
		boss._tick_pattern_queue(1.0/60.0)
		if (follow.marker as Node3D).visible:
			break
	var mark := follow.marker as Node3D
	var acquired: Vector3 = follow.target
	_check_warning_lock(boss,actor,follow,mark,old_target,acquired)
	boss._clear_patterns()
	actor.global_position = first_anchor
	# A delayed warning's normal lateral offset leaves the deck near
	# the perimeter. It should reveal inward on the current lane, not
	# flash back to the starting tile or track after becoming visible.
	boss._queue_zone(first_anchor+Vector3.LEFT*12.0,.75,2.0,20.0,"arena_pulse")
	boss._queue_zone(first_anchor+Vector3.RIGHT*2.7,.76,2.95,24.0,"zone",Vector3.RIGHT*2.7)
	var edge_wave: Dictionary = boss._events.back()
	actor.position = Vector3(Arena.HALF_WIDTH-1.8,.04,8.0)
	for i in 95:
		boss._tick_pattern_queue(1.0/60.0)
		if edge_wave.marker.visible:
			break
	var edge_tile: Vector3 = edge_wave.target
	check(edge_wave.marker.visible and absf(edge_tile.x-(actor.global_position.x-2.7))<.01
		and absf(edge_tile.z-actor.global_position.z)<.01 and float(edge_wave.time)>.65,
		"later edge warning mirrors its offset onto the current deck at reveal")
	actor.position += Vector3.BACK*3.0
	boss._tick_pattern_queue(1.0/60.0)
	check((edge_wave.target as Vector3).is_equal_approx(edge_tile)
		and edge_wave.marker.global_position.is_equal_approx(edge_tile+Vector3.UP*.075),
		"the edge warning remains fixed once seen")
	boss._clear_patterns()
	actor.global_position = first_anchor
	await physics_frame
	# Use a sustained orbit of normal sprint speed on the actual deck.
	var radius := 19.0
	var speed := 13.4
	var rate := speed/radius
	var angle := -0.35
	var hits_before := actor.hits.size()
	var fired := false
	var saw_escape := false
	for frame in 142:
		await physics_frame
		angle+=rate/60.0
		actor.position=Vector3(sin(angle)*radius,.04,cos(angle)*radius)
		if frame<75:
			boss._arena_volley_wait=10.0
			boss._tick_arena_cycle(1.0/60.0)
		elif not fired:
			boss._arena_driving_volley=true
			boss._shoot(actor.global_position+Vector3.UP)
			boss._arena_driving_volley=false
			fired = true
			check(not boss._events.is_empty() and boss._events[0].kind=="arena_intercept" and boss._events[0].marker.visible,
				"the route intercept is the first committed tell, not a surprise after several layers")
		else:
			boss._tick_pattern_queue(1.0/60.0)
	check(actor.hits.size()>hits_before and actor.visible_sources.back(),"an unchanged continuous sprint orbit enters the announced visible intercept")
	boss._clear_patterns()
	await physics_frame
	boss._arena_driving_volley=true
	boss._shoot(actor.global_position+Vector3.UP)
	boss._arena_driving_volley=false
	var danger: Dictionary=boss._events[0]
	var away := (actor.position-(danger.target as Vector3)).normalized()
	var escape_hp := actor.health
	for frame in 60:
		await physics_frame
		actor.position += away*minf(.15,3.5/60.0)
		boss._tick_pattern_queue(1.0/60.0)
	saw_escape = actor.health==escape_hp
	check(saw_escape,"stepping against the forecast avoids the committed impact")
	boss._clear_patterns()
	check(not is_instance_valid(boss._impact_field) and boss._events.is_empty(),"clear and defeat remove pending impacts")
	# The open frontier uses the same attacks without a separate arena
	# floor. These overlapping hazards previously all flashed at once.
	var frontier := Boss.new()
	frontier.configure_commander(7)
	frontier.position = Arena.BOSS
	room.add_child(frontier)
	frontier.set_physics_process(false)
	frontier.active = true
	frontier.player = actor
	actor.position = Vector3(0,.04,19)
	actor.commander = frontier
	actor.hits.clear()
	actor.visible_sources.clear()
	await physics_frame
	var at := actor.global_position
	for i in 3:
		frontier._queue_zone(at,.45+i*.18,3.7,22,"zone")
	var field_max := 0
	for i in 180:
		await physics_frame
		var visible := 0
		for hazard: Dictionary in frontier._events:
			visible+=int(hazard.marker.visible)
		field_max=maxi(field_max,visible)
		frontier._tick_pattern_queue(1.0/60.0)
	check(field_max==1 and actor.hits.size()==3 and actor.visible_sources==[true,true,true],
		"open-world commander warns one shape at a time, with all original hits still possible")
	if actor.hits.size()==3:
		check(actor.hits[1]-actor.hits[0]>=46 and actor.hits[2]-actor.hits[1]>=46,
			"field hazards preserve a reaction window beyond the first beat")
	if failures==0:
		print("CRACKSHOT COMMANDER SERIAL IMPACTS PASS: separated full tells, synchronized source geometry, orbit intercept and free dodge")
	quit(int(failures>0))
