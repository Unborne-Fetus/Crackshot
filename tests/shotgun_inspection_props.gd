extends SceneTree

const Arsenal := preload("res://scripts/arsenal.gd")
const Player := preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT SHOTGUN INSPECTION FAIL: ", label)

func _run() -> void:
	var actor := Player.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	actor.set_process(false)
	var guns := Arsenal.new()
	root.add_child(guns)
	guns.setup(actor,actor.camera)
	guns.set_process(false)
	guns.set_physics_process(false)
	var rig: Dictionary = guns._viewmodel_rigs[0]
	var round: Node3D = rig.inspect_round
	var loupe: Node3D = rig.inspect_lens
	var start := actor.camera.global_transform
	var ammo := guns.magazines.duplicate()
	var cases := {}
	guns._inspect_rng.seed = 4513
	for i in 9:
		_check(guns.inspect_weapon(),"ordinary shotgun can raise the cracked loupe")
		guns._process(.60)
		_check(round.visible and loupe.visible and round != rig.feed
			and round.name == &"InspectDisplayLiveRound","hands reveal an independent live-round prop and loupe")
		_check(guns.magazines==ammo and actor.camera.global_transform.is_equal_approx(start),
			"cosmetic ammunition neither changes the chamber nor steers the real aim")
		cases[guns._inspect_shell_mark] = true
		guns._process(1.0)
		_check(not loupe.visible and not round.visible and rig.chassis.transform.is_equal_approx(Transform3D.IDENTITY),
			"putting the loupe away restores the exact grip")
	_check(cases.size()>1,"successive inspections vary the case finish")
	_check(guns.inspect_weapon(),"another inspection can start before interruption")
	guns._process(.50)
	guns.input_suspended = true
	guns._process(.016)
	_check(not guns.is_inspecting() and not loupe.visible and not round.visible,
		"pause cancels inspection and removes both props")
	if failures==0:
		print("CRACKSHOT SHOTGUN INSPECTION PASS: cracked loupe, live-round variation, aim and ammo unchanged")
	quit(int(failures>0))
