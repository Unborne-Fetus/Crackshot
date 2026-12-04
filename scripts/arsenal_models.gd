extends RefCounted

const Handling := preload("res://scripts/viewmodel_choreography.gd")
## Original first-person art rig. Parts are visual only and have no collisions or gameplay dimensions.

const BARREL_ROT := Vector3(PI * 0.5, 0.0, 0.0)
const SIDE_ROT := Vector3(0.0, 0.0, PI * 0.5)
var _grain: ImageTexture
var _wood: ImageTexture
var _grip: ImageTexture
var _black: StandardMaterial3D
var _edge: StandardMaterial3D
var _recess: StandardMaterial3D
var _glove: StandardMaterial3D
var _sleeve: StandardMaterial3D
var _cartridge: StandardMaterial3D
var _bolt: StandardMaterial3D
var _gauntlet: StandardMaterial3D
var _gasket: StandardMaterial3D
var _suit_ink: StandardMaterial3D
var _weave: StandardMaterial3D
var _field_ink: StandardMaterial3D

func _init() -> void:
	_grain = _pattern(0)
	_wood = _pattern(1)
	_grip = _pattern(2)
	_black = _material(Color("#252a2c"), 0.32, 0.54, _grain)
	_edge = _material(Color("#858e8a"), 0.50, 0.49, _grain)
	_recess = _material(Color("#111619"), 0.13, 0.78)
	_glove = _material(Color("#4b554b"), 0.12, 0.76, _grip)
	_sleeve = _material(Color("#363e38"), 0.08, 0.85, _grip)
	_cartridge = _material(Color("#daa74f"), 0.45, 0.48, _grain)
	_bolt = _material(Color("#b1bab7"), 0.47, 0.47, _grain)
	_gauntlet = _material(Color("#3a5366"), 0.34, 0.47, _grain)
	_gasket = _material(Color("#1a252c"), 0.13, 0.83, _grip)
	_suit_ink = _material(Color("#c6d5c5"), 0.20, 0.69)
	_weave = _material(Color("#222e39"), 0.05, 0.86, _grip)
	_field_ink = _material(Color("#86c6bb"), .13, .59, null, .26)

func build(index: int, weapon_name: String, accent: Color) -> Dictionary:
	var gun := Node3D.new()
	gun.name = weapon_name.replace(" ", "")
	var chassis := _pivot(gun, Vector3.ZERO, "PersistentChassis")
	var accent_mat := _material(accent.darkened(0.08), 0.26, 0.40, null, 0.78)
	var rig: Dictionary
	match index:
		0: rig = _shotgun(chassis)
		1: rig = _automatic(chassis)
		2: rig = _pistol(chassis)
		_: rig = _rifle(chassis)
	_add_weapon_trim(chassis,index,accent_mat)
	var right_hand := _pivot(gun, Vector3(0.04, -0.103, 0.11), "FiringGlove")
	if index == 2:
		right_hand.position = Vector3(0.046, -0.105, 0.073)
	_hand_shape(right_hand, false)
	_add_suit_cuff(right_hand,false,_field_ink)
	var left_hand := _pivot(gun, rig["hand_rest"], "SupportGlove")
	if index == 2:
		# Open support palm tucks under the firing hand, with thumb along the
		# opposite side. The same glove releases into the magazine reload.
		left_hand.position = Vector3(-0.018, -0.148, 0.076)
		rig["hand_rest"] = left_hand.position
		rig["foregrip"] = true
		_pistol_support_shape(left_hand)
	else:
		_hand_shape(left_hand, true)
	_add_suit_cuff(left_hand,true,_field_ink)
	rig.merge(_install_conversion(index, chassis, accent, accent_mat, rig))
	rig.merge({"model":gun,"chassis":chassis,"offhand":left_hand,"role":index,
		"firing":right_hand,"firing_rest":right_hand.position})
	if index in [0,1]:
		rig["reward_shell"] = _build_reward_shell(chassis,index,accent_mat)
	apply_pose(rig, 0.0, false, 0.0)
	apply_form(rig, 0.0, 0.0)
	return rig

## Called each frame, always restoring rest transforms after interruption or swap.
func apply_pose(rig: Dictionary, progress: float, reloading: bool, shot_pose: float, equip_progress: float=1.0,shell_count: int=2) -> void:
	rig["reload_pose"] = reloading
	var moving: Node3D = rig["action"]
	var hand: Node3D = rig["offhand"]
	var feed: Node3D = rig["feed"]
	var action_home: Vector3 = rig["action_home"]
	var feed_home: Vector3 = rig["feed_home"]
	var hand_rest: Vector3 = rig["hand_rest"]
	moving.position = action_home
	moving.rotation = Vector3.ZERO
	feed.position = feed_home
	feed.rotation = Vector3.ZERO
	feed.visible = not bool(rig["shell"])
	hand.position = hand_rest
	hand.rotation = Vector3(0.28, -0.06, -0.48)
	hand.visible = reloading or bool(rig["foregrip"])
	var t := clampf(progress,0.0,1.0)
	Handling.settle_rig(rig,t,equip_progress,shot_pose,reloading,shell_count)
	if not reloading:
		moving.position.z += pow(clampf(shot_pose,0.0,1.0),1.7)*float(rig["recoil_move"])
		return
	if bool(rig["shell"]):
		Handling.shell_feed(rig,t,shell_count)
	else:
		Handling.sweep(rig,t)

func apply_pump(rig: Dictionary, progress: float) -> void:
	var draw := Handling.window(progress,0.075,0.42,0.55,0.89)
	var travel := Vector3(0,0,draw*0.16)
	var slider: Node3D = rig["action"]
	var hand: Node3D = rig["offhand"]
	slider.position += travel
	hand.position += travel
	var settle := Handling.window(progress,.80,.89,.925,1.0)
	hand.rotation += Vector3(.21,.07,-.11)*draw-Vector3(.12,0,-.055)*settle
	var firing: Node3D = rig["firing"]
	firing.rotation += Vector3(-.055,.05,.068)*draw

