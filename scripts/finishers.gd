extends RefCounted
## Camera-local choreography. Every move shares the same physical approach,
## contact check, and single damage beat. Only timing/poses are authored here.

const NAMES := ["Drive Punch", "Cross Hook", "Rising Strike", "Hammer Drop", "Twin Tap", "Palm Shove"]
const LEFT_HOME := Vector3(-0.48, -0.62, -0.44)
const RIGHT_HOME := Vector3(0.51, -0.62, -0.41)

const LOAD := [Vector3(0.37,-0.17,-0.40), Vector3(0.68,-0.05,-0.49),
	Vector3(0.24,-0.53,-0.52), Vector3(0.29,0.41,-0.48),
	Vector3(0.39,-0.14,-0.44), Vector3(0.31,-0.27,-0.57)]
const CONTACT := [Vector3(0.04,-0.09,-1.01), Vector3(-0.22,-0.10,-0.96),
	Vector3(0.10,0.24,-0.97), Vector3(0.06,-0.28,-0.99),
	Vector3(-0.03,-0.04,-1.02), Vector3(0.17,-0.18,-0.92)]
const CARRY := [Vector3(-0.10,-0.16,-1.06), Vector3(-0.47,-0.14,-0.79),
	Vector3(0.02,0.45,-0.83), Vector3(-0.04,-0.46,-0.91),
	Vector3(-0.14,-0.13,-1.03), Vector3(0.17,-0.14,-1.05)]
const LOAD_ANGLES := [Vector3(0.61,-0.31,0.74), Vector3(0.06,-1.17,0.51),
	Vector3(0.77,-0.17,1.14), Vector3(-0.94,0.17,-0.56),
	Vector3(0.46,-0.33,0.63), Vector3(-0.46,-0.26,0.10)]
const CONTACT_ANGLES := [Vector3(0.13,-0.02,0.17), Vector3(0.25,0.78,0.96),
	Vector3(0.82,0.06,0.12), Vector3(0.95,0.11,-0.33),
	Vector3(0.15,0.10,0.26), Vector3(-1.19,-0.13,-0.37)]
const BRACE_SCALES := [1.0, -0.78, 0.51, 1.26, -0.57, 0.25]
const IMPACT_SCALES := [1.0, -1.32, -0.72, 1.65, 0.95, -1.1]
const CAMERA_WIND := [Vector3(0,0,-0.055), Vector3(0,0.08,-0.095),
	Vector3(-0.085,0,0.04), Vector3(0.08,0,-0.045),
	Vector3(0,0.045,0.06), Vector3(-0.03,0,-0.018)]
const CAMERA_HIT := [Vector3(0.037,0,0.033), Vector3(0,0.11,-0.085),
	Vector3(0.115,0,0.018), Vector3(-0.125,0,-0.035),
	Vector3(0.052,-0.065,0.044), Vector3(0.075,0.015,0.012)]

static func hands(style: int, t: float) -> Dictionary:
	var take_hold := smoothstep(0.04, 0.20, t)
	var pull := smoothstep(0.20, 0.38, t)
	var cock := smoothstep(0.18, 0.45, t)
	var hit := smoothstep(0.41, 0.567, t)
	var carry := smoothstep(0.567, 0.70, t)
	var release := smoothstep(0.62, 0.83, t)
	var reset := smoothstep(0.76, 1.0, t)
	var l := LEFT_HOME.lerp(Vector3(-0.16,-0.175,-0.94), take_hold).lerp(Vector3(-0.27,-0.22,-0.77), pull)
	var lr := Vector3(-0.24 + 0.37 * pull, -0.22 + 0.24 * release, -0.63 + take_hold * 0.40)
	var finger := -0.20 + 1.03 * smoothstep(0.13, 0.25, t) * (1.0 - release)
	var r := RIGHT_HOME.lerp(LOAD[style], cock).lerp(CONTACT[style], hit).lerp(CARRY[style], carry)
	var rr := Vector3.ZERO.lerp(LOAD_ANGLES[style], cock).lerp(CONTACT_ANGLES[style], hit)
	if style == 4:
		var jab := preview_beat(style, t)
		l = l.lerp(Vector3(-0.06,-0.06,-1.13), jab)
		lr.z -= jab * 0.62
	elif style == 5:
		l = l.lerp(Vector3(-0.17,-0.15,-1.08), hit)
		lr = lr.lerp(Vector3(-1.28, 0.12, 0.37), hit)
		finger = lerpf(finger, -0.17, hit)
		release = reset
	elif style == 1:
		l.x -= pull * 0.09
	elif style == 3:
		l.y -= pull * 0.11
	return {"left": l.lerp(LEFT_HOME, release), "right": r.lerp(RIGHT_HOME, reset),
		"left_rotation": lr * (1.0 - release), "right_rotation": rr * (1.0 - reset), "finger_angle": finger}

static func preview_beat(style: int, t: float) -> float:
	return smoothstep(0.22, 0.32, t) * (1.0 - smoothstep(0.32, 0.43, t)) if style == 4 else 0.0

static func brace_scale(style: int) -> float:
	return BRACE_SCALES[style]

static func impact_scale(style: int) -> float:
	return IMPACT_SCALES[style]

static func camera_angle(style: int, brace: float, impact: float, beat: float) -> Vector3:
	return CAMERA_WIND[style] * brace + CAMERA_HIT[style] * impact + Vector3(0.016,-0.039,0.031) * beat
