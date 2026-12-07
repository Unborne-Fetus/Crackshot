extends SceneTree

const Enemy = preload("res://scripts/enemy.gd")
var faults := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		faults+=1
		printerr("REMNANT MOTION FLOW FAIL: ",label)

func actor(form: int,crowd: bool) -> Enemy:
	var foe := Enemy.new()
	foe.exterior_creature=true
	foe.remnant_archetype=form
	foe.fortress_crowd=crowd
	root.add_child(foe)
	foe.set_physics_process(false)
	return foe

func _run() -> void:
	for crowd: bool in [false,true]:
		var enemy := actor(3,crowd)
		var heavy := actor(2,crowd)
		enemy.phase = 1.4
		heavy.phase = 1.4
		enemy._pose_motion(1.0,true,Vector2.RIGHT)
		var bank_right: Vector3 = enemy.leg_left.rotation
		var wake_right := enemy._wisps[0].position as Vector3
		var collision := enemy._head_collision.transform
		var origin := enemy.cannon.global_transform
		var body := enemy.global_transform
		enemy._pose_motion(1.0,true,Vector2.LEFT)
		check(bank_right.z-enemy.leg_left.rotation.z>.35,"moving left and right visibly banks the same Remnant differently")
		check(float(enemy._wisps[0].position.x)-wake_right.x>.14,"embers trail the movement, not a fixed world direction")
		check(enemy._head_collision.transform.is_equal_approx(collision)
			and enemy.cannon.global_transform.is_equal_approx(origin)
			and enemy.global_transform.is_equal_approx(body),"mantle and wisp follow-through leave aim, hitboxes and collider untouched")
		heavy._pose_motion(1.0,true,Vector2.RIGHT)
		check(bank_right.distance_to(heavy.leg_left.rotation)>.08,"narrow and armored forms have distinct motion weight")
		enemy._pose_motion(1.0,true,Vector2.UP)
		var forward := enemy.leg_left.rotation.x
		if not crowd:
			check(not is_equal_approx(enemy._ash_veils[0].rotation.y,enemy._ash_veils[2].rotation.y),"ribbon tips follow with a separate phase")
		enemy._pose_motion(1.0,true,Vector2.DOWN)
		check(forward-enemy.leg_left.rotation.x>.31,"reverse travel pulls mantle forward instead of replaying the forward pose")
		enemy.queue_free()
		heavy.queue_free()
	await process_frame
	if faults==0:
		print("CRACKSHOT REMNANT MOTION FLOW PASS: full and crowd mantle banking, unique weight, and trailing embers preserve the logical pose")
	quit(int(faults>0))