## The support hand reaches, operates a fitted lever, then returns to grip.
## Playing the same rigid parts and hand path backward reverses the operation.
func apply_form(rig: Dictionary, amount: float, shot_pose: float) -> Vector3:
	var t: float = clampf(amount, 0.0, 1.0)
	var work: float = smoothstep(0.02, 0.25, t) - smoothstep(0.75, 0.98, t)
	var deploy: float = smoothstep(0.31, 0.72, t)
	for part: Dictionary in rig["conversion"]:
		var node: Node3D = part["node"]
		var phase: float = smoothstep(part["start"], part["end"], t)
		node.position = Vector3(part["home"]) + Vector3(part["travel"]) * phase
		node.rotation = Vector3(part["turn"]) * phase
		node.position.z += shot_pose * float(part["kick"]) * phase
	var model: Node3D = rig["model"]
	var hand: Node3D = rig["offhand"]
	var control: Node3D = rig["conversion_control"]
	var is_reloading: bool = rig.get("reload_pose", false)
	var show_work: float = work if not is_reloading else 0.0
	# Roll toward the player so the left support hand and control stay in view.
	model.rotation = (rig["handling_rot"] as Vector3) + Vector3(-0.09,0.12,-0.25)*show_work
	model.position = (rig["handling_at"] as Vector3) + Vector3(-0.078,0.041,-0.012)*show_work
	if not is_reloading:
		var rest: Vector3 = Vector3(rig["hand_rest"]).lerp(Vector3(rig["conversion_hand"]), deploy)
		var handle_in_model: Transform3D = _model_space(control, model)
		var contact: Vector3 = handle_in_model * Vector3(-0.062, -0.033, 0.028)
		hand.position = rest.lerp(contact, work)
		hand.rotation = Vector3(0.28, -0.06, -0.48).lerp(Vector3(0.65, -0.20, -1.04), work)
	var muzzle: Node3D = rig["muzzle_mount"]
	var end: Vector3 = _model_space(muzzle, model) * Vector3(rig["muzzle_local"]) if muzzle != null else rig["muzzle"]
	return model.transform * end

func _model_space(node: Node3D, model: Node3D) -> Transform3D:
	var pose: Transform3D = node.transform
	var parent := node.get_parent() as Node3D
	while parent != null and parent != model:
		pose = parent.transform * pose
		parent = parent.get_parent() as Node3D
	return pose

func _joint(node: Node3D, travel: Vector3, turn: Vector3,
	start: float = 0.31, end: float = 0.72, kick: float = 0.0) -> Dictionary:
	return {"node": node, "home": node.position, "travel": travel, "turn": turn,
		"start": start, "end": end, "kick": kick}

func _install_conversion(index: int, chassis: Node3D, hue: Color, light: Material, rig: Dictionary) -> Dictionary:
	var alloy := _material(hue.darkened(0.46), 0.34, 0.47, _grain)
	var parts: Array[Dictionary] = []
	var hand: Vector3 = rig["hand_rest"]
	var control: Node3D
	var mount: Node3D = null
	var local_muzzle := Vector3.ZERO
	match index:
		0:
			control = _pivot(chassis, Vector3(-0.090, 0.020, -0.350), "CollapseLever")
			_hull(control, Vector3.ZERO, Vector3(0.048, 0.036, 0.153), alloy)
			_hull(control, Vector3(-0.023, 0.0, 0.018), Vector3(0.014, 0.026, 0.067), light)
			parts.append(_joint(control, Vector3(0, 0, 0.103), Vector3(-0.48, 0, 0), 0.27, 0.73))
			mount = chassis.get_node("SlidingMuzzle")
			local_muzzle = Vector3(0, 0.057, -0.035)
			parts.append(_joint(chassis.get_node("SlidingSleeve"), Vector3(0, 0, 0.176), Vector3.ZERO, 0.33, 0.71))
			parts.append(_joint(mount, Vector3(0, 0, 0.355), Vector3.ZERO, 0.34, 0.71))
			parts.append(_joint(chassis.get_node("FoldingStock"), Vector3(0, 0.014, -0.014), Vector3(0, -1.66, 0), 0.38, 0.73))
			var pump: Node3D = rig["action"]
			var grip: Node3D = pump.get_node("WalnutGrip")
			parts.append(_joint(grip, Vector3(0, 0, 0.105), Vector3.ZERO, 0.34, 0.72))
			for side: float in [-1.0, 1.0]:
				var jaw := _pivot(chassis, Vector3(side * 0.060, 0.051, -0.238), "CollapseJaw")
				_hull(jaw, Vector3(0, 0, -0.055), Vector3(0.027, 0.047, 0.146), alloy)
				_hull(jaw, Vector3(side * 0.016, 0.013, -0.067), Vector3(0.009, 0.016, 0.103), light)
				parts.append(_joint(jaw, Vector3(side * 0.022, 0, -0.038), Vector3(0, -side * 0.33, 0), 0.44, 0.72))
			hand.z += 0.105
		1:
			control = _pivot(chassis, Vector3(-0.089, 0.065, -0.285), "NeedlePullTab")
			_hull(control, Vector3.ZERO, Vector3(0.039, 0.040, 0.112), alloy)
			_hull(control, Vector3(-0.020, 0, 0.010), Vector3(0.013, 0.025, 0.073), light)
			parts.append(_joint(control, Vector3(0, 0.025, -0.106), Vector3(-0.46, 0, 0), 0.27, 0.73))
			for side: float in [-1.0, 1.0]:
				var lattice := _pivot(chassis, Vector3(side * 0.060, 0.036, -0.345), "NeedleLattice")
				_hull(lattice, Vector3(0, 0.008, -0.069), Vector3(0.024, 0.041, 0.243), alloy)
				_hull(lattice, Vector3(side * 0.010, 0.023, -0.070), Vector3(0.012, 0.013, 0.207), light)
				for pin: int in range(3):
					_hull(lattice, Vector3(-side * 0.007, 0.037, -0.010 - pin * 0.065), Vector3(0.025, 0.025, 0.020), alloy)
				parts.append(_joint(lattice, Vector3(side * 0.032, 0.012, -0.192), Vector3(0, side * 0.09, side * 0.13), 0.34, 0.72, 0.020))
			var crown := _pivot(chassis, Vector3(0, 0.04, -0.636), "NeedleGuide")
			_cylinder(crown, Vector3.ZERO, 0.025, 0.033, 0.084, alloy, BARREL_ROT, 8)
			_cylinder(crown, Vector3(0, 0, -0.040), 0.019, 0.019, 0.009, light, BARREL_ROT, 8)
			parts.append(_joint(crown, Vector3(0, 0, -0.143), Vector3.ZERO, 0.35, 0.73))
			mount = crown
			local_muzzle = Vector3(0, 0, -0.078)
			hand += Vector3(-0.018, 0.009, -0.038)
		2:
			control = _pivot(rig["action"], Vector3(-0.032, 0.072, 0.019), "DeadlockSelector")
			_hull(control, Vector3.ZERO, Vector3(0.044, 0.034, 0.092), alloy)
			_hull(control, Vector3(0, 0.019, -0.019), Vector3(0.038, 0.015, 0.033), light)
			parts.append(_joint(control, Vector3(0, 0.021, -0.017), Vector3(0, -0.82, 0.36), 0.28, 0.73))
			for side: float in [-1.0, 1.0]:
				var wing := _pivot(rig["action"], Vector3(side * 0.052, 0.005, -0.031), "DeadlockSensor")
				_hull(wing, Vector3(0, 0.019, -0.012), Vector3(0.019, 0.043, 0.132), alloy)
				_hull(wing, Vector3(0, 0.043, -0.045), Vector3(0.014, 0.010, 0.057), light)
				parts.append(_joint(wing, Vector3(side * 0.040, 0.060, -0.026), Vector3(0, side * 0.21, -side * 0.77), 0.34, 0.72, 0.012))
		_:
			for side: float in [-1.0, 1.0]:
				var rail := _pivot(chassis, Vector3(side * 0.057, 0.029, -0.420), "ThroughLineRail")
				_hull(rail, Vector3(0, 0, -0.12), Vector3(0.028, 0.032, 0.286), alloy)
				_hull(rail, Vector3(0, 0.021, -0.13), Vector3(0.014, 0.013, 0.244), light)
				parts.append(_joint(rail, Vector3(side * 0.055, 0.031, -0.247), Vector3(0, side * 0.09, side * 0.04), 0.35, 0.72))
			var optic := _pivot(chassis, Vector3(0, 0.192, -0.228), "ThroughLineOptic")
			_hull(optic, Vector3.ZERO, Vector3(0.094, 0.015, 0.109), alloy)
			_hull(optic, Vector3(0, 0.011, 0), Vector3(0.074, 0.011, 0.077), light)
			control = optic
			parts.append(_joint(optic, Vector3(0, 0.067, -0.038), Vector3(-0.42, 0, 0), 0.28, 0.73))
			var crown := _pivot(chassis, Vector3(0, 0.039, -0.926), "ThroughLineCrown")
			_cylinder(crown, Vector3.ZERO, 0.038, 0.038, 0.035, alloy, BARREL_ROT, 8)
			_cylinder(crown, Vector3(0, 0, -0.018), 0.027, 0.027, 0.008, light, BARREL_ROT, 8)
			parts.append(_joint(crown, Vector3(0, 0, -0.076), Vector3(0, 0, -0.35), 0.34, 0.72))
			mount = crown
			local_muzzle = Vector3(0, 0, -0.044)
			hand += Vector3(-0.026, 0.007, -0.055)
	return {"conversion": parts, "conversion_hand": hand, "conversion_control": control,
		"muzzle_mount": mount, "muzzle_local": local_muzzle}

