extends Node3D
## Visual-only attention for the settlement caretaker's helmet. No movement
## of the resident, no interaction radius changes, and no new physics query.
const NOTICE_EDGE := 5.2
const NOTICE_FULL := 3.7
const MAX_TURN := deg_to_rad(54.0)
const MAX_TILT := deg_to_rad(16.0)

var _visitor: Node3D
var _visitor_retry := 0.0

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not is_instance_valid(_visitor):
		_visitor_retry -= delta
		if _visitor_retry <= 0.0:
			_visitor = get_tree().get_first_node_in_group(&"player") as Node3D
			_visitor_retry = .24
	var wanted := Vector3.ZERO
	if is_instance_valid(_visitor):
		var mount := get_parent() as Node3D
		# Use the fixed mount, never the already turned helm, for the
		# observer coordinates. Passing the shoulder can't wrap yaw.
		var gaze := mount.to_local(_visitor.global_position + Vector3.UP*1.54) - position
		var planar := Vector2(gaze.x,gaze.z)
		var distance := gaze.length()
		if distance < NOTICE_EDGE and planar.length_squared() > .032 and gaze.z > .0:
			var attention := (1.0 - smoothstep(NOTICE_FULL,NOTICE_EDGE,distance)) * smoothstep(.0,.40,gaze.z)
			wanted = Vector3(clampf(-atan2(gaze.y,planar.length()),-MAX_TILT,MAX_TILT),
				clampf(atan2(gaze.x,gaze.z),-MAX_TURN,MAX_TURN),0.0)*attention
	# Slightly quicker acknowledgment, then a softer release to idle.
	var rate := 8.4 if not wanted.is_zero_approx() else 5.5
	var weight := 1.0-exp(-minf(delta,.045)*rate)
	var next := rotation.lerp(wanted,weight)
	if next.distance_squared_to(wanted) < .000001:
		next = wanted
	if not next.is_equal_approx(rotation):
		rotation = next
