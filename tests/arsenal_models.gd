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
	var alternate_names: Dictionary = {}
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
		artist.apply_pose(rig, 0.0, false, 0.0)
		_expect(feed.position.is_equal_approx(home), "weapon interruption resets the feed pose")
		_expect(feed.visible == (index != 0), "weapon interruption restores feed visibility")
		_expect(moving.position.is_equal_approx(action_home), "weapon interruption resets articulation")
		var base_form: Node3D = rig["base"]
		var super_form: Node3D = rig["super"]
		var latch: Node3D = rig["super_latch"]
		var settled: Vector3 = rig["super_latch_home"]
		alternate_names[latch.name] = true
		_expect(base_form.visible and not super_form.visible, "standard silhouette only at rest")
		artist.apply_form(rig, 0.52, 0.0)
		_expect(base_form.visible and super_form.visible, "super unfolds as standard form retracts")
		_expect(base_form.scale.z < 0.94 and super_form.scale.z < 0.94 and not latch.position.is_equal_approx(settled),
			"both model bodies and the alternate moving part animate")
		var alternate_muzzle: Vector3 = artist.apply_form(rig, 1.0, 0.0)
		_expect(not base_form.visible and super_form.visible and latch.position.is_equal_approx(settled),
			"standard gun fully recessed and separate alternate silhouette is seated")
		_expect(not alternate_muzzle.is_equal_approx(Vector3(rig["muzzle"])), "different muzzle on each alternate weapon")
		if index == 0:
			_expect(alternate_muzzle.z - float(Vector3(rig["muzzle"]).z) > 0.30, "shotgun super genuinely has a short profile")
		artist.apply_form(rig, 0.5, 0.0)
		_expect(base_form.visible and super_form.visible, "revert interpolates through a composed transition")
		artist.apply_form(rig, 0.0, 0.0)
		_expect(base_form.visible and not super_form.visible and base_form.scale.is_equal_approx(Vector3.ONE),
			"normal geometry restores exactly")
	_expect(action_names.size() == 4 and alternate_names.size() == 4, "four independently authored base and super rigs")
	if failures == 0:
		print("CRACKSHOT RELOAD POSE PASS: 4 distinct rigs, articulated reload, four super deploy/revert animations, short shotgun")
	quit(0 if failures == 0 else 1)