func _shotgun(gun: Node3D) -> Dictionary:
	var walnut := _material(Color("#865638"), 0.05, 0.67, _wood)
	var wood_edge := _material(Color("#a57452"), 0.06, 0.58, _wood)
	var blue := _material(Color("#414e54"), 0.42, 0.50, _grain)
	var brass := _material(Color("#9d794b"), 0.43, 0.50, _grain)
	_hull(gun, Vector3(0, 0.008, -0.102), Vector3(0.146, 0.135, 0.275), blue)
	_hull(gun, Vector3(0, 0.030, -0.137), Vector3(0.137, 0.045, 0.280), _black)
	var stock := _pivot(gun, Vector3(0, 0, 0.03), "FoldingStock")
	_hull(stock, Vector3(0, -0.063, 0.09), Vector3(0.103, 0.133, 0.222), walnut, Vector3(0.16, 0, 0))
	_hull(stock, Vector3(0, -0.063, 0.232), Vector3(0.127, 0.165, 0.133), wood_edge, Vector3(0.15, 0, 0))
	_hull(stock, Vector3(0, -0.058, 0.296), Vector3(0.128, 0.176, 0.028), _recess)
	_guard(gun, Vector3(0, -0.076, -0.001), 0.106)
	# Three rigid telescoping visual sleeves; their geometry never grows or shrinks.
	_cylinder(gun, Vector3(0, 0.057, -0.294), 0.061, 0.061, 0.188, blue)
	_cylinder(gun, Vector3(0, -0.034, -0.294), 0.045, 0.045, 0.188, blue)
	var sleeve := _pivot(gun, Vector3(0, 0, -0.435), "SlidingSleeve")
	_cylinder(sleeve, Vector3(0, 0.057, 0.0), 0.047, 0.047, 0.184, _black)
	_cylinder(sleeve, Vector3(0, -0.034, 0.0), 0.034, 0.034, 0.178, blue)
	var muzzle := _pivot(gun, Vector3(0, 0, -0.717), "SlidingMuzzle")
	_cylinder(muzzle, Vector3(0, 0.057, 0.105), 0.037, 0.037, 0.217, _black)
	_cylinder(muzzle, Vector3(0, -0.034, 0.114), 0.028, 0.028, 0.179, blue)
	_cylinder(muzzle, Vector3(0, 0.057, 0.004), 0.051, 0.051, 0.039, blue)
	_cylinder(muzzle, Vector3(0, 0.057, -0.020), 0.036, 0.036, 0.011, _recess)
	_hull(muzzle, Vector3(0, 0.099, 0.023), Vector3(0.019, 0.017, 0.051), brass)
	_hull(gun, Vector3(-0.077, -0.004, -0.110), Vector3(0.007, 0.044, 0.144), _recess)
	_hull(gun, Vector3(-0.081, -0.008, -0.143), Vector3(0.007, 0.021, 0.069), _edge)
	_fasteners(gun, [-0.027, -0.201], -0.057, 0.074, brass)
	var action_home := Vector3(0.0, -0.044, -0.415)
	var pump := _pivot(gun, action_home, "ArticulatedForeEnd")
	for rail: float in [-1.0,1.0]:
		_hull(gun,Vector3(rail*0.062,-0.038,-0.303),Vector3(0.017,0.023,0.248),_black)
	_hull(pump,Vector3(0,-0.039,-0.006),Vector3(0.173,0.048,0.217),_recess)
	var walnut_grip := _pivot(pump, Vector3.ZERO, "WalnutGrip")
	_hull(walnut_grip, Vector3.ZERO, Vector3(0.165, 0.111, 0.256), walnut)
	for i: int in range(7):
		_hull(walnut_grip, Vector3(0, -0.004, -0.103 + 0.034 * i), Vector3(0.166, 0.103, 0.009), wood_edge)
	var feed_home := Vector3(-0.035, -0.087, -0.164)
	var shell := _pivot(gun, feed_home, "VisibleShell")
	var crimson := _material(Color("#8f3941"), 0.12, 0.57, _grain)
	_cylinder(shell, Vector3.ZERO, 0.026, 0.026, 0.116, crimson)
	_cylinder(shell, Vector3(0, 0, 0.046), 0.028, 0.028, 0.033, _cartridge)
	return _rig(Vector3(0, 0.057, -0.752), pump, action_home, shell, feed_home,
		Vector3(-0.079, -0.108, -0.420), Vector3.ZERO, true, true, 0.015, 0.125)

