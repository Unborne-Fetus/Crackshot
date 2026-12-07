extends SceneTree

const Player := preload("res://scripts/player.gd")
const Arsenal := preload("res://scripts/arsenal.gd")

var faults := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		faults+=1
		printerr("VIEWMODEL DIGIT FAIL: ",label)

func _run() -> void:
	var actor := Player.new()
	root.add_child(actor)
	actor.set_physics_process(false)
	var arsenal := Arsenal.new()
	root.add_child(arsenal)
	arsenal.setup(actor,actor.camera)
	arsenal.set_process(false)
	arsenal.set_physics_process(false)
	await physics_frame
	for role: int in [0,1,2,3]:
		arsenal.select_weapon(role)
		arsenal.tick_timers(.3)
		arsenal._process(.3)
		var rig: Dictionary = arsenal._viewmodel_rigs[role]
		var digit: Node3D = rig.fitted_firing.get_node("ContactFinger0")
		var beside: Node3D = rig.fitted_firing.get_node("ContactFinger1")
		var rest := digit.transform
		var fixed := beside.transform
		check(arsenal.fire_weapon(),"role %d uses actual fire action"%role)
		arsenal._process(1.0/120.0)
		check(not digit.transform.is_equal_approx(rest) and absf(digit.rotation.x)>.24,
			"role %d closes its visible index finger on a successful shot"%role)
		check(beside.transform.is_equal_approx(fixed),"other fingers keep the same grip during the pulse")
		arsenal.tick_timers(.8)
		arsenal._process(.2)
		check(digit.transform.is_equal_approx(rest),"digit returns exactly to rest")
		arsenal.tick_timers(.7)
	arsenal.queue_free()
	actor.queue_free()
	await process_frame
	if faults==0:
		print("CRACKSHOT VIEWMODEL DIGIT PASS: fired meshes curl and release without disturbing the other digits")
	quit(int(faults>0))
