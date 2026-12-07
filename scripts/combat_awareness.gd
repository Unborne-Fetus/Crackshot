extends RefCounted
## Separate a shot's disturbance from a witness's confirmed player position.
const SCATTER_RADIUS := 25.0
const NEARBY_PASS_RADIUS := .97
const SIGNAL_RADIUS := 91.44 # Exactly 300 feet.
const BODY_GROUP := &"stealth_body"
const BODY_LIMIT := 48
const BODY_VIEW := 26.0
const FINISHER_RETREAT_RADIUS := 8.5

# Outdoor guards share per-target ranged lanes. Commander patterns reserve
# the timing around a telegraphed beat so ambient NPC hits do not crowd it.
# Turret pulses and wildlife strikes share the impact cadence, not the ranged
# tell slots. A solo attacker does not trigger a group recovery break.
# Physics-frame leases are bounded even when a guard streams out or dies.
const FIRE_LANE_META := &"remnant_fire_lanes"
const MAX_FIRE_TELLS := 2
const FIRE_SPACING_SECONDS := 0.52
const TURRET_SPACING_SECONDS := 0.78

const PUSH_META := &"fortress_push_team"
const MAX_FORTRESS_PURSUERS := 4
const FIRE_WAVE_ROUNDS := 3
const FIRE_WAVE_RESET := 2.7
const FIRE_WAVE_BREAK := 2.45

static func reserve_pursuit(attacker: Node3D,target: Node3D) -> bool:
	var frame := Engine.get_physics_frames()
	var leases: Dictionary = target.get_meta(PUSH_META,{})
	var id := attacker.get_instance_id()
	for peer in leases.keys():
		if int(leases[peer])<=frame or not is_instance_id_valid(peer):
			leases.erase(peer)
	if not leases.has(id) and leases.size()>=MAX_FORTRESS_PURSUERS:
		return false
	leases[id] = frame+ceili(.52*Engine.physics_ticks_per_second)
	target.set_meta(PUSH_META,leases)
	return true

static func release_pursuit(attacker: Node3D,target: Node3D) -> void:
	if not is_instance_valid(target) or not target.has_meta(PUSH_META):
		return
	var leases: Dictionary = target.get_meta(PUSH_META)
	leases.erase(attacker.get_instance_id())

static func _advance_fire_wave(state: Dictionary, frame: int, attacker: Node3D) -> void:
	var rounds: int = int(state.get("wave_rounds",0))
	var sources: Dictionary = state.get("wave_sources",{})
	if frame-int(state.get("wave_last",-9999))>=ceili(FIRE_WAVE_RESET*Engine.physics_ticks_per_second):
		rounds = 0
		sources.clear()
	rounds = mini(FIRE_WAVE_ROUNDS,rounds+1)
	sources[attacker.get_instance_id()] = true
	var group_break := rounds>=FIRE_WAVE_ROUNDS and sources.size()>1
	state.wave_last = frame
	state.wave_rounds = 0 if group_break else rounds
	if group_break:
		sources.clear()
	state.wave_sources = sources
	var spacing := FIRE_WAVE_BREAK if group_break else FIRE_SPACING_SECONDS
	state.next_shot = frame+ceili(spacing*Engine.physics_ticks_per_second)

static func fire_wave_recovering(target: Node3D) -> bool:
	if not target.has_meta(FIRE_LANE_META):
		return false
	var state: Dictionary = target.get_meta(FIRE_LANE_META)
	return int(state.next_shot)-Engine.get_physics_frames()>ceili(.65*Engine.physics_ticks_per_second)

static func reserve_commander_impact(target: Node3D, seconds_until: float) -> void:
	# Keep guard fire from hiding a committed boss beat. One short interval
	# covers the end of this volley, not the entire commander engagement.
	var frame := Engine.get_physics_frames()
	var state: Dictionary = target.get_meta(FIRE_LANE_META, {"lanes": {}, "next_shot": 0})
	state.next_shot = maxi(int(state.next_shot),frame+ceili((seconds_until+0.34)*Engine.physics_ticks_per_second))
	target.set_meta(FIRE_LANE_META,state)

static func reserve_fire_lane(attacker: Node3D, target: Node3D) -> bool:
	var frame := Engine.get_physics_frames()
	var state: Dictionary = target.get_meta(FIRE_LANE_META, {"lanes": {}, "next_shot": 0})
	var lanes: Dictionary = state.lanes
	var id := attacker.get_instance_id()
	for peer in lanes.keys():
		if int(lanes[peer])<=frame or not is_instance_id_valid(peer):
			lanes.erase(peer)
	if not lanes.has(id) and (lanes.size()>=MAX_FIRE_TELLS
		or int(state.next_shot)-frame>ceili(.65*Engine.physics_ticks_per_second)):
		return false
	lanes[id] = frame+ceili(1.6*Engine.physics_ticks_per_second)
	target.set_meta(FIRE_LANE_META,state)
	return true

