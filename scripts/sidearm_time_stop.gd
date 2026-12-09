extends RefCounted
## Freeze the simulated world while keeping its surfaces solid for the player.
## Never change Engine.time_scale or SceneTree.paused: UI, camera and controls
## must keep ticking, and unrelated menu/weapon-wheel pause policies still own their state.

var active := false
var _roots: Array[Array] = []
var _colliders: Array[Array] = []
var _rigid: Array[Array] = []

func set_active(value: bool, roots: Array) -> void:
	if active == value:
		return
	active = value
	if value:
		for node: Node in roots:
			if not is_instance_valid(node):
				continue
			_roots.append([node,node.process_mode])
			for child: CollisionObject3D in node.find_children("*","CollisionObject3D",true,false):
				if not child.can_process():
					continue
				_colliders.append([child,child.disable_mode])
				child.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
				var body := child as RigidBody3D
				if body != null and not body.freeze:
					_rigid.append([body,body.linear_velocity,body.angular_velocity,body.sleeping])
					body.freeze = true
			node.process_mode = Node.PROCESS_MODE_DISABLED
		return
	for entry: Array in _roots:
		if is_instance_valid(entry[0]):
			var node: Node = entry[0]
			node.process_mode = entry[1]
	for entry: Array in _colliders:
		if is_instance_valid(entry[0]):
			var body: CollisionObject3D = entry[0]
			body.disable_mode = entry[1]
	for entry: Array in _rigid:
		if is_instance_valid(entry[0]):
			var body: RigidBody3D = entry[0]
			body.freeze = false
			body.linear_velocity = entry[1]
			body.angular_velocity = entry[2]
			body.sleeping = entry[3]
	_roots.clear()
	_colliders.clear()
	_rigid.clear()
