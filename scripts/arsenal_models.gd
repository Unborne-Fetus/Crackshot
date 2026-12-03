extends RefCounted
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

func build(index: int, weapon_name: String, accent: Color) -> Dictionary:
	var gun := Node3D.new()
	gun.name = weapon_name.replace(" ", "")
	var base_form := _pivot(gun, Vector3.ZERO, "StandardForm")
	var super_geo := _pivot(gun, Vector3.ZERO, "SuperForm")
	var accent_mat := _material(accent.lightened(0.2), 0.26, 0.40, null, 1.45)
	var rig: Dictionary
	match index:
		0: rig = _shotgun(base_form)
		1: rig = _automatic(base_form)
		2: rig = _pistol(base_form)
		_: rig = _rifle(base_form)
	rig.merge(_alternate_weapon(index, super_geo, accent, accent_mat))
	var right_hand := _pivot(gun, Vector3(0.04, -0.103, 0.11), "FiringGlove")
	if index == 2:
		right_hand.position = Vector3(0.046, -0.105, 0.073)
	_hand_shape(right_hand, false)
	var left_hand := _pivot(gun, rig["hand_rest"], "SupportGlove")
	_hand_shape(left_hand, true)
	rig.merge({"model": gun, "base": base_form, "super": super_geo, "offhand": left_hand})
	apply_pose(rig, 0.0, false, 0.0)
	apply_form(rig, 0.0, 0.0)
	return rig

## Called each frame, always restoring rest transforms after interruption or swap.
func apply_pose(rig: Dictionary, progress: float, reloading: bool, shot_pose: float) -> void:
	var moving: Node3D = rig["action"]
	var hand: Node3D = rig["offhand"]
	var feed: Node3D = rig["feed"]
	var action_home: Vector3 = rig["action_home"]
	var feed_home: Vector3 = rig["feed_home"]
	var hand_rest: Vector3 = rig["hand_rest"]
	var contact: Vector3 = rig["contact"]
	moving.position = action_home
	moving.rotation = Vector3.ZERO
	feed.position = feed_home
	feed.rotation = Vector3.ZERO
	feed.visible = not bool(rig["shell"])
	hand.position = hand_rest
	hand.rotation = Vector3(0.28, -0.06, -0.48)
	hand.visible = reloading or bool(rig["foregrip"])
	if not reloading:
		moving.position.z += shot_pose * float(rig["recoil_move"])
		return
	var t: float = clampf(progress, 0.0, 1.0)
	if bool(rig["shell"]):
		# Stage two visible feed insertions, then return the support hand and
		# articulate the fore-end. This conveys reloading even with the HUD off.
		var lower := Vector3(-0.16, -0.26, 0.025)
		var raise: float = _interval(t, 0.03, 0.20)
		var pump: float = _interval(t, 0.70, 0.79) - _interval(t, 0.79, 0.92)
		moving.position.z += pump * 0.125
		hand.position = hand_rest.lerp(lower, raise)
		if t >= 0.2 and t < 0.68:
			var pulse: float = fmod((t - 0.20) / 0.24, 1.0)
			var bring: float = smoothstep(0.05, 0.72, pulse)
			feed.visible = pulse < 0.77
			feed.position = lower.lerp(feed_home, bring)
			feed.rotation.x = lerpf(0.70, 0.0, bring)
			hand.position = lower.lerp(feed_home + Vector3(-0.047, -0.035, 0.025), bring)
		elif t >= 0.68:
			hand.position = lower.lerp(hand_rest + Vector3(0.0, 0.0, pump * 0.125), _interval(t, 0.68, 0.87))
		return

	# Pick up a new visible magazine from below camera after the old one has
	# cleared frame; the hand then follows the visible bolt/slide motion.
	var out := Vector3(-0.18, -0.31, 0.055)
	var incoming := Vector3(-0.27, -0.36, 0.10)
	var touch: Vector3 = feed_home + Vector3(-0.053, -0.045, 0.044)
	if t < 0.17:
		hand.position = hand_rest.lerp(touch, _interval(t, 0.0, 0.17))
	elif t < 0.38:
		var extract: float = _interval(t, 0.17, 0.36)
		feed.position = feed_home + out * extract
		feed.rotation.z = -0.40 * extract
		feed.visible = t < 0.35
		hand.position = touch + out * extract
		hand.rotation.z = -0.60 - extract * 0.35
	elif t < 0.69:
		var seat: float = _interval(t, 0.39, 0.66)
		feed.position = feed_home + incoming * (1.0 - seat)
		feed.rotation.z = -0.47 * (1.0 - seat)
		hand.position = touch + incoming * (1.0 - seat)
		hand.rotation.z = -0.60 - (1.0 - seat) * 0.30
	else:
		var latch: float = _interval(t, 0.74, 0.81) - _interval(t, 0.81, 0.91)
		moving.position.z += latch * float(rig["action_travel"])
		hand.position = touch.lerp(contact, _interval(t, 0.68, 0.77))
		if t > 0.78:
			hand.position = (contact + Vector3(0.0, 0.0, latch * float(rig["action_travel"]))).lerp(hand_rest, _interval(t, 0.89, 1.0))