static func release_fire_lane(attacker: Node3D, target: Node3D) -> void:
	if not is_instance_valid(target) or not target.has_meta(FIRE_LANE_META):
		return
	var state: Dictionary = target.get_meta(FIRE_LANE_META)
	var lanes: Dictionary = state.lanes
	lanes.erase(attacker.get_instance_id())

static func consume_fire_lane(attacker: Node3D, target: Node3D) -> bool:
	if not target.has_meta(FIRE_LANE_META):
		return false
	var state: Dictionary = target.get_meta(FIRE_LANE_META)
	var lanes: Dictionary = state.lanes
	var frame := Engine.get_physics_frames()
	var id := attacker.get_instance_id()
	if not lanes.has(id) or int(lanes[id])<=frame or int(state.next_shot)>frame:
		return false
	lanes.erase(id)
	_advance_fire_wave(state,frame,attacker)
	return true

static func consume_turret_pulse(attacker: Node3D, target: Node3D) -> bool:
	var frame := Engine.get_physics_frames()
	var state: Dictionary = target.get_meta(FIRE_LANE_META, {"lanes": {}, "next_shot": 0})
	if int(state.next_shot)>frame or int(state.get("next_turret",0))>frame:
		return false
	_advance_fire_wave(state,frame,attacker)
	state.next_turret = frame+ceili(TURRET_SPACING_SECONDS*Engine.physics_ticks_per_second)
	target.set_meta(FIRE_LANE_META,state)
	return true

static func consume_wildlife_strike(attacker: Node3D, target: Node3D) -> bool:
	var frame := Engine.get_physics_frames()
	var state: Dictionary = target.get_meta(FIRE_LANE_META, {"lanes": {}, "next_shot": 0})
	if int(state.next_shot)>frame:
		return false
	_advance_fire_wave(state,frame,attacker)
	target.set_meta(FIRE_LANE_META,state)
	return true

# Brief pose cue only. Use the resolved game path and ignore any unit
# already handled by the ordinary impact cue or screened by solid geometry.
static func report_nearby_pass(actor: Node3D,origin: Vector3,tip: Vector3,direct: Dictionary) -> void:
	if not is_instance_valid(actor) or not actor.is_inside_tree() or not tip.is_finite():
		return
	var path := tip-origin
	var length_squared := path.length_squared()
	if length_squared<.01:
		return
	var probes := 0
	var space := actor.get_world_3d().direct_space_state
	for member: Node in actor.get_tree().get_nodes_in_group(&"arena_enemy"):
		if member==actor or direct.has(member.get_instance_id()) or not member.has_method(&"show_nearby_pass"):
			continue
		var guard := member as Node3D
		if guard==null or guard.is_queued_for_deletion() or not guard.is_visible_in_tree() or not bool(guard.get(&"active")) or not bool(guard.get(&"enabled")):
			continue
		var shoulder := guard.global_position+Vector3.UP*1.12
		var progress := (shoulder-origin).dot(path)/length_squared
		if progress<=0.0 or progress>=1.0:
			continue
		var passing := origin+path*progress
		if passing.distance_squared_to(shoulder)>=NEARBY_PASS_RADIUS*NEARBY_PASS_RADIUS:
			continue
		var ray := PhysicsRayQueryParameters3D.create(passing,shoulder,1)
		ray.hit_from_inside = true
		probes += 1
		if space.intersect_ray(ray).is_empty():
			guard.call(&"show_nearby_pass",passing)
		if probes>=6:
			break

static func report_gunshot(actor: Node3D,origin: Vector3,reach: float,squad: StringName,firearm: bool=false) -> void:
	if squad==&"" or reach<=0.0:
		return
	for recipient in _nearby_squad(actor,origin,reach,squad):
		if recipient.has_method(&"hear_gunshot"):
			recipient.call(&"hear_gunshot",origin,actor if firearm else null)

