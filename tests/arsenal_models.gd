extends SceneTree

const ART = preload("res://scripts/arsenal_models.gd")
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		printerr("CRACKSHOT RELOAD POSE FAIL: ", description)

func _run() -> void:
	var artist = ART.new()
	var action_names: Dictionary = {}
	var conversion_names: Dictionary = {}
	for index: int in range(4):
		var rig: Dictionary = artist.build(index, "Pose probe", Color.SKY_BLUE)
		root.add_child(rig["model"])
		var feed: Node3D = rig["feed"]
		var moving: Node3D = rig["action"]
		var hand: Node3D = rig["offhand"]
		var home: Vector3 = rig["feed_home"]
		var action_home: Vector3 = rig["action_home"]
		action_names[moving.name] = true
		_expect(feed.position.is_equal_approx(home), "feed rests in its own weapon")
		_expect(feed.visible == (index != 0), "only detachable magazines are visible at rest")
		artist.apply_pose(rig, 0.31, true, 0.0)
		_expect(feed.visible and not feed.position.is_equal_approx(home) and hand.visible,
			"support glove carries visible shell or magazine")
		if index != 0:
			artist.apply_pose(rig, 0.37, true, 0.0)
			_expect(not feed.visible, "removed magazine clears frame")
			artist.apply_pose(rig, 0.56, true, 0.0)
			_expect(feed.visible and not feed.position.is_equal_approx(home), "fresh magazine moves toward the feed")
		artist.apply_pose(rig, 0.81, true, 0.0)
		_expect(not moving.position.is_equal_approx(action_home), "slide, bolt or fore-end moves late in reload")
		_expect(not hand.position.is_equal_approx(Vector3(rig["hand_rest"])), "support glove follows animation")
		if index==3:
			_expect(moving.rotation.x < -0.70 and hand.rotation.x < -0.55,"rifle bolt unlock rotates with the glove")
		elif index==2:
			_expect(moving.rotation.is_zero_approx() and hand.rotation.x < -0.90,"pistol slide stays linear under the overhand grip")
		artist.apply_pose(rig, 0.0, false, 0.0)
		_expect(feed.position.is_equal_approx(home), "weapon interruption resets the feed pose")
		_expect(feed.visible == (index != 0), "weapon interruption restores feed visibility")
		_expect(moving.position.is_equal_approx(action_home), "weapon interruption resets articulation")
		var model: Node3D = rig["model"]
		if index == 2:
			var firing: Node3D = model.get_node("FiringGlove")
			_expect(hand.visible and hand.position.distance_to(firing.position) < 0.09,
				"pistol support glove cradles the firing hand in the ready stance")
			artist.apply_form(rig, 1.0, 0.0)
			_expect(hand.visible and hand.position.distance_to(firing.position) < 0.09,
				"the pistol stays two-handed in powered stance")
			artist.apply_pose(rig, 0.56, true, 0.0)
			_expect(hand.position.distance_to(firing.position) > 0.14, "support hand releases to handle magazine")
			artist.apply_pose(rig, 0.0, false, 0.0)
			artist.apply_form(rig, 0.0, 0.0)
		var chassis: Node3D = rig["chassis"]
		var firing_cuff := model.get_node("FiringGlove/SegmentedFlightSleeve") as Node3D
		var support_cuff := hand.get_node("SegmentedFlightSleeve") as Node3D
		var profile: String = ["ScatterShroud","RepeaterBridge","SidearmCrown","SurveyOpticLugs"][index]
		_expect(is_instance_valid(firing_cuff.get_node("CeramicWristGuard"))
			and is_instance_valid(support_cuff.get_node("CeramicWristGuard")) and chassis.has_node(profile),
			"each gun has its own fitted profile and two articulated ceramic armored cuffs")
		var receiver: MeshInstance3D = chassis.get_child(0)
		var receiver_transform: Transform3D = receiver.transform
		var normal_muzzle: Vector3 = rig["muzzle"]
		var previous_muzzle: Vector3 = normal_muzzle
		var conversion: Array = rig["conversion"]
		var joints: Array[Node3D] = []
		var rest: Array[Transform3D] = []
		for part: Dictionary in conversion:
			var joint: Node3D = part["node"]
			joints.append(joint)
			rest.append(joint.transform)
		conversion_names[joints.front().name] = true
		var control: Node3D = rig["conversion_control"]
		var control_home: Transform3D = control.transform
		artist.apply_form(rig, 0.25, 0.0)
		var reach: Vector3 = hand.position
		var grip_at_rest: Vector3 = rig["hand_rest"]
		_expect(control.transform.is_equal_approx(control_home) and reach.distance_to(grip_at_rest) > 0.035,
			"support hand reaches to an unmoved control before the mechanism engages")
		for t: float in [0.31, 0.48, 0.61, 0.72]:
			artist.apply_form(rig, t, 0.0)
			var contact: Vector3 = artist._model_space(control, model) * Vector3(-0.062, -0.033, 0.028)
			_expect(hand.position.is_equal_approx(contact), "support hand stays attached to the rigid control throughout operation")
		_expect(not control.transform.is_equal_approx(control_home) and hand.position.distance_to(reach) > 0.025,
			"the visible control and grasp move together")
		artist.apply_form(rig, 1.0, 0.0)
		_expect(hand.position.is_equal_approx(Vector3(rig["conversion_hand"])) and model.transform.is_equal_approx(Transform3D.IDENTITY),
			"operation releases into the powered ready stance")
		artist.apply_form(rig, 0.72, 0.0)
		var reverse_grab: Vector3 = artist._model_space(control, model) * Vector3(-0.062, -0.033, 0.028)
		_expect(hand.position.is_equal_approx(reverse_grab), "reversion regrabs the same control")
		artist.apply_form(rig, 0.0, 0.0)

		for step: int in range(1, 101):
			var animated_muzzle: Vector3 = artist.apply_form(rig, float(step) * 0.01, 0.0)
			_expect(chassis.get_parent() == model and chassis.is_visible_in_tree() and receiver.is_visible_in_tree()
				and receiver.get_parent() == chassis and receiver.transform.is_equal_approx(receiver_transform),
				"same visible receiver stays on the same chassis throughout the super")
			_expect(previous_muzzle.distance_to(animated_muzzle) < 0.03, "muzzle never jumps mid-transition")
			_expect(model.scale.is_equal_approx(Vector3.ONE), "weapon never scales to signal a super")
			for joint: Node3D in joints:
				_expect(joint.scale.is_equal_approx(Vector3.ONE), "moving pieces are rigid with no scale morph")
			previous_muzzle = animated_muzzle
		for j: int in range(joints.size()):
			_expect(joints[j].is_visible_in_tree() and not joints[j].transform.is_equal_approx(rest[j]),
				"same installed part articulates during the super")
		if index == 0:
			_expect(previous_muzzle.z - normal_muzzle.z > 0.30, "same shotgun barrel visibly retracts")
		elif index == 2:
			_expect(previous_muzzle.is_equal_approx(normal_muzzle), "tracked pistol retains its original barrel")
		else:
			_expect(previous_muzzle.z < normal_muzzle.z, "mounted front end extends past the original barrel")
		artist.apply_form(rig, 0.46, 0.0)
		_expect(chassis.is_visible_in_tree() and receiver.is_visible_in_tree(), "revert never hides the original gun")
		_expect(artist.apply_form(rig, 0.0, 0.0).is_equal_approx(normal_muzzle), "muzzle returns to the exact rest position")
		for j: int in range(joints.size()):
			_expect(joints[j].transform.is_equal_approx(rest[j]), "each fitted part returns to its exact resting pose")
		artist.apply_pose(rig, 0.56, true, 0.0)
		var reload_hand: Vector3 = hand.position
		artist.apply_form(rig, 0.44, 0.0)
		_expect(hand.position.is_equal_approx(reload_hand), "expiry cannot interrupt the actual reload hand animation")
	_expect(action_names.size() == 4 and conversion_names.size() == 4, "four independently authored base and conversion rigs")
	if failures == 0:
		print("CRACKSHOT RELOAD POSE PASS: 4 distinct rigs, articulated reload, four hand-operated rigid super conversions, continuous muzzle tracking")

	quit(0 if failures == 0 else 1)