func _automatic(gun: Node3D) -> Dictionary:
	var tan := _material(Color("#82776a"), 0.34, 0.49, _grain)
	var grey := _material(Color("#526066"), 0.32, 0.45, _grain)
	var olive_dark := _material(Color("#353d35"), 0.13, 0.71, _grip)
	_hull(gun, Vector3(0, 0.022, -0.144), Vector3(0.131, 0.125, 0.336), tan)
	_hull(gun, Vector3(0, -0.035, -0.147), Vector3(0.130, 0.060, 0.326), grey)
	_hull(gun, Vector3(0, -0.085, 0.017), Vector3(0.083, 0.162, 0.105), olive_dark, Vector3(-0.28, 0, 0))
	_guard(gun, Vector3(0, -0.067, -0.041), 0.121)
	_cylinder(gun, Vector3(0, 0.045, 0.155), 0.043, 0.041, 0.22, _black)
	_hull(gun, Vector3(0, 0.010, 0.239), Vector3(0.127, 0.099, 0.137), olive_dark)
	_hull(gun, Vector3(0, -0.030, 0.291), Vector3(0.096, 0.172, 0.027), olive_dark)
	_hull(gun, Vector3(0, 0.021, -0.392), Vector3(0.133, 0.107, 0.261), tan)
	for side: float in [-1.0, 1.0]:
		for i: int in range(6):
			_hull(gun, Vector3(side * 0.067, 0.011, -0.300 - i * 0.032), Vector3(0.011, 0.020, 0.025), _recess)
	_hull(gun, Vector3(0, 0.091, -0.252), Vector3(0.071, 0.025, 0.485), _black)
	_sight(gun, -0.112, 0.121, 0.069)
	_sight(gun, -0.466, 0.118, 0.047)
	_cylinder(gun, Vector3(0, 0.040, -0.579), 0.024, 0.024, 0.165, _black)
	_cylinder(gun, Vector3(0, 0.040, -0.653), 0.034, 0.035, 0.073, grey, BARREL_ROT, 8)
	_cylinder(gun, Vector3(0, 0.040, -0.691), 0.020, 0.020, 0.007, _recess)
	_hull(gun, Vector3(-0.068, 0.043, -0.082), Vector3(0.008, 0.033, 0.130), _recess)
	_fasteners(gun, [-0.019, -0.207], -0.017, 0.067, _bolt)
	var action_home := Vector3(-0.074, 0.040, -0.091)
	var charging := _pivot(gun, action_home, "ArticulatedChargingTab")
	_hull(charging, Vector3.ZERO, Vector3(0.022, 0.022, 0.076), _bolt)
	_hull(charging, Vector3(-0.018, 0, 0.021), Vector3(0.045, 0.050, 0.029), _black)
	var feed_home := Vector3(0, -0.061, -0.180)
	var mag := _pivot(gun, feed_home, "DetachableMagazine")
	_hull(mag, Vector3(0, -0.068, -0.004), Vector3(0.084, 0.146, 0.105), _black)
	_hull(mag, Vector3(0, -0.168, -0.033), Vector3(0.081, 0.087, 0.099), _black, Vector3(0.29, 0, 0))
	_hull(mag, Vector3(0, -0.202, -0.049), Vector3(0.094, 0.026, 0.110), grey, Vector3(0.29, 0, 0))
	_mag_ribs(mag, 0.044, -0.126, -0.020, 4)
	return _rig(Vector3(0, 0.040, -0.714), charging, action_home, mag, feed_home,
		Vector3(-0.078, -0.058, -0.356), Vector3(-0.135, 0.020, -0.080), false, true, 0.012, 0.105)

