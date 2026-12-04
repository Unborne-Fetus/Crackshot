extends SceneTree

const Arsenal = preload("res://scripts/arsenal.gd")
const Moves = preload("res://scripts/finishers.gd")
const Player = preload("res://scripts/player.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(condition: bool, issue: String) -> void:
	if not condition:
		failures += 1
		printerr("CRACKSHOT FINISHERS FAIL: ", issue)

func _run() -> void:
	var actor := Player.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	var arsenal := Arsenal.new()
	root.add_child(arsenal)
	arsenal.setup(actor, actor.camera)
	arsenal.select_weapon(3)
	for i: int in Moves.NORMAL_STYLES:
		var brace: Dictionary = Moves.hands(i, 0.27)
		var connect: Dictionary = Moves.hands(i, 0.567)
		var release: Dictionary = Moves.hands(i, 1.0)
		_expect(float(brace.finger_angle) > 0.5 if i == 0 else float(brace.finger_angle) < 0.0,
			"only Drive Punch grabs during windup")
		_expect((release.left as Vector3).is_equal_approx(Moves.LEFT_HOME)
			and (release.right as Vector3).is_equal_approx(Moves.RIGHT_HOME),
			"each animation returns the hands to rest")
		arsenal._finisher_style = i
		arsenal._melee_elapsed = Arsenal.MELEE_IMPACT
		for tick: int in range(4):
			arsenal._process(0.03)
		_expect(arsenal._melee_boot.visible == (i == Moves.BOOT), "only Boot Breaker shows an armored boot")
		_expect(arsenal._melee_palm.visible == (i == 5), "only Twin Palms rigs a second open palm")
		match i:
			1:
				_expect((brace.left as Vector3).y > 0.1 and (connect.right as Vector3).x < -0.24,
					"counter holds a high guard and crosses the screen")
			2:
				_expect(arsenal._melee_boot.position.z < -1.0 and arsenal._glove.position.z > -0.66,
					"boot makes contact, not a punch")
			3:
				_expect(arsenal._glove.rotation.y > 2.0 and arsenal._glove.position.z > -0.8,
					"elbow presents the rear of the forearm")
			4:
				_expect(not arsenal._grab_glove.visible and not arsenal._glove.visible
					and arsenal._view.rotation.y < -1.8 and arsenal._view.position.z < -0.8,
					"stock sweep uses the equipped weapon instead of hands")
			5:
				_expect(not arsenal._glove.visible and arsenal._grab_glove.position.z < -.98
					and arsenal._melee_palm.position.z < -.98, "distinct open palms make simultaneous contact")
			Moves.HAMMER:
				var prep := Moves.hands(i,0.43)
				_expect((prep.right as Vector3).y>0.50 and arsenal._glove.rotation.x>1.35,"hammer tracks overhead and down")
			Moves.CROSSCHECK:
				_expect((Moves.hands(i,0.40).left as Vector3).x>0.09 and arsenal._glove.position.x>0.60,"cross-check sweeps the arms out in opposite phases")
		arsenal.cancel_finisher()
		_expect(not arsenal._melee_boot.visible and not arsenal._melee_palm.visible
			and not arsenal._grab_glove.visible and not arsenal._glove.visible,
			"cancel always hides visual props")
	arsenal.reset_arsenal()
	_expect(arsenal.press_grenade(),"aiming an available grenade works")
	arsenal._process(0.14)
	_expect(arsenal._utility_hand.visible and arsenal._utility_canister.visible,"grenade aiming raises a held canister")
	arsenal._grenade_hold_elapsed = 0.4
	_expect(arsenal.release_grenade_input(),"held grenade releases")
	arsenal._process(0.07)
	var throw_pose := arsenal._utility_hand.position
	_expect(arsenal._utility_hand.visible and not arsenal._utility_canister.visible and throw_pose.y>0.0,"throw releases canister while following through high")
	arsenal.reset_arsenal()
	_expect(arsenal.roll_grenade(),"ground roll releases")
	arsenal._process(0.07)
	_expect(arsenal._utility_hand.visible and arsenal._utility_hand.position.y<-0.39,"ground roll has a separate low flick")
	arsenal.reset_arsenal()
	actor.shield_remaining = 3.0
	arsenal._process(0.13)
	_expect(arsenal._utility_hand.visible and arsenal._utility_emitter.visible and not arsenal._utility_canister.visible,"shield raise flashes a wrist emitter, not a grenade")
	arsenal._process(0.25)
	_expect(not arsenal._utility_hand.visible,"shield gesture re-holsters without waiting for shield expiry")
	if failures == 0:
		print("CRACKSHOT FINISHERS PASS: eight distinct strikes, throw and roll, shield raise and safe cleanup")
	quit(failures)