## Deterministic staged changeover. The original form retracts behind the hand
## while the separate alternate silhouette extends and its moving piece seats.
func apply_form(rig: Dictionary, amount: float, shot_pose: float) -> Vector3:
	var base_form: Node3D = rig["base"]
	var alternate: Node3D = rig["super"]
	var latch: Node3D = rig["super_latch"]
	var t: float = clampf(amount, 0.0, 1.0)
	var retract: float = smoothstep(0.0, 0.60, t)
	var unfold: float = smoothstep(0.38, 1.0, t)
	base_form.visible = t < 0.63
	alternate.visible = t > 0.36
	base_form.position = Vector3(0.017, -0.046, 0.105) * retract
	base_form.rotation = Vector3(0.19, -0.27, -0.24) * retract
	base_form.scale = Vector3(1.0 - 0.42 * retract, 1.0 - 0.36 * retract, 1.0 - 0.60 * retract)
	alternate.position = Vector3(-0.021, -0.054, 0.166) * (1.0 - unfold)
	alternate.rotation = Vector3(-0.16, 0.27, 0.29) * (1.0 - unfold)
	alternate.scale = Vector3(0.40 + 0.60 * unfold, 0.58 + 0.42 * unfold, 0.46 + 0.54 * unfold)
	var seat: float = smoothstep(0.66, 1.0, t)
	latch.position = Vector3(rig["super_latch_home"]) + Vector3(rig["latch_travel"]) * (1.0 - seat)
	latch.position.z += shot_pose * 0.032 * unfold
	latch.rotation.z = (1.0 - seat) * float(rig["latch_roll"])
	var hand: Node3D = rig["offhand"]
	if t > 0.0:
		hand.position = hand.position.lerp(Vector3(rig["super_hand"]), unfold)
		hand.position.y += sin(t * PI) * 0.034
		hand.rotation.z += sin(t * PI) * -0.27
	var chosen: Node3D = alternate if t >= 0.57 else base_form
	var muzzle: Vector3 = rig["super_muzzle"] if t >= 0.57 else rig["muzzle"]
	return chosen.transform * muzzle