func _pistol(gun: Node3D) -> Dictionary:
	var stainless := _material(Color("#4c5658"), 0.48, 0.35, _grain)
	var polymer := _material(Color("#394345"), 0.13, 0.67, _grip)
	_hull(gun, Vector3(0, -0.017, -0.090), Vector3(0.112, 0.060, 0.206), polymer)
	_hull(gun, Vector3(0, -0.094, 0.016), Vector3(0.098, 0.159, 0.116), polymer, Vector3(-0.23, 0, 0))
	_hull(gun, Vector3(-0.047, -0.108, 0.020), Vector3(0.010, 0.107, 0.085), _black, Vector3(-0.23, 0, 0))
	_hull(gun, Vector3(0.047, -0.108, 0.020), Vector3(0.010, 0.107, 0.085), _black, Vector3(-0.23, 0, 0))
	_guard(gun, Vector3(0, -0.043, -0.075), 0.106)
	var action_home := Vector3(0, 0.041, -0.108)
	var slide := _pivot(gun, action_home, "ArticulatedSlide")
	_hull(slide, Vector3.ZERO, Vector3(0.118, 0.087, 0.287), stainless)
	_cylinder(slide, Vector3(0, -0.002, -0.145), 0.033, 0.033, 0.014, _recess)
	_cylinder(slide, Vector3(0, -0.006, -0.152), 0.020, 0.020, 0.006, _black)
	_hull(slide, Vector3(-0.060, 0.004, 0.018), Vector3(0.005, 0.024, 0.079), _black)
	for side: float in [-1.0, 1.0]:
		for i: int in range(6):
			_hull(slide, Vector3(side * 0.059, 0.008, 0.130 - i * 0.013), Vector3(0.006, 0.060, 0.006), _black, Vector3(-0.27, 0, 0))
	_sight(slide, 0.099, 0.053, 0.058)
	_hull(slide, Vector3(0, 0.054, -0.119), Vector3(0.023, 0.028, 0.029), _black)
	var feed_home := Vector3(0, -0.159, 0.036)
	var feed := _pivot(gun, feed_home, "DetachableMagazine")
	_hull(feed, Vector3(0, 0.038, -0.012), Vector3(0.069, 0.113, 0.074), stainless, Vector3(-0.21, 0, 0))
	_hull(feed, Vector3(0, -0.014, 0.0), Vector3(0.103, 0.026, 0.107), _black)
	_hull(feed, Vector3(0, 0.093, -0.021), Vector3(0.060, 0.017, 0.061), _cartridge)
	var quiet_module := _pivot(gun,Vector3(0,0.038,-0.257),"PivotSuppressor")
	var sleeve := _material(Color("#485752"),0.37,0.57,_grain)
	_cylinder(quiet_module,Vector3(0,0,-0.083),0.036,0.037,0.177,sleeve,BARREL_ROT,10)
	for z: float in [-0.014,-0.148]:
		_cylinder(quiet_module,Vector3(0,0,z),0.040,0.040,0.025,_black,BARREL_ROT,10)
	_cylinder(quiet_module,Vector3(0,0,-0.175),0.032,0.036,0.025,_edge,BARREL_ROT,10)
	_cylinder(quiet_module,Vector3(0,0,-0.189),0.020,0.021,0.004,_recess,BARREL_ROT,10)
	return _rig(Vector3(0, 0.038, -0.450), slide, action_home, feed, feed_home,
		Vector3(-0.088, -0.100, -0.005), Vector3(-0.084, 0.053, -0.025), false, false, 0.046, 0.105)

func _rifle(gun: Node3D) -> Dictionary:
	var green := _material(Color("#66694f"), 0.21, 0.63, _grain)
	var tan := _material(Color("#ab9772"), 0.12, 0.61, _grip)
	var blued := _material(Color("#4e595e"), 0.48, 0.44, _grain)
	var lens := _material(Color("#437c80"), 0.37, 0.32, null, 0.12)
	_hull(gun, Vector3(0, 0.022, -0.118), Vector3(0.137, 0.117, 0.293), blued)
	_hull(gun, Vector3(0, -0.037, -0.199), Vector3(0.140, 0.052, 0.503), green)
	_hull(gun, Vector3(0, 0.015, -0.394), Vector3(0.103, 0.092, 0.258), green)
	_hull(gun, Vector3(0, -0.105, 0.070), Vector3(0.091, 0.160, 0.087), tan, Vector3(-0.21, 0, 0))
	_guard(gun, Vector3(0, -0.073, -0.021), 0.100)
	_hull(gun, Vector3(0, -0.016, 0.172), Vector3(0.099, 0.087, 0.201), green)
	_hull(gun, Vector3(0, -0.017, 0.261), Vector3(0.103, 0.164, 0.085), green, Vector3(0.12, 0, 0))
	_hull(gun, Vector3(0, -0.015, 0.308), Vector3(0.107, 0.169, 0.026), _black)
	_cylinder(gun, Vector3(0, 0.039, -0.699), 0.022, 0.027, 0.470, _black, BARREL_ROT, 12)
	_cylinder(gun, Vector3(0, 0.039, -0.920), 0.031, 0.028, 0.058, blued)
	_cylinder(gun, Vector3(0, 0.039, -0.953), 0.017, 0.017, 0.009, _recess)
	_hull(gun, Vector3(0, 0.098, -0.120), Vector3(0.077, 0.035, 0.270), _black)
	for z: float in [-0.235, -0.039]:
		_hull(gun, Vector3(0, 0.129, z), Vector3(0.054, 0.056, 0.035), _black)
		_cylinder(gun, Vector3(0, 0.162, z), 0.049, 0.049, 0.027, _edge)
	_cylinder(gun, Vector3(0, 0.162, -0.150), 0.041, 0.041, 0.305, _black)
	_cylinder(gun, Vector3(0, 0.162, -0.304), 0.064, 0.042, 0.094, _black, BARREL_ROT, 12)
	_cylinder(gun, Vector3(0, 0.162, -0.349), 0.049, 0.049, 0.010, lens)
	_cylinder(gun, Vector3(0, 0.162, 0.013), 0.055, 0.055, 0.061, _black)
	_cylinder(gun, Vector3(0, 0.162, 0.044), 0.038, 0.038, 0.008, lens)
	_cylinder(gun, Vector3(0, 0.217, -0.165), 0.021, 0.022, 0.036, _edge, Vector3.ZERO, 10)
	_fasteners(gun, [-0.194, -0.061], 0.028, 0.069, _edge)
	var action_home := Vector3(-0.070, 0.044, -0.055)
	var bolt := _pivot(gun, action_home, "ArticulatedBolt")
	_hull(bolt, Vector3.ZERO, Vector3(0.014, 0.019, 0.102), _bolt)
	_hull(bolt, Vector3(-0.045, -0.028, 0.032), Vector3(0.096, 0.025, 0.024), blued, Vector3(0, 0.0, 0.30))
	_hull(bolt, Vector3(-0.080, -0.041, 0.033), Vector3(0.043, 0.042, 0.047), _black)
	var feed_home := Vector3(0, -0.057, -0.160)
	var feed := _pivot(gun, feed_home, "DetachableMagazine")
	_hull(feed, Vector3(0, -0.043, 0), Vector3(0.092, 0.097, 0.135), _black)
	_hull(feed, Vector3(0, -0.094, 0), Vector3(0.107, 0.028, 0.155), blued)
	_hull(feed, Vector3(0, 0.011, 0.0), Vector3(0.066, 0.019, 0.076), _cartridge)
	_mag_ribs(feed, 0.048, -0.060, -0.018, 3)
	return _rig(Vector3(0, 0.039, -0.970), bolt, action_home, feed, feed_home,
		Vector3(-0.073, -0.073, -0.350), Vector3(-0.143, -0.009, -0.023), false, true, 0.024, 0.125)