static func register_body(body: Node3D) -> void:
	if not is_instance_valid(body) or not body.is_inside_tree():
		return
	body.remove_meta(&"body_reported")
	body.add_to_group(BODY_GROUP)
	var bodies := body.get_tree().get_nodes_in_group(BODY_GROUP)
	if bodies.size()>BODY_LIMIT:
		var oldest: Node3D
		for other: Node3D in bodies:
			if other!=body and (not is_instance_valid(oldest) or int(other.get_meta(&"body_order",0))<int(oldest.get_meta(&"body_order",0))):
				oldest = other
		if is_instance_valid(oldest):
			oldest.remove_from_group(BODY_GROUP)
			oldest.hide()
	body.set_meta(&"body_order",Engine.get_physics_frames())

static func report_body(witness: Node3D,corpse: Node3D) -> void:
	if corpse.get_meta(&"body_reported",false):
		return
	corpse.set_meta(&"body_reported",true)
	witness.call(&"receive_body_report",corpse.global_position)
	for recipient in _nearby(witness,witness.global_position,SIGNAL_RADIUS):
		if recipient.has_method(&"receive_body_report"):
			recipient.call(&"receive_body_report",corpse.global_position,false)


static func report_finisher(actor: Node3D,victim: Node3D,duration: float) -> void:
	if not is_instance_valid(actor) or not is_instance_valid(victim) or duration<=0.0:
		return
	# Only this local presentation event carries the finisher's initial origin.
	# Each enemy must still actually see the actor; this is not a team report.
	var origin := actor.global_position
	for recipient in _nearby_squad(victim,origin,FINISHER_RETREAT_RADIUS,_squad(victim)):
		if recipient.has_method(&"notice_finisher"):
			recipient.call(&"notice_finisher",actor,origin,duration)

static func _squad(node: Node) -> StringName:
	return StringName(node.get_meta(&"awareness_squad",&"wild" if node.get(&"exterior_creature")==true else &"training"))

static func _nearby(source: Node3D, location: Vector3, radius: float) -> Array[Node3D]:
	var recipients: Array[Node3D] = []
	if not is_instance_valid(source) or not source.is_inside_tree():
		return recipients
	return _nearby_squad(source,location,radius,_squad(source))

static func _nearby_squad(source: Node3D,location: Vector3,radius: float,squad: StringName) -> Array[Node3D]:
	var recipients: Array[Node3D] = []
	if not is_instance_valid(source) or not source.is_inside_tree():
		return recipients
	var limit := radius*radius
	for member: Node in source.get_tree().get_nodes_in_group(&"arena_enemy"):
		var actor := member as Node3D
		if actor==source or not is_instance_valid(actor) or actor.is_queued_for_deletion() or not actor.is_visible_in_tree():
			continue
		if actor.global_position.distance_squared_to(location)<=limit and _squad(actor)==squad:
			recipients.append(actor)
	return recipients

static func broadcast_sighting(witness: CharacterBody3D,last_seen: Vector3) -> void:
	for recipient in _nearby(witness,witness.global_position,SIGNAL_RADIUS):
		if recipient.has_method(&"receive_sighting"):
			recipient.call(&"receive_sighting",last_seen)

static func report_motorcycle(actor: Node3D,speed_mps: float,boosting: bool,squad: StringName) -> void:
	if not is_instance_valid(actor) or squad==&"":
		return
	# A stationary running bike is already much louder than a footstep.
	# Send a noise snapshot, never a confirmed sighting or a tracking target.
	var reach := lerpf(24.0,54.0,smoothstep(0.0,36.0,absf(speed_mps)))
	if boosting:
		reach += 9.0
	for recipient in _nearby_squad(actor,actor.global_position,reach,squad):
		if recipient.has_method(&"hear_footstep"):
			recipient.call(&"hear_footstep",actor,actor.global_position,reach)

static func report_footstep(actor: Node3D,gait: StringName,squad: StringName) -> void:
	if not is_instance_valid(actor):
		return
	var reach := 14.0 if gait==&"sprint" else 5.0
	for recipient in _nearby_squad(actor,actor.global_position,reach,squad):
		if recipient.has_method(&"hear_footstep"):
			recipient.call(&"hear_footstep",actor,actor.global_position,reach)

static func report_injury(victim: Node3D,where: Vector3,shooter: Vector3=Vector3.INF) -> void:
	if not is_instance_valid(victim) or not victim.is_in_group(&"arena_enemy"):
		return
	if victim.has_method(&"authorize_foundry_impact_response"):
		victim.call(&"authorize_foundry_impact_response",where)
	if shooter.is_finite() and victim.has_method(&"register_projectile_hit"):
		victim.call(&"register_projectile_hit",shooter)
	for ally in _nearby(victim,where,SCATTER_RADIUS):
		if ally.has_method(&"scatter_from"):
			ally.call(&"scatter_from",where)