func _alternate_weapon(index: int, parent: Node3D, color: Color, light: Material) -> Dictionary:
	var alloy := _material(color.darkened(0.52), 0.40, 0.48, _grain)
	var enamel := _material(color.darkened(0.23), 0.24, 0.45, _grain)
	var dark := _material(Color("#22262b"), 0.32, 0.53, _grip)
	var visor := _material(color.lightened(0.48), 0.35, 0.34, null, 0.45)
	var latch: Node3D
	var muzzle := Vector3.ZERO
	var hand := Vector3.ZERO
	var travel := Vector3.ZERO
	var roll: float = 0.0
	match index:
		0:
			# Compact fictional close weapon: no full stock, broad receiver and
			# two visually separate short apertures rather than the long base tube.
			_hull(parent, Vector3(0, 0.02, -0.125), Vector3(0.202, 0.142, 0.265), alloy)
			_hull(parent, Vector3(0, -0.042, -0.074), Vector3(0.164, 0.083, 0.194), enamel)
			_hull(parent, Vector3(0, -0.092, 0.022), Vector3(0.095, 0.150, 0.114), dark, Vector3(-0.22, 0, 0))
			_hull(parent, Vector3(0, -0.032, 0.125), Vector3(0.139, 0.114, 0.072), dark)
			_guard(parent, Vector3(0, -0.060, -0.040), 0.098)
			for side: float in [-1.0, 1.0]:
				_cylinder(parent, Vector3(side * 0.054, 0.044, -0.236), 0.048, 0.054, 0.226, dark, BARREL_ROT, 8)
				_cylinder(parent, Vector3(side * 0.054, 0.044, -0.349), 0.052, 0.052, 0.036, enamel, BARREL_ROT, 8)
				_cylinder(parent, Vector3(side * 0.054, 0.044, -0.369), 0.033, 0.033, 0.007, _recess, BARREL_ROT, 8)
				for rib: int in range(3):
					_hull(parent, Vector3(side * 0.106, 0.010, -0.139 - rib * 0.035), Vector3(0.015, 0.063, 0.016), light)
			latch = _pivot(parent, Vector3(0.0, -0.038, -0.241), "CloseCollapseSleeve")
			_hull(latch, Vector3.ZERO, Vector3(0.174, 0.057, 0.123), enamel)
			_hull(latch, Vector3(0, -0.027, -0.020), Vector3(0.107, 0.009, 0.078), light)
			muzzle = Vector3(0, 0.043, -0.395)
			hand = Vector3(-0.088, -0.081, -0.211)
			travel = Vector3(0.0, -0.046, 0.094)
			roll = 0.18
		1:
			# Long, thin energized lattice. The coil floats visibly between rods.
			_hull(parent, Vector3(0, 0.033, -0.150), Vector3(0.119, 0.110, 0.305), alloy)
			_hull(parent, Vector3(0, -0.073, 0.013), Vector3(0.093, 0.149, 0.098), dark, Vector3(-0.23, 0, 0))
			_hull(parent, Vector3(0, 0.034, 0.203), Vector3(0.046, 0.047, 0.222), enamel)
			_hull(parent, Vector3(0, 0.014, 0.309), Vector3(0.094, 0.122, 0.031), dark)
			_hull(parent, Vector3(0, -0.068, -0.181), Vector3(0.070, 0.110, 0.136), enamel, Vector3(0.19, 0, 0))
			_guard(parent, Vector3(0, -0.061, -0.040), 0.102)
			_cylinder(parent, Vector3(0, 0.034, -0.528), 0.020, 0.022, 0.519, light, BARREL_ROT, 8)
			for q: float in [-1.0, 1.0]:
				_hull(parent, Vector3(q * 0.059, 0.037, -0.564), Vector3(0.023, 0.029, 0.502), enamel)
				_hull(parent, Vector3(q * 0.078, 0.034, -0.444), Vector3(0.014, 0.035, 0.214), alloy)
			for ring: int in range(5):
				_cylinder(parent, Vector3(0, 0.034, -0.332 - 0.087 * ring), 0.052, 0.052, 0.025, dark, BARREL_ROT, 6)
			latch = _pivot(parent, Vector3(0, 0.066, -0.731), "NeedleStreamFieldGuide")
			_hull(latch, Vector3(0, 0, -0.026), Vector3(0.120, 0.046, 0.124), alloy)
			_hull(latch, Vector3(0, 0.022, -0.013), Vector3(0.071, 0.018, 0.100), light)
			muzzle = Vector3(0, 0.034, -0.820)
			hand = Vector3(-0.072, -0.028, -0.395)
			travel = Vector3(0.0, 0.030, 0.140)
			roll = 0.0
		2:
			# Open-frame wide pistol with distinct twin tracker wings and large ring.
			_hull(parent, Vector3(0, 0.039, -0.115), Vector3(0.179, 0.108, 0.236), alloy)
			_hull(parent, Vector3(0, -0.093, 0.032), Vector3(0.103, 0.158, 0.118), dark, Vector3(-0.22, 0, 0))
			_guard(parent, Vector3(0, -0.051, -0.060), 0.114)
			_cylinder(parent, Vector3(0, 0.045, -0.230), 0.053, 0.061, 0.138, enamel, BARREL_ROT, 8)
			_cylinder(parent, Vector3(0, 0.045, -0.302), 0.040, 0.040, 0.008, _recess, BARREL_ROT, 8)
			_hull(parent, Vector3(0, 0.145, -0.035), Vector3(0.071, 0.046, 0.066), alloy)
			_hull(parent, Vector3(0, 0.169, -0.046), Vector3(0.047, 0.010, 0.046), visor)
			for side: float in [-1.0, 1.0]:
				_hull(parent, Vector3(side * 0.111, 0.105, -0.103), Vector3(0.045, 0.030, 0.220), enamel, Vector3(0.0, side * 0.16, side * 0.32))
				_hull(parent, Vector3(side * 0.098, 0.055, -0.196), Vector3(0.039, 0.020, 0.092), dark)
				_hull(parent, Vector3(side * 0.119, 0.118, -0.161), Vector3(0.014, 0.018, 0.112), light)
			latch = _pivot(parent, Vector3(0, 0.118, -0.230), "DeadlockSensorGate")
			_hull(latch, Vector3.ZERO, Vector3(0.201, 0.030, 0.052), enamel)
			_hull(latch, Vector3(0, 0.016, 0), Vector3(0.091, 0.014, 0.028), light)
			muzzle = Vector3(0, 0.044, -0.326)
			travel = Vector3(0.0, 0.067, 0.094)
			roll = 0.13
		_:
			# Long rifle becomes the offset-rail silhouette of a through-line projector.
			_hull(parent, Vector3(0, 0.029, -0.163), Vector3(0.171, 0.136, 0.351), alloy)
			_hull(parent, Vector3(0, -0.084, 0.038), Vector3(0.094, 0.159, 0.103), dark, Vector3(-0.18, 0, 0))
			_guard(parent, Vector3(0, -0.070, -0.050), 0.116)
			_hull(parent, Vector3(0, -0.020, 0.235), Vector3(0.118, 0.076, 0.202), enamel)
			_hull(parent, Vector3(0, -0.020, 0.333), Vector3(0.123, 0.135, 0.031), dark)
			_hull(parent, Vector3(0, -0.067, -0.356), Vector3(0.142, 0.073, 0.245), enamel)
			_cylinder(parent, Vector3(0, 0.035, -0.721), 0.029, 0.029, 0.608, light, BARREL_ROT, 8)
			for side: float in [-1.0, 1.0]:
				_hull(parent, Vector3(side * 0.083, 0.071, -0.706), Vector3(0.030, 0.039, 0.634), enamel)
				_hull(parent, Vector3(side * 0.109, 0.069, -0.773), Vector3(0.012, 0.022, 0.497), light)
			_cylinder(parent, Vector3(0, 0.171, -0.207), 0.065, 0.065, 0.305, dark, BARREL_ROT, 8)
			_cylinder(parent, Vector3(0, 0.171, -0.050), 0.044, 0.044, 0.009, visor, BARREL_ROT, 8)
			_cylinder(parent, Vector3(0, 0.171, -0.365), 0.052, 0.052, 0.009, visor, BARREL_ROT, 8)
			_hull(parent, Vector3(0, 0.135, -0.241), Vector3(0.079, 0.053, 0.112), alloy)
			latch = _pivot(parent, Vector3(0, 0.038, -0.977), "ThroughLineAperture")
			_cylinder(latch, Vector3.ZERO, 0.096, 0.096, 0.077, alloy, BARREL_ROT, 8)
			_cylinder(latch, Vector3(0, 0, -0.042), 0.065, 0.065, 0.011, light, BARREL_ROT, 8)
			_cylinder(latch, Vector3(0, 0, -0.050), 0.040, 0.040, 0.007, _recess, BARREL_ROT, 8)
			muzzle = Vector3(0, 0.038, -1.060)
			hand = Vector3(-0.078, -0.083, -0.409)
			travel = Vector3(0.02, 0.017, 0.157)
			roll = -0.32
	return {"super_latch": latch, "super_latch_home": latch.position, "super_muzzle": muzzle,
		"super_hand": hand, "latch_travel": travel, "latch_roll": roll}

