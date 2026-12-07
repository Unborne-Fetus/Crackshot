extends RefCounted
## Shared cosmetic body checks for actual gameplay and Windows fixtures.

static func check_torso(player: Node3D,check: Callable) -> void:
	var body: Node3D = player._lower_suit
	var camera: Camera3D = player.camera
	var torso: MeshInstance3D = body._marshal_torso
	check.call(body._body_active and player.is_on_floor(),"on-foot suit is active on the physical floor")
	check.call(camera.is_position_in_frustum(body.to_global(body._chest_pose.origin)),
		"looking down reveals the torso of the live suit")
	check.call(is_instance_valid(torso),"the actual imported armor torso is available, not just an anchor")
	if is_instance_valid(torso):
		var center := torso.to_global(torso.get_aabb().get_center())
		check.call(torso.is_visible_in_tree() and camera.is_position_in_frustum(center),
			"actual imported armor is visible on the steep downward glance")
		check.call((camera.cull_mask & torso.layers)!=0,"the primary camera renders the armor layer")
		check.call(torso.mesh is ArrayMesh,"visible armor comes from the imported contact mesh")