func _rig(muzzle: Vector3, action: Node3D, action_home: Vector3, feed: Node3D, feed_home: Vector3,
	hand_rest: Vector3, contact: Vector3, shell: bool, foregrip: bool, recoil_move: float, travel: float) -> Dictionary:
	return {"muzzle": muzzle, "action": action, "action_home": action_home, "feed": feed, "feed_home": feed_home,
		"hand_rest": hand_rest, "contact": contact, "shell": shell, "foregrip": foregrip,
		"recoil_move": recoil_move, "action_travel": travel}

func _build_reward_shell(chassis: Node3D,index: int,ink: Material) -> Node3D:
	var fixture := _pivot(chassis,Vector3.ZERO,"SiegeBore" if index==0 else "WardenRotor")
	if index==0:
		var bore := Vector3(0,0.052,-0.375)
		_cylinder(fixture,bore,0.088,0.086,0.27,_gauntlet,BARREL_ROT,10)
		_cylinder(fixture,bore+Vector3(0,0,-0.137),0.093,0.093,0.030,_edge,BARREL_ROT,10)
		_cylinder(fixture,bore+Vector3(0,0,-0.153),0.071,0.071,0.012,_recess,BARREL_ROT,10)
		for side: float in [-1.0,1.0]:
			_hull(fixture,bore+Vector3(side*0.088,0,0.007),Vector3(0.012,0.025,0.16),ink)
	else:
		fixture.position = Vector3(0,0.043,-0.505)
		for n in 3:
			var angle := TAU*float(n)/3.0
			var point := Vector3(cos(angle),sin(angle),0)*0.047
			_cylinder(fixture,point+Vector3(0,0,-0.091),0.024,0.024,0.33,_edge,BARREL_ROT,8)
			_cylinder(fixture,point+Vector3(0,0,-0.258),0.015,0.015,0.01,_recess,BARREL_ROT,8)
		_cylinder(fixture,Vector3(0,0,-0.18),0.079,0.079,0.043,_gauntlet,BARREL_ROT,10)
		_cylinder(fixture,Vector3(0,0,-0.204),0.031,0.031,0.058,ink,BARREL_ROT,8)
	fixture.hide()
	return fixture

func update_reward_shell(rig: Dictionary,enabled: bool,spin: float=0.0) -> void:
	var shell := rig.get("reward_shell") as Node3D
	if not is_instance_valid(shell):
		return
	shell.visible = enabled
	if shell.name==&"WardenRotor":
		shell.rotation.z = spin

func _add_suit_cuff(hand: Node3D,left: bool,ink: Material) -> void:
	# Gear follows the hand pivots through reload, sprint and conversion. It
	# extends into the bottom of the frame instead of ending in a bare cube.
	var side := -1.0 if left else 1.0
	var arm := _pivot(hand,Vector3(side*0.023,-0.026,0.094),"SegmentedFlightSleeve")
	arm.rotation = Vector3(-0.19,0,side*0.15)
	_hull(arm,Vector3(side*0.009,-0.015,0.085),Vector3(0.106,0.102,0.219),_weave)
	_hull(arm,Vector3(side*0.013,-0.009,0.176),Vector3(0.126,0.112,0.104),_weave)
	for i in 3:
		_hull(arm,Vector3(0,0.039,-0.018+i*0.020),Vector3(0.111,0.023,0.014),_gasket)
	var cuff := _hull(arm,Vector3(0,0.042,0.069),Vector3(0.113,0.035,0.107),_gauntlet)
	cuff.name = "CeramicWristGuard"
	_hull(arm,Vector3(side*0.031,0.056,0.122),Vector3(0.052,0.031,0.036),_gauntlet,Vector3(0.22,0,side*0.21))
	_hull(arm,Vector3(-side*0.037,0.054,0.116),Vector3(0.034,0.021,0.042),_gauntlet)
	for s: float in [-1.0,1.0]:
		_hull(arm,Vector3(s*0.059,0.013,0.156),Vector3(0.009,0.046,0.094),_suit_ink)
		_hull(arm,Vector3(s*0.056,0.013,0.063),Vector3(0.013,0.066,0.021),_gasket)
	_hull(arm,Vector3(side*0.018,0.061,0.049),Vector3(0.042,0.008,0.018),_gasket)
	_hull(arm,Vector3(side*0.018,0.066,0.048),Vector3(0.022,0.005,0.008),ink)
	if not left:
		for i in 3:
			_hull(hand,Vector3(-0.025+0.024*i,0.038,-0.031),Vector3(0.016,0.020,0.025),_gauntlet)

