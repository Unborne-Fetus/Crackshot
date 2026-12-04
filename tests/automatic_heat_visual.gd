extends SceneTree

const Arsenal := preload("res://scripts/arsenal.gd")
const Player := preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT AUTOMATIC HEAT VISUAL FAIL: ",description)

func _run() -> void:
	var actor := Player.new()
	root.add_child(actor)
	actor.set_process(false)
	actor.set_physics_process(false)
	var guns := Arsenal.new()
	root.add_child(guns)
	guns.setup(actor,actor.camera)
	guns.set_process(false)
	guns.set_physics_process(false)
	guns.select_weapon(1)
	guns.tick_timers(.20)
	guns._process(.20)
	var rig: Dictionary = guns._viewmodel_rigs[1]
	var mats: Array = rig["heat_materials"]
	var shroud: StandardMaterial3D = mats[0]
	var crown: StandardMaterial3D = mats[1]
	var rest := shroud.albedo_color
	var crown_rest := crown.albedo_color
	var before := guns.magazines.duplicate()
	var pose := actor.camera.global_transform
	_expect(guns.inspect_weapon(), "cold automatic still inspects normally")
	guns._process(.77)
	_expect(rig.chassis.transform.is_equal_approx(Transform3D.IDENTITY),"cold inspection never throws the gun")
	guns._process(1.0)
	_expect(not shroud.emission_enabled and not crown.emission_enabled,"cold automatic has normal surface finish")
	await physics_frame
	for n in 23:
		_expect(guns.fire_weapon(),"live round %d can fire before thermal lock"%n)
		guns.tick_timers(.064)
		if n==9:
			guns._process(.016)
			_expect(shroud.albedo_color.r>rest.r and shroud.albedo_color.g<rest.g,
				"heated metal starts turning red before lock")
	guns._process(.016)
	_expect(guns.get_status().overheated and not guns.fire_weapon(),
		"presentation does not change the automatic's real overheat lock")
	_expect(shroud.albedo_color.is_equal_approx(Color("#dd3826")) and crown.emission_enabled,
		"real sustained fire produces a visible red shroud and hot crown")
	_expect(guns.magazines==before,"heat indicator does not mutate magazines")
	_expect(guns.inspect_weapon(),"hot automatic can be inspected while cooling")
	guns._process(.77)
	_expect(rig.chassis.position.y>.16 and absf(rig.chassis.rotation.z)>.45,
		"first hot catch visibly separates the chassis from both hands")
	guns._process(.44)
	_expect(rig.chassis.position.y>.07 and rig.chassis.rotation.z>.25,"second catch reverses the roll")
	_expect(guns.magazines==before and actor.camera.global_transform.is_equal_approx(pose)
		and is_equal_approx(guns._auto_heat,1.0),"visual fumble changes neither ammo, aim nor actual heat")
	guns._process(1.0)
	_expect(not guns.is_inspecting() and rig.chassis.transform.is_equal_approx(Transform3D.IDENTITY),
		"settled chassis returns to its exact grip")
	guns.set_commander_reward(&"minigun")
	guns._process(.016)
	_expect(shroud.albedo_color.is_equal_approx(rest) and not crown.emission_enabled,
		"earned minigun does not inherit the automatic's heat finish")
	guns.set_commander_reward(&"")
	guns.tick_timers(2.0)
	guns._process(.016)
	_expect(not guns.get_status().overheated and not shroud.emission_enabled and not crown.emission_enabled
		and shroud.albedo_color.is_equal_approx(rest) and crown.albedo_color.is_equal_approx(crown_rest),
		"cooldown returns the original surfaces exactly")
	if failures==0:
		print("CRACKSHOT AUTOMATIC HEAT VISUAL PASS: real warming, red overheat, two hot catches, cooldown and reward isolation")
	quit(int(failures>0))
