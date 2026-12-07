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
		if index == 2:
			_expect(feed.visible and not feed.position.is_equal_approx(home)
				and rig.seated_visual.visible and not hand.visible,
				"sidearm opens with the chamber highlights visible before the support glove enters")
			artist.apply_pose(rig, 0.45, true, 0.0)
			_expect(feed.visible and not rig.seated_visual.visible and not rig.refill_visual.visible,
				"the sidearm remains assembled and reads as empty between reload beats")
			artist.apply_pose(rig, 0.60, true, 0.0)
			_expect(feed.visible and rig.refill_visual.visible and hand.is_visible_in_tree(),
				"the support glove enters with the visible sidearm refill")
		else:
			_expect(feed.visible and not feed.position.is_equal_approx(home) and hand.visible,
				"support glove carries visible shell or magazine")
			if index != 0:
				artist.apply_pose(rig, 0.37, true, 0.0)
				_expect(not feed.visible, "removed magazine clears frame")
				artist.apply_pose(rig, 0.56, true, 0.0)
				_expect(feed.visible and not feed.position.is_equal_approx(home), "fresh magazine moves toward the feed")
		artist.apply_pose(rig, 0.81, true, 0.0)
		_expect(not moving.rotation.is_zero_approx() if index==2 else not moving.position.is_equal_approx(action_home),
			"hammer, bolt or fore-end moves late in reload")
		_expect(not hand.position.is_equal_approx(Vector3(rig["hand_rest"])), "support glove follows animation")
		if index==3:
			_expect(moving.rotation.x < -0.70 and hand.rotation.x < -0.55,"rifle bolt unlock rotates with the glove")
		elif index==2:
			_expect(moving.position.is_equal_approx(action_home) and moving.rotation.x<-.5,
				"Colt hammer cocks on its fixed pin under the supporting glove")
		artist.apply_pose(rig, 0.0, false, 0.0)
		_expect(feed.position.is_equal_approx(home), "weapon interruption resets the feed pose")
		_expect(feed.visible == (index != 0), "weapon interruption restores feed visibility")
		_expect(moving.position.is_equal_approx(action_home), "weapon interruption resets articulation")
		var model: Node3D = rig["model"]
		if index == 2:
			var firing: Node3D = model.get_node("FiringGlove")
			_expect(firing.is_visible_in_tree() and not hand.visible,
				"stock sidearm ready pose shows only the firing glove")
			_expect(not rig.refill_visual.visible and not rig.seated_visual.visible and feed.visible,
				"reload interruption clears temporary highlights but preserves the visible sidearm")
			artist.apply_form(rig, 0.0, 0.0)
		var chassis: Node3D = rig["chassis"]
		var firing_cuff := model.get_node("FiringGlove/SegmentedFlightSleeve") as Node3D
		var support_cuff := hand.get_node("SegmentedFlightSleeve") as Node3D
		var profile: String = ["ScatterShroud","RepeaterBridge","SidearmCrown","SurveyOpticLugs"][index]
		_expect(is_instance_valid(firing_cuff.get_node("CeramicWristGuard"))
			and is_instance_valid(support_cuff.get_node("CeramicWristGuard")) and chassis.has_node(profile),
			"each gun has its own fitted profile and two articulated ceramic armored cuffs")
		var receiver: Node3D = chassis.get_child(0) as Node3D
		var visible_receiver: Node3D = receiver
		if index==3:
			receiver = chassis.get_node_or_null("CrimsonJasperExterior") as Node3D
			_expect(receiver!=null,"rifle art is attached to the original display chassis")
			if receiver==null:
				continue
			visible_receiver = receiver.find_child("Object_18",true,false) as MeshInstance3D
			_expect(visible_receiver!=null and visible_receiver.is_visible_in_tree(),"the actual imported jasper receiver is visible")
		var receiver_transform: Transform3D = receiver.transform
		var normal_muzzle: Vector3 = rig["muzzle"]
		for step: int in range(1,101):
			artist.apply_pose(rig,0.0,false,0.0)
			artist.apply_form(rig,float(step)*.01,0.0)
			_expect(chassis.get_parent()==model and chassis.is_visible_in_tree() and receiver.is_visible_in_tree()
				and visible_receiver!=null and visible_receiver.is_visible_in_tree()
				and receiver.get_parent()==chassis and receiver.transform.is_equal_approx(receiver_transform),
				"same visible receiver stays on the same chassis throughout the super")
			_expect(model.scale.is_equal_approx(Vector3.ONE),"weapon never scales to signal a super")
		match index:
			0:
				_expect(rig.carbon_collar.visible and rig.extension.visible and not rig.cutter.visible,"shotgun retains the entire front and gains the carbon collar")
				_expect(artist.apply_form(rig,1.0,0.0).is_equal_approx(normal_muzzle),"cosmetic collar does not replace the firing origin")
				artist.apply_form(rig,.54,0.0)
				_expect(not rig.cutter.visible and rig.extension.visible,"the forepiece stays in place on the return")
				artist.apply_form(rig,0.0,0.0)
				artist.apply_form(rig,.41,0.0)
				_expect(rig.carbon_collar.visible and not rig.sparks.visible and not rig.carbon_collar.position.is_equal_approx(rig.carbon_collar_seat),"glove guides the collar into place without a cut or sparks")
				_expect(not hand.position.is_equal_approx(Vector3(rig.hand_rest)),"support hand moves during the cosmetic fit")
			1:
				_expect(rig.coolant.visible and rig.coolant.position.is_equal_approx(Vector3(rig.coolant_home)),"fully deployed coolant snaps to fixed socket")
				artist.apply_form(rig,.47,0.0)
				_expect(rig.coolant.visible and not rig.coolant.position.is_equal_approx(Vector3(rig.coolant_home))
					and hand.position.is_equal_approx(rig.coolant.transform*Vector3(-.025,-.054,.032)),"glove follows the actual traveling coolant module")
				artist.apply_form(rig,.64,0.0)
				var twist:float=rig.coolant.rotation.y
				_expect(twist<-.2 and rig.coolant.position.is_equal_approx(Vector3(rig.coolant_home)),"forward bottle seats before its final twist")
				var forward:Vector3=rig.coolant.position
				artist.apply_form(rig,.79,0.0)
				_expect(rig.coolant.position.is_equal_approx(forward) and is_zero_approx(rig.coolant.rotation.y),"twist locks with no detached final jump")
			2:
				var left_origin: Vector3 = artist.secondary_muzzle(rig)
				_expect(rig.secondary.visible and left_origin.x<normal_muzzle.x-.50,"distinct left sidearm and bore")
				_expect(hand.position.is_equal_approx(rig.secondary.transform*Vector3(rig.second_grip)),"support hand now holds the second pistol")
				artist.apply_pose(rig,0.0,false,1.0)
				artist.apply_form(rig,1.0,1.0,1)
				_expect(rig.action.rotation.is_zero_approx() and rig.second_slide.rotation.x<-.5
					and rig.second_slide.position.is_equal_approx(Vector3(rig.second_slide_home)),"offhand fires with its own pinned hammer")
				artist.apply_pose(rig,0.0,false,0.0)
			3:
				_expect(rig.sleek_mag.visible and not rig.feed.visible and rig.sleek_mag.position.is_equal_approx(home),"special magazine sits in the same unchanged rifle")
				artist.apply_form(rig,.20,0.0)
				_expect(rig.feed.visible and not rig.sleek_mag.visible and rig.feed.position.y<home.y,"original magazine pulled down before discard")
				artist.apply_form(rig,.57,0.0)
				_expect(rig.sleek_mag.visible and not rig.feed.visible and rig.sleek_mag.position.y<home.y,"distinct loaded magazine is visibly inserted")
		artist.apply_pose(rig,0.0,false,0.0)
		_expect(artist.apply_form(rig,0.0,0.0).is_equal_approx(normal_muzzle),"muzzle returns to exact stock position")
		_expect(hand.position.is_equal_approx(Vector3(rig.hand_rest)),"normal supporting stance returns on expiry")
		artist.apply_pose(rig,.56,true,0.0)
		var reload_hand: Vector3 = hand.position
		artist.apply_form(rig,.44,0.0)
		_expect(hand.position.is_equal_approx(reload_hand),"super expiry cannot interrupt real reload hand animation")
	_expect(action_names.size()==4,"four independently authored base rigs")
	if failures==0:
		print("CRACKSHOT RELOAD POSE PASS: hand-operated cutter, coolant, dual pistols and sleek magazine on persistent chassis")
	quit(0 if failures==0 else 1)
