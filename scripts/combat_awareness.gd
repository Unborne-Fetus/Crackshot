extends RefCounted
## Separate a shot's disturbance from a witness's confirmed player position.
const SCATTER_RADIUS := 25.0
const SIGNAL_RADIUS := 91.44 # Exactly 300 feet.

static func _squad(node: Node) -> StringName:
	return StringName(node.get_meta(&"awareness_squad",&"wild" if node.get(&"exterior_creature")==true else &"training"))

static func _nearby(source: Node3D, location: Vector3, radius: float) -> Array[Node3D]:
	var recipients: Array[Node3D] = []
	if not is_instance_valid(source) or not source.is_inside_tree():
		return recipients
	var squad := _squad(source)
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

static func report_injury(victim: Node3D,where: Vector3,shooter: Vector3=Vector3.INF) -> void:
	if not is_instance_valid(victim) or not victim.is_in_group(&"arena_enemy"):
		return
	if shooter.is_finite() and victim.has_method(&"register_projectile_hit"):
		victim.call(&"register_projectile_hit",shooter)
	for ally in _nearby(victim,where,SCATTER_RADIUS):
		if ally.has_method(&"scatter_from"):
			ally.call(&"scatter_from",where)