func _add_weapon_trim(chassis: Node3D,index: int,ink: Material) -> void:
	# Unique top silhouettes and chipped ceramic plates visible at hip or
	# in ADS; the animated super conversion still uses the same receivers.
	var service := _pivot(chassis,Vector3.ZERO,["ScatterShroud","RepeaterBridge","SidearmCrown","SurveyOpticLugs"][index])
	match index:
		0:
			for side: float in [-1.0,1.0]:
				_hull(service,Vector3(side*0.055,0.072,-0.255),Vector3(0.023,0.053,0.193),_edge)
				for n in 3:
					_hull(service,Vector3(side*0.067,0.079,-0.229-n*0.045),Vector3(0.008,0.025,0.024),_recess,Vector3(0.25,0,0))
			_hull(service,Vector3(0,0.092,-0.176),Vector3(0.096,0.029,0.120),_black)
			_hull(service,Vector3(0,0.108,-0.140),Vector3(0.032,0.006,0.014),ink)
		1:
			for side: float in [-1.0,1.0]:
				_hull(service,Vector3(side*0.069,0.046,-0.416),Vector3(0.015,0.044,0.172),_edge)
				_hull(service,Vector3(side*0.078,0.048,-0.452),Vector3(0.009,0.021,0.064),_gasket)
				_hull(service,Vector3(side*0.084,0.050,-0.443),Vector3(0.007,0.006,0.035),ink)
			for n in 5:
				_hull(service,Vector3(0,0.105,-0.171-n*0.036),Vector3(0.064,0.012,0.008),_edge)
		2:
			for side: float in [-1.0,1.0]:
				_hull(service,Vector3(side*0.057,-0.027,-0.148),Vector3(0.009,0.024,0.103),_edge)
				_hull(service,Vector3(side*0.063,-0.026,-0.165),Vector3(0.004,0.007,0.027),ink)
		3:
			for side: float in [-1.0,1.0]:
				_hull(service,Vector3(side*0.045,0.152,-0.184),Vector3(0.025,0.052,0.061),_black)
				_hull(service,Vector3(side*0.059,0.157,-0.187),Vector3(0.009,0.027,0.033),_edge)
				_hull(service,Vector3(side*0.068,0.163,-0.188),Vector3(0.004,0.007,0.018),ink)
			for n in 4:
				_hull(service,Vector3(0,0.060,-0.484-n*0.042),Vector3(0.070,0.018,0.014),_edge)

## The gun, finisher and climbing rigs are differently posed copies of
## the same suit. Keep the actual glove, armor, textile, and ink shared.
func build_field_glove(parent: Node3D,label: String,left: bool,open: bool) -> Dictionary:
	var glove := _pivot(parent,Vector3.ZERO,label)
	var fingers: Array[Node3D] = []
	if open:
		var side := -1.0 if left else 1.0
		_hull(glove,Vector3(side*.017,-.011,.093),Vector3(.125,.110,.204),_sleeve,Vector3(-.20,0,side*.17))
		_hull(glove,Vector3.ZERO,Vector3(.110,.094,.122),_glove)
		_hull(glove,Vector3(0,.047,.009),Vector3(.093,.015,.082),_black)
		for i in 4:
			var finger := _pivot(glove,Vector3(-.039+.026*i,.003,-.052),"Finger%d"%i)
			_hull(finger,Vector3(0,0,-.035),Vector3(.023,.030,.076-absf(float(i)-1.5)*.009),_glove)
			_hull(finger,Vector3(0,.004,-.068),Vector3(.022,.027,.024),_gasket)
			fingers.append(finger)
		_hull(glove,Vector3(side*.057,.007,-.018),Vector3(.038,.040,.066),_glove,Vector3(.28,side*.36,0))
	else:
		_hand_shape(glove,left)
	_add_suit_cuff(glove,left,_field_ink)
	glove.hide()
	return {"node":glove,"fingers":fingers}

func build_field_boot(parent: Node3D) -> Node3D:
	var boot := _pivot(parent,Vector3.ZERO,"FinisherArmoredBoot")
	_hull(boot,Vector3(0,-.042,-.021),Vector3(.157,.087,.271),_weave)
	_hull(boot,Vector3(0,-.093,-.032),Vector3(.175,.036,.297),_black)
	_hull(boot,Vector3(0,-.019,-.103),Vector3(.150,.064,.100),_gauntlet,Vector3(-.11,0,0))
	_hull(boot,Vector3(0,.009,.077),Vector3(.132,.135,.148),_gasket)
	_hull(boot,Vector3(0,.044,.057),Vector3(.100,.049,.078),_gauntlet,Vector3(.14,0,0))
	for i in 5:
		_hull(boot,Vector3(0,-.113,-.146+float(i)*.049),Vector3(.174,.013,.020),_recess)
	boot.hide()
	return boot

func build_suit_link(parent: Node3D,label: String,lower: bool,leg: bool) -> Node3D:
	var link := _pivot(parent,Vector3.ZERO,label)
	var width := .128 if leg else .089
	# Unit-length skin; posing changes only its span between joints.
	_hull(link,Vector3.ZERO,Vector3(width,1.07,width*.90),_weave)
	_hull(link,Vector3(0,-.15,0),Vector3(width*1.03,.095,width*.91),_gasket)
	_hull(link,Vector3(0,.17,-width*.38),Vector3(width*.73,.47,width*.29),_gauntlet,Vector3(0,.08,0))
	if lower:
		_hull(link,Vector3(0,.32,-width*.41),Vector3(width*.42,.084,width*.19),_suit_ink)
	link.hide()
	return link

func _pistol_support_shape(hand: Node3D) -> void:
	_hull(hand, Vector3(-0.026, -0.015, 0.089), Vector3(0.102, 0.092, 0.181), _sleeve, Vector3(-0.18, 0, -0.22))
	_hull(hand, Vector3(0, 0.017, 0.01), Vector3(0.091, 0.065, 0.104), _glove)
	for digit: int in range(4):
		_hull(hand, Vector3(0.018 + digit * 0.016, 0.044, -0.046), Vector3(0.020, 0.029, 0.065), _glove, Vector3(0.27, 0.18, 0.22))
	_hull(hand, Vector3(-0.035, 0.062, -0.026), Vector3(0.031, 0.029, 0.089), _glove, Vector3(0.42, 0.10, -0.28))

func _hand_shape(hand: Node3D, left: bool) -> void:
	var side: float = -1.0 if left else 1.0
	_hull(hand, Vector3(side * 0.017, -0.011, 0.093), Vector3(0.125, 0.110, 0.204), _sleeve, Vector3(-0.20, 0, side * 0.17))
	_hull(hand, Vector3.ZERO, Vector3(0.110, 0.094, 0.122), _glove)
	_hull(hand, Vector3(0.0, 0.047, 0.009), Vector3(0.093, 0.015, 0.082), _black)
	for i: int in range(4):
		_hull(hand, Vector3(-0.039 + 0.026 * i, 0.005, -0.058), Vector3(0.024, 0.031, 0.076), _glove, Vector3(0.58, 0, 0))
	_hull(hand, Vector3(side * 0.057, 0.007, -0.018), Vector3(0.038, 0.040, 0.066), _glove, Vector3(0.28, side * 0.36, 0))

