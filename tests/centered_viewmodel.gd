extends SceneTree
const Arsenal := preload("res://scripts/arsenal.gd")
const Player := preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("CENTERED VIEWMODEL FAIL: ",label)

func _settle(gun: Node3D, frames: int=34) -> void:
	for _i in frames:
		gun.tick_timers(1.0/60.0)
		gun._process(1.0/60.0)

func _run() -> void:
	var actor := Player.new()
	root.add_child(actor)
	actor.set_process(false)
	actor.set_physics_process(false)
	var gun := Arsenal.new()
	root.add_child(gun)
	gun.setup(actor,actor.camera)
	gun.set_process(false)
	gun.set_physics_process(false)
	gun.active=true
	var frame := root.get_visible_rect().size
	var eye := actor.camera.global_transform
	for slot in 4:
		gun.select_weapon(slot)
		_settle(gun)
		var pixel := actor.camera.unproject_position(gun._barrel_end.global_position) / frame
		check(absf(pixel.x-.5)<.012 and pixel.y>.55 and pixel.y<.72,
			"equipped slot %d retains lower frame coverage and centers the hip bore (%s)" %[slot,pixel])
		var rig: Dictionary = gun._viewmodel_rigs[slot]
		check(rig.firing.visible and rig.offhand.visible,"slot %d keeps both hands attached"%slot)
		var skin: Node3D = actor.first_person_rig()
		check(skin._marshal_arms.size()==4, "four Marshal contact plates are available")
		gun.aiming = true
		_settle(gun)
		var expected := Vector3(.042,-.73,-.58) if slot==3 else Vector3(.042,-.163,-.56)
		check(gun._view.position.distance_to(expected)<.012,"slot %d uses the same authored ADS pose"%slot)
		gun.aiming = false
	gun.select_weapon(2)
	_settle(gun)
	gun.super_remaining=10.0
	_settle(gun,72)
	var right := actor.camera.unproject_position(gun._barrel_end.global_position).x/frame.x
	var left := actor.camera.unproject_position(gun._second_barrel_end.global_position).x/frame.x
	check(left<.42 and right>.58 and absf((left+right)*.5-.5)<.020,
		"dual stance centers the pair rather than just one bore (%.3f, %.3f)" %[left,right])
	check(actor.camera.global_transform==eye,"presentation never repositions the actual gameplay camera")
	gun.free()
	actor.free()
	if failures==0:
		print("CRACKSHOT CENTERED VIEWMODEL PASS: four hip models and dual pair centered; aim and game camera unchanged")
	quit(int(failures>0))