func _shotgun(gun: Node3D) -> Dictionary:
	var walnut := _material(Color("#865638"), 0.05, 0.67, _wood)
	var wood_edge := _material(Color("#a57452"), 0.06, 0.58, _wood)
	var blue := _material(Color("#414e54"), 0.42, 0.50, _grain)
	var brass := _material(Color("#9d794b"), 0.43, 0.50, _grain)
	_hull(gun, Vector3(0, 0.008, -0.102), Vector3(0.146, 0.135, 0.275), blue)
	_hull(gun, Vector3(0, 0.030, -0.137), Vector3(0.137, 0.045, 0.280), _black)
	_hull(gun, Vector3(0, -0.063, 0.12), Vector3(0.103, 0.133, 0.222), walnut, Vector3(0.16, 0, 0))
	_hull(gun, Vector3(0, -0.063, 0.262), Vector3(0.127, 0.165, 0.133), wood_edge, Vector3(0.15, 0, 0))
	_hull(gun, Vector3(0, -0.058, 0.326), Vector3(0.128, 0.176, 0.028), _recess)
	_guard(gun, Vector3(0, -0.076, -0.001), 0.106)
	_cylinder(gun, Vector3(0, 0.057, -0.467), 0.047, 0.047, 0.513, _black)
	_cylinder(gun, Vector3(0, -0.034, -0.462), 0.036, 0.036, 0.459, blue)
	_cylinder(gun, Vector3(0, 0.057, -0.714), 0.052, 0.052, 0.047, blue)
	_cylinder(gun, Vector3(0, 0.057, -0.739), 0.036, 0.036, 0.007, _recess)
	_cylinder(gun, Vector3(0, -0.034, -0.693), 0.041, 0.041, 0.035, _edge)
	_hull(gun, Vector3(0, 0.111, -0.610), Vector3(0.018, 0.018, 0.086), brass)
	_hull(gun, Vector3(-0.077, -0.004, -0.110), Vector3(0.007, 0.044, 0.144), _recess)
	_hull(gun, Vector3(-0.081, -0.008, -0.143), Vector3(0.007, 0.021, 0.069), _edge)
	_fasteners(gun, [-0.027, -0.201], -0.057, 0.074, brass)
	var action_home := Vector3(0.0, -0.044, -0.415)
	var pump := _pivot(gun, action_home, "ArticulatedForeEnd")
	_hull(pump, Vector3.ZERO, Vector3(0.165, 0.111, 0.256), walnut)
	for i: int in range(7):
		_hull(pump, Vector3(0, -0.004, -0.103 + 0.034 * i), Vector3(0.166, 0.103, 0.009), wood_edge)
	var feed_home := Vector3(-0.035, -0.087, -0.164)
	var shell := _pivot(gun, feed_home, "VisibleShell")
	var crimson := _material(Color("#8f3941"), 0.12, 0.57, _grain)
	_cylinder(shell, Vector3.ZERO, 0.026, 0.026, 0.116, crimson)
	_cylinder(shell, Vector3(0, 0, 0.046), 0.028, 0.028, 0.033, _cartridge)
	return _rig(Vector3(0, 0.057, -0.752), pump, action_home, shell, feed_home,
		Vector3(-0.079, -0.108, -0.420), Vector3.ZERO, true, true, 0.015, 0.125)