func _sight(gun: Node3D, z: float, y: float, w: float) -> void:
	_hull(gun, Vector3(0, y, z), Vector3(w, 0.022, 0.036), _black)
	for side: float in [-1.0, 1.0]:
		_hull(gun, Vector3(side * (w * 0.37), y + 0.019, z), Vector3(0.013, 0.040, 0.031), _black)

func _guard(gun: Node3D, at: Vector3, length: float) -> void:
	_hull(gun, at + Vector3(0, -0.049, 0), Vector3(0.057, 0.014, length), _black)
	_hull(gun, at + Vector3(0, -0.028, -length * 0.49), Vector3(0.054, 0.051, 0.016), _black)
	_hull(gun, at + Vector3(0, -0.020, 0.016), Vector3(0.014, 0.042, 0.018), _edge, Vector3(0.30, 0, 0))

func _fasteners(gun: Node3D, z_values: Array, y: float, x: float, color: Material) -> void:
	for side: float in [-1.0, 1.0]:
		for z: float in z_values:
			_cylinder(gun, Vector3(side * x, y, z), 0.011, 0.011, 0.006, color, SIDE_ROT, 6)

func _mag_ribs(mag: Node3D, width: float, y: float, z: float, count: int) -> void:
	for side: float in [-1.0, 1.0]:
		for i: int in range(count):
			_hull(mag, Vector3(side * width, y, z + 0.017 * i), Vector3(0.006, 0.090, 0.007), _edge)

func _pivot(parent: Node3D, at: Vector3, label: String) -> Node3D:
	var node := Node3D.new()
	node.name = label
	parent.add_child(node)
	node.position = at
	return node

func _hull(parent: Node3D, at: Vector3, size: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	# Chamfered extrusion prevents the main silhouettes reading like stacked cubes.
	var h: Vector3 = size * 0.5
	var chamfer: float = minf(size.x, size.y) * 0.16
	var cross_section := PackedVector2Array([
		Vector2(-h.x + chamfer, -h.y), Vector2(h.x - chamfer, -h.y), Vector2(h.x, -h.y + chamfer),
		Vector2(h.x, h.y - chamfer), Vector2(h.x - chamfer, h.y), Vector2(-h.x + chamfer, h.y),
		Vector2(-h.x, h.y - chamfer), Vector2(-h.x, -h.y + chamfer),
	])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge_depth := minf(minf(size.x,size.y)*0.083,h.z*0.39)
	for i: int in range(8):
		var a: Vector2 = cross_section[i]
		var b: Vector2 = cross_section[(i + 1) % 8]
		var af := Vector3(a.x, a.y, h.z-edge_depth)
		var bf := Vector3(b.x, b.y, h.z-edge_depth)
		var ab := Vector3(a.x, a.y, -h.z+edge_depth)
		var bb := Vector3(b.x, b.y, -h.z+edge_depth)
		var tip_a := a * 0.91
		var tip_b := b * 0.91
		var a_front := Vector3(tip_a.x,tip_a.y,h.z)
		var b_front := Vector3(tip_b.x,tip_b.y,h.z)
		var a_back := Vector3(tip_a.x,tip_a.y,-h.z)
		var b_back := Vector3(tip_b.x,tip_b.y,-h.z)
		_tri(st, Vector3(0, 0, h.z), a_front, b_front, Vector3.BACK, size)
		_tri(st, Vector3(0, 0, -h.z), b_back, a_back, Vector3.FORWARD, size)
		var normal := Vector3(b.y - a.y, a.x - b.x, 0).normalized()
		var front := (normal + Vector3.BACK*0.72).normalized()
		var back := (normal + Vector3.FORWARD*0.72).normalized()
		_tri(st, a_front, af, bf, front, size)
		_tri(st, a_front, bf, b_front, front, size)
		_tri(st, ab, a_back, b_back, back, size)
		_tri(st, ab, b_back, bb, back, size)
		_tri(st, af, ab, bb, normal, size)
		_tri(st, af, bb, bf, normal, size)
	return _mesh(parent, at, st.commit(), material, rotation)

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3, size: Vector3) -> void:
	for vertex: Vector3 in [a, c, b]:
		st.set_normal(normal)
		if absf(normal.z) > 0.6:
			st.set_uv(Vector2(vertex.x / size.x + 0.5, vertex.y / size.y + 0.5))
		elif absf(normal.y) > absf(normal.x):
			st.set_uv(Vector2(vertex.x / size.x + 0.5, vertex.z / size.z + 0.5))
		else:
			st.set_uv(Vector2(vertex.y / size.y + 0.5, vertex.z / size.z + 0.5))
		st.add_vertex(vertex)

func _cylinder(parent: Node3D, at: Vector3, a: float, b: float, length: float, material: Material,
	rotation: Vector3 = BARREL_ROT, facets: int = 10) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = a
	shape.bottom_radius = b
	shape.height = length
	shape.radial_segments = facets
	return _mesh(parent, at, shape, material, rotation)

func _mesh(parent: Node3D, at: Vector3, resource: Mesh, material: Material, rotation: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = resource
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position = at
	node.rotation = rotation
	return node

func _material(tint: Color, metal: float, rough: float, texture: Texture2D = null, glow: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = metal
	mat.roughness = rough
	mat.albedo_texture = texture
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = glow
	return mat

func _pattern(kind: int) -> ImageTexture:
	var image := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 688 + kind
	for y: int in range(64):
		for x: int in range(64):
			var value: float
			match kind:
				1:
					var line: float = sin(x * 0.40 + sin(y * 0.08 + x * 0.06) * 2.8) * 0.5 + 0.5
					value = 0.66 + line * 0.28 + rng.randf() * 0.07
				2:
					var twill := sin(float(x+y)*PI*.47) * sin(float(y)*PI*.50)
					value = 0.80 + twill*.052 + rng.randf()*.048
				_:
					var strokes := sin(float(y)*2.57+sin(float(x)*0.096)*0.73)
					var handling := sin(float(x)*0.13)*sin(float(y)*0.092)
					value = 0.91 + strokes*.037 + handling*.030 + rng.randf()*.019
			image.set_pixel(x, y, Color(value, value, value, 1.0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _interval(value: float, start: float, end: float) -> float:
	return smoothstep(start, end, value)