func _automatic(gun: Node3D) -> Dictionary:
	var tan := _material(Color("#a89d81"), 0.23, 0.58, _grain)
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
	var stainless := _material(Color("#a6a8a0"), 0.39, 0.41, _grain)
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
	return _rig(Vector3(0, 0.038, -0.275), slide, action_home, feed, feed_home,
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
	for i: int in range(8):
		var a: Vector2 = cross_section[i]
		var b: Vector2 = cross_section[(i + 1) % 8]
		var af := Vector3(a.x, a.y, h.z)
		var bf := Vector3(b.x, b.y, h.z)
		var ab := Vector3(a.x, a.y, -h.z)
		var bb := Vector3(b.x, b.y, -h.z)
		_tri(st, Vector3(0, 0, h.z), af, bf, Vector3.BACK, size)
		_tri(st, Vector3(0, 0, -h.z), bb, ab, Vector3.FORWARD, size)
		var normal := Vector3(b.y - a.y, a.x - b.x, 0).normalized()
		_tri(st, af, ab, bb, normal, size)
		_tri(st, af, bb, bf, normal, size)
	return _mesh(parent, at, st.commit(), material, rotation)

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3, size: Vector3) -> void:
	for vertex: Vector3 in [a, c, b]:
		st.set_normal(normal)
		if absf(normal.z) > 0.6:
			st.set_uv(Vector2(vertex.x / size.x + 0.5, vertex.y / size.y + 0.5))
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
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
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
					value = 0.67 + 0.26 * float((px(x) + px(y)) % 2) + rng.randf() * 0.07
				_:
					value = 0.78 + rng.randf() * 0.22
			image.set_pixel(x, y, Color(value, value, value, 1.0))
	return ImageTexture.create_from_image(image)

func px(value: int) -> int:
	return value / 2

func _interval(value: float, start: float, end: float) -> float:
	return smoothstep(start, end, value)
