extends RefCounted
## Original first-person game poses in camera space. Damage and motion clearance
## are intentionally owned by the combat controller, not the visual tracks.

const Extra := preload("res://scripts/finisher_additions.gd")
const NAMES := ["Drive Punch", "Slip Counter", "Boot Breaker", "Elbow Ram", "Stock Sweep", "Twin Palms"]
const BOOT := 2
const STEALTH := 6
const AERIAL := 7
const STOCK := 4
const HAMMER := 8
const CROSSCHECK := 9
const RAIL_SHOVE := 14
const NORMAL_STYLES := [0,1,2,3,4,5,HAMMER,CROSSCHECK,10,11,12,13,RAIL_SHOVE,15,16,17]
# Normal live rotation is now this game-only sidearm track. The original
# choreography stays available for its independent animation regression.
const SIDEARM_STYLES := [18,19,20,21,22,23,24,25,27,28,29,30]
const SIDEARM_NAMES := ["Dust Spark","Ivory Arc","Ghost Echo","High Noon","Low Lantern","Cross Ember","Turnabout","Last Light",
	"Spur Loop","Sundial","Signal Break","Dusk Rebound"]
const SIDEARM_PATH := [
	[Vector3(.10,-.03,.07),Vector3(-.18,.04,-.13),Vector3(-.26,.09,-.08),Vector3(.11,.21,-.23),Vector3(-.13,.08,-.04)],
	[Vector3(.16,.06,.13),Vector3(-.22,.09,-.19),Vector3(-.31,.07,-.06),Vector3(-.14,-.63,.51),Vector3(.24,-1.1,-.30)],
	[Vector3(-.08,-.12,.08),Vector3(-.29,-.05,-.15),Vector3(-.20,.06,-.02),Vector3(.27,.09,.31),Vector3(.10,-.06,.22)],
	[Vector3(.02,.17,.13),Vector3(-.11,.12,-.23),Vector3(-.04,.08,-.14),Vector3(-.26,.16,-.20),Vector3(-.16,-.04,.32)],
	[Vector3(.16,-.07,.08),Vector3(-.09,-.10,-.25),Vector3(-.15,-.05,-.15),Vector3(.18,-.32,-.49),Vector3(.20,.18,-.38)],
	[Vector3(-.12,.12,.08),Vector3(-.32,.03,-.20),Vector3(-.40,-.04,-.12),Vector3(-.18,.62,.38),Vector3(.13,-.41,.53)],
	[Vector3(.14,.02,.05),Vector3(-.08,.04,-.29),Vector3(-.27,.11,-.13),Vector3(.23,-.51,-.67),Vector3(-.24,-.89,.23)],
	[Vector3(.02,.07,.09),Vector3(-.23,-.005,-.32),Vector3(-.18,.09,-.11),Vector3(.10,.26,.25),Vector3(-.22,.12,-.16)],
]
const SIDEARM_PULSES := [18,20,21,25]
const EMPTY_SIDEARM := 26
# Four stylized broad prop flourishes. The prop stays in camera space;
# none aims at a target point or simulates another firing or contact event.
# Rows: windup position, sweep position, resolve position, and their rotations.
const ARCADE_START := 27
const ARCADE_PHASES := [Vector3(.20,.40,.74),Vector3(.27,.48,.69),Vector3(.31,.45,.79),Vector3(.18,.37,.72)]
const ARCADE_PATHS := [
	[Vector3(.15,-.12,.06),Vector3(.22,.11,-.06),Vector3(-.28,-.13,-.25),Vector3(-.13,.00,-.06),
		Vector3(-.13,-.55,-.92),Vector3(-.31,.23,.85),Vector3(.14,-.75,.31),Vector3(.19,-.36,-.27)],
	[Vector3(.10,.10,-.08),Vector3(-.15,.19,-.15),Vector3(-.19,.03,-.24),Vector3(.12,-.22,-.12),
		Vector3(-.42,.25,.49),Vector3(-.64,-.18,.70),Vector3(.14,-.80,-.32),Vector3(.37,.21,-.35)],
	[Vector3(-.05,-.25,-.02),Vector3(-.27,-.15,-.12),Vector3(.11,.015,-.23),Vector3(.23,-.065,-.05),
		Vector3(.42,.57,-.23),Vector3(.21,.83,-.84),Vector3(-.09,.73,.27),Vector3(.20,.26,.52)],
	[Vector3(.20,-.07,.10),Vector3(-.18,.14,-.06),Vector3(-.04,-.11,-.27),Vector3(-.24,.11,-.11),
		Vector3(.31,.51,.19),Vector3(-.09,-.50,-.71),Vector3(.34,-.85,.16),Vector3(-.28,-.39,.62)]
]
const ARCADE_TINTS := [Color("#8de9e4"),Color("#f6b966"),Color("#c2aefa"),Color("#f59e79")]
const ARCADE_BRACE := [-1.39,1.27,-1.22,1.44]
const ARCADE_IMPACT := [1.43,1.27,-1.61,-1.33]
const ARCADE_PITCH := [1.11,.81,.91,.73]
const ARCADE_FOCUS := [Vector2(-.032,.028),Vector2(.023,.024),Vector2(-.018,-.031),Vector2(.031,-.027)]
const PROP_HOME := Vector3(0,-.29,.14)
const PROP_HOME_ROT := Vector3(.22,.18,-.24)
const EMPTY_CLICK_BEATS := [.15,.24,.33]
const EMPTY_INSPECT_START := .38
const EMPTY_INSPECT_END := .50
static var _empty_click: AudioStreamWAV

# A short synthetic metallic tick, deliberately unlike the report cue.
static func empty_click() -> AudioStreamWAV:
	if _empty_click != null:
		return _empty_click
	const RATE := 24000
	var pcm := PackedByteArray()
	pcm.resize(2*int(.052*RATE))
	for i in pcm.size()/2:
		var t := float(i)/RATE
		var edge := minf(t*1500.0,1.0)*exp(-t*145.0)
		var body := .38*sin(TAU*1147.0*t)+.27*sin(TAU*1861.0*t)+.16*sin(TAU*3019.0*t)
		pcm.encode_s16(2*i,roundi(26000.0*edge*body))
	_empty_click = AudioStreamWAV.new()
	_empty_click.format = AudioStreamWAV.FORMAT_16_BITS
	_empty_click.mix_rate = RATE
	_empty_click.data = pcm
	return _empty_click

static func _empty_pose(t: float) -> Dictionary:
	var ready := smoothstep(.02,.12,t)
	var inspect := smoothstep(EMPTY_INSPECT_START,.42,t)*(1.0-smoothstep(.47,EMPTY_INSPECT_END,t))
	var contact := smoothstep(EMPTY_INSPECT_END,.567,t)*(1.0-smoothstep(.60,.73,t))
	var pulse := 0.0
	for beat: float in EMPTY_CLICK_BEATS:
		pulse += smoothstep(beat-.009,beat+.013,t)*(1.0-smoothstep(beat+.015,beat+.047,t))
	var release := smoothstep(.79,1.0,t)
	var pos := Vector3(0,-.29,.14).lerp(Vector3(-.12,.035,-.17),ready)
	pos = pos.lerp(Vector3(-.07,.17,-.055),inspect)
	pos = pos.lerp(Vector3(-.31,.03,-.29),contact)
	pos += Vector3(.015,.022,.026)*pulse
	var rot := Vector3(.22,.18,-.24).lerp(Vector3(.02,-.045,-.08),ready)
	rot = rot.lerp(Vector3(-.27,-.34,.48),inspect)
	rot = rot.lerp(Vector3(.13,-.88,-.40),contact)
	rot += Vector3(.12,.035,-.025)*pulse
	return {"pos":pos.lerp(Vector3(0,-.29,.14),release),
		"rot":rot.lerp(Vector3(.22,.18,-.24),release)}

static func uses_sidearm(style: int) -> bool:
	return style == EMPTY_SIDEARM or style in SIDEARM_STYLES

static func sidearm_pulse(style: int) -> bool:
	return style in SIDEARM_PULSES

static func _arcade(style: int) -> bool:
	return style>=ARCADE_START and style<ARCADE_START+ARCADE_PATHS.size()

static func _through_velocity(a: Vector3,b: Vector3) -> Vector3:
	var v := Vector3.ZERO
	for k in 3:
		if a[k]*b[k]>.000001:
			v[k]=2.0*a[k]*b[k]/(a[k]+b[k])
	return v

static func _flow_pose(points: Array[Vector3],times: Array[float],t:float) -> Vector3:
	if t<=times[0] or t>=1.0:
		return points[0]
	for i in times.size()-1:
		if t>times[i+1]:
			continue
		var d := times[i+1]-times[i]
		var v := (points[i+1]-points[i])/d
		var in_v := _through_velocity((points[i]-points[i-1])/(times[i]-times[i-1]),v) if i>0 else Vector3.ZERO
		var out_v := _through_velocity(v,(points[i+2]-points[i+1])/(times[i+2]-times[i+1])) if i<times.size()-2 else Vector3.ZERO
		var u := (t-times[i])/d
		return points[i].lerp(points[i+1],u*u*(3.0-2.0*u))+d*u*(1.0-u)*(in_v*(1.0-u)-out_v*u)
	return points[0]

static func _flourish(path: Array,first: int,home: Vector3,beats: Vector3,t:float) -> Vector3:
	return _flow_pose([home,path[first],path[first+1],path[first+2],path[first+3],home],
		[.018,beats.x,beats.y,.567,beats.z,1.0],t)

static func _sidearm_index(style: int) -> int:
	return style-SIDEARM_STYLES[0]

const LEFT_HOME := Vector3(-0.48, -0.62, -0.44)
const RIGHT_HOME := Vector3(0.51, -0.62, -0.41)
const BOOT_HOME := Vector3(0.44, -0.85, -0.38)
const WIND := [Vector3(0.01, 0.00, -0.046), Vector3(-0.018, 0.047, 0.102),
	Vector3(-0.125, 0.012, -0.05), Vector3(0.034, -0.055, -0.081),
	Vector3(0.009, -0.055, 0.051), Vector3(-0.016, 0.006, -0.011), Vector3(0.03,-0.03,-0.08), Vector3(-0.12,0.00,0.015),Vector3(-0.10,0.015,0.04),Vector3(0.016,0.12,0.10)]
const IMPACT := [Vector3(0.036, 0.00, 0.034), Vector3(0.023, -0.11, -0.073),
	Vector3(0.105, -0.007, 0.023), Vector3(-0.065, 0.085, 0.027),
	Vector3(-0.032, 0.128, -0.068), Vector3(0.090, -0.013, 0.005), Vector3(-0.06,0.06,-0.08), Vector3(0.16,-0.02,0.13),Vector3(0.19,-0.03,0.02),Vector3(-0.03,-0.17,-0.11)]
const LEAN := [Vector3(-0.033, -0.055, 0), Vector3(-0.102, -0.060, 0.015),
	Vector3(-0.037, -0.012, 0.057), Vector3(0.059, -0.056, -0.010),
	Vector3(0.082, -0.081, 0.008), Vector3(0.0, -0.032, 0.025), Vector3(-0.08,-0.04,-0.04), Vector3(0.0,0.05,-0.015),Vector3(-0.02,0.02,0.05),Vector3(-0.11,-0.02,0.02)]
const KICK := [Vector3(0.0, 0.026, 0.045), Vector3(0.070, 0.025, -0.016),
	Vector3(0.02, 0.08, 0.095), Vector3(-0.07, 0.020, 0.032),
	Vector3(-0.074, 0.01, 0.036), Vector3(0, 0.041, 0.075), Vector3(0.02,-0.02,-0.05), Vector3(0.0,-0.16,0.12),Vector3(0.0,-0.07,0.10),Vector3(0.11,0.035,0.06)]
const BRACE_SCALES := [1.0, -0.92, 0.70, 1.21, -0.68, 0.42, 0.45, 0.72, 1.17, -1.42]
const IMPACT_SCALES := [1.0, -1.4, 1.62, 1.22, -1.78, 1.92, -0.86, 2.20, 2.13, -1.65]
const RELEASE_START := [0.73, 0.76, 0.72, 0.70, 0.76, 0.81, 0.82, 0.76, 0.83, 0.77]

static func uses_weapon(style: int) -> bool:
	return style in [STOCK,RAIL_SHOVE] or uses_sidearm(style)

static func _track(start: Vector3, prep: Vector3, strike: Vector3, through: Vector3, t: float, gather: Vector2, release: float) -> Vector3:
	return start.lerp(prep, smoothstep(gather.x, gather.y, t)).lerp(strike, smoothstep(gather.y, 0.567, t)).lerp(through, smoothstep(0.567, 0.71, t)).lerp(start, smoothstep(release, 1.0, t))

static func hands(style: int, t: float) -> Dictionary:
	var l := LEFT_HOME
	var r := RIGHT_HOME
	var lr := Vector3.ZERO
	var rr := Vector3.ZERO
	var finger := -0.18
	var left_visible := true
	var right_visible := true
	var boot := BOOT_HOME
	var boot_rotation := Vector3.ZERO
	var weapon_pos := Vector3.ZERO
	var weapon_rot := Vector3.ZERO
	if style == EMPTY_SIDEARM:
		var pose := _empty_pose(t)
		return {"left":l,"right":r,"left_rotation":lr,"right_rotation":rr,
			"finger_angle":finger,"left_visible":false,"right_visible":false,
			"right_palm":false,"boot":boot,"boot_rotation":boot_rotation,
			"weapon_pos":pose.pos,"weapon_rot":pose.rot}
	if _arcade(style):
		var index := style-ARCADE_START
		var path: Array = ARCADE_PATHS[index]
		var beats: Vector3 = ARCADE_PHASES[index]
		return {"left":l,"right":r,"left_rotation":lr,"right_rotation":rr,
			"finger_angle":finger,"left_visible":false,"right_visible":false,
			"right_palm":false,"boot":boot,"boot_rotation":boot_rotation,
			"weapon_pos":_flourish(path,0,PROP_HOME,beats,t),"weapon_rot":_flourish(path,4,PROP_HOME_ROT,beats,t)}
	if uses_sidearm(style):
		var index := _sidearm_index(style)
		var path: Array = SIDEARM_PATH[index]
		var gather := Vector2(.07+float(index%3)*.03,.33+float(index%3)*.025)
		var settle := .78+float(index%3)*.023
		var times: Array[float] = [gather.x*.35,gather.y,.567,settle,1.0]
		weapon_pos = _flow_pose([PROP_HOME,PROP_HOME.lerp(path[0],.85),path[1],path[2],PROP_HOME],times,t)
		weapon_rot = _flow_pose([PROP_HOME_ROT,PROP_HOME_ROT.lerp(path[3],.81),PROP_HOME_ROT.lerp(path[4],.87),
			PROP_HOME_ROT.lerp((path[4] as Vector3)*.58,.76),PROP_HOME_ROT],times,t)
		return {"left":l,"right":r,"left_rotation":lr,"right_rotation":rr,
			"finger_angle":finger,"left_visible":false,"right_visible":false,
			"right_palm":false,"boot":boot,"boot_rotation":boot_rotation,
			"weapon_pos":weapon_pos,"weapon_rot":weapon_rot}
	if style >= 10:
		var new_style := style-10
		var shove := new_style == 4
		l += Extra.track(new_style,0,t)
		r += Extra.track(new_style,1,t) if not shove else Vector3.ZERO
		lr = Extra.track(new_style,2,t)
		rr = Extra.track(new_style,3,t) if not shove else Vector3.ZERO
		return {"left":l,"right":r,"left_rotation":lr,"right_rotation":rr,
			"finger_angle":finger,"left_visible":not shove,"right_visible":not shove,
			"right_palm":false,"boot":boot,"boot_rotation":boot_rotation,
			"weapon_pos":Extra.track(new_style,1,t) if shove else Vector3.ZERO,
			"weapon_rot":Extra.track(new_style,3,t) if shove else Vector3.ZERO}
	var release: float = RELEASE_START[style]
	match style:
		0: # The only actual grab. Establish, pull, and drive.
			l = LEFT_HOME.lerp(Vector3(-0.16, -0.175, -0.94), smoothstep(0.04, 0.20, t))
			l = l.lerp(Vector3(-0.27, -0.22, -0.77), smoothstep(0.20, 0.38, t))
			l = l.lerp(LEFT_HOME, smoothstep(0.62, 0.83, t))
			lr = Vector3(-0.15, -0.22, -0.35) * smoothstep(0.04, 0.20, t) * (1.0 - smoothstep(0.62, 0.86, t))
			finger += 1.05 * smoothstep(0.13, 0.25, t) * (1.0 - smoothstep(0.62, 0.83, t))
			r = _track(RIGHT_HOME, Vector3(0.37,-0.17,-0.40), Vector3(0.04,-0.09,-1.01), Vector3(-0.10,-0.16,-1.06), t, Vector2(0.18, 0.45), release)
			rr = _track(Vector3.ZERO, Vector3(0.61,-0.31,0.74), Vector3(0.13,-0.02,0.17), Vector3(-0.21,0.14,0.21), t, Vector2(0.18, 0.45), release)
		1: # Guard high; slip the target, then sweep across from outside frame.
			l = _track(LEFT_HOME, Vector3(-0.35,0.22,-0.49), Vector3(-0.65,0.12,-0.62), Vector3(-0.59,-0.20,-0.54), t, Vector2(0.04, 0.30), release)
			lr = _track(Vector3.ZERO, Vector3(-0.68,-0.15,-0.98), Vector3(-0.60,-0.29,-1.14), Vector3(-0.35,0.11,-0.40), t, Vector2(0.04, 0.30), release)
			r = _track(RIGHT_HOME, Vector3(0.88,0.02,-0.59), Vector3(-0.28,0.11,-0.83), Vector3(-0.57,-0.02,-0.74), t, Vector2(0.12, 0.41), release)
			rr = _track(Vector3.ZERO, Vector3(0.16,-1.05,0.83), Vector3(0.15,1.20,1.12), Vector3(0.20,1.54,0.80), t, Vector2(0.12, 0.41), release)
		2: # Separate boot mesh rises from below frame; neither hand strikes.
			r = _track(RIGHT_HOME, Vector3(0.64,-0.29,-0.42), Vector3(0.54,-0.43,-0.55), Vector3(0.61,-0.54,-0.40), t, Vector2(0.09, 0.39), release)
			l = _track(LEFT_HOME, Vector3(-0.56,-0.23,-0.46), Vector3(-0.57,-0.53,-0.55), Vector3(-0.66,-0.58,-0.39), t, Vector2(0.09, 0.39), release)
			boot = _track(BOOT_HOME, Vector3(0.32,-0.32,-0.51), Vector3(0.03,-0.26,-1.06), Vector3(0.12,-0.40,-1.14), t, Vector2(0.19, 0.43), release)
			boot_rotation = _track(Vector3.ZERO, Vector3(0.35,-0.08,0.34), Vector3(0.61,-0.07,0.13), Vector3(0.35,-0.07,0.25), t, Vector2(0.19, 0.43), release)
		3: # Turn the forearm sideways; the armored elbow leads.
			l = _track(LEFT_HOME, Vector3(-0.54,-0.35,-0.43), Vector3(-0.42,-0.55,-0.45), Vector3(-0.48,-0.52,-0.41), t, Vector2(0.10, 0.43), release)
			r = _track(RIGHT_HOME, Vector3(0.29,0.30,-0.42), Vector3(-0.13,-0.19,-0.69), Vector3(-0.24,-0.27,-0.84), t, Vector2(0.06, 0.42), release)
			rr = _track(Vector3.ZERO, Vector3(-0.78,-0.28,-1.26), Vector3(0.11,2.23,-0.73), Vector3(0.28,2.48,-1.01), t, Vector2(0.06, 0.42), release)
		4: # The equipped in-game model sweeps back-end first; no separate fist.
			left_visible = false
			right_visible = false
			weapon_pos = _track(Vector3.ZERO, Vector3(0.26,-0.02,0.05), Vector3(-0.16,0.11,-0.32), Vector3(-0.35,0.07,-0.14), t, Vector2(0.07, 0.39), release)
			weapon_rot = _track(Vector3.ZERO, Vector3(0.22,-0.72,0.57), Vector3(-0.16,-1.96,-0.55), Vector3(0.12,-2.19,-0.64), t, Vector2(0.07, 0.39), release)
		5: # Open palms strike together: no curl, pull, or closed fist.
			l = _track(LEFT_HOME, Vector3(-0.26,-0.22,-0.42), Vector3(-0.20,-0.13,-1.05), Vector3(-0.26,-0.17,-1.14), t, Vector2(0.10, 0.42), release)
			r = _track(RIGHT_HOME, Vector3(0.28,-0.22,-0.42), Vector3(0.20,-0.13,-1.05), Vector3(0.26,-0.17,-1.14), t, Vector2(0.10, 0.42), release)
			lr = _track(Vector3.ZERO, Vector3(-1.03,0.15,0.12), Vector3(-1.32,0.10,0.29), Vector3(-1.24,0.10,0.24), t, Vector2(0.10, 0.42), release)
			rr = _track(Vector3.ZERO, Vector3(-1.03,-0.15,-0.12), Vector3(-1.32,-0.10,-0.29), Vector3(-1.24,-0.10,-0.24), t, Vector2(0.10, 0.42), release)
		STEALTH: # Rear restraint: one hand braces, the other pulls across instead of punching.
			l = _track(LEFT_HOME,Vector3(-0.25,-0.12,-0.73),Vector3(-0.07,-0.12,-1.04),Vector3(-0.30,-0.28,-0.77),t,Vector2(0.06,0.31),release)
			lr = _track(Vector3.ZERO,Vector3(-0.30,0.25,-0.51),Vector3(-0.85,0.31,-0.37),Vector3(-0.52,0.46,-0.52),t,Vector2(0.06,0.31),release)
			r = _track(RIGHT_HOME,Vector3(0.52,-0.05,-0.58),Vector3(-0.15,-0.04,-0.98),Vector3(-0.29,-0.20,-0.68),t,Vector2(0.14,0.43),release)
			rr = _track(Vector3.ZERO,Vector3(-1.09,-0.33,0.64),Vector3(-1.47,0.74,0.83),Vector3(-1.19,0.98,0.43),t,Vector2(0.14,0.43),release)
			finger += 0.91 * smoothstep(0.19,0.44,t) * (1.0-smoothstep(0.68,0.84,t))
		AERIAL: # Hands extend wide to catch the fall, then an armored boot plants down.
			l = _track(LEFT_HOME,Vector3(-0.65,0.12,-0.66),Vector3(-0.31,-0.43,-0.78),Vector3(-0.25,-0.54,-0.56),t,Vector2(0.02,0.34),release)
			r = _track(RIGHT_HOME,Vector3(0.64,0.10,-0.64),Vector3(0.31,-0.41,-0.75),Vector3(0.25,-0.55,-0.53),t,Vector2(0.02,0.34),release)
			lr = _track(Vector3.ZERO,Vector3(-0.9,0.35,-0.3),Vector3(-1.30,0.32,-0.14),Vector3(-0.8,0.17,-0.4),t,Vector2(0.02,0.34),release)
			rr = _track(Vector3.ZERO,Vector3(-0.9,-0.35,0.3),Vector3(-1.30,-0.32,0.14),Vector3(-0.8,-0.17,0.4),t,Vector2(0.02,0.34),release)
			boot = _track(BOOT_HOME,Vector3(0.36,-0.17,-0.49),Vector3(0.07,-0.62,-1.05),Vector3(0.21,-0.78,-0.83),t,Vector2(0.14,0.43),release)
			boot_rotation = _track(Vector3.ZERO,Vector3(1.25,-0.11,-0.18),Vector3(-0.32,-0.06,0.04),Vector3(-0.39,-0.04,0.10),t,Vector2(0.14,0.43),release)
		HAMMER: # Wind up far overhead, then arc down into a vertical strike.
			l = _track(LEFT_HOME,Vector3(-0.29,0.13,-0.71),Vector3(-0.51,0.18,-0.73),Vector3(-0.57,-0.23,-0.68),t,Vector2(0.07,0.41),release)
			lr = _track(Vector3.ZERO,Vector3(0.42,-0.2,-0.21),Vector3(-0.27,-0.23,-0.81),Vector3(-0.51,-0.12,-0.34),t,Vector2(0.07,0.41),release)
			r = _track(RIGHT_HOME,Vector3(0.30,0.58,-0.42),Vector3(0.22,0.09,-1.07),Vector3(0.19,-0.41,-0.99),t,Vector2(0.12,0.43),release)
			rr = _track(Vector3.ZERO,Vector3(-1.08,0.32,-0.17),Vector3(1.43,-0.29,-0.31),Vector3(1.90,-0.35,-0.49),t,Vector2(0.12,0.43),release)
		CROSSCHECK: # Left arm checks the target; right arm sweeps out from a crossed guard.
			l = _track(LEFT_HOME,Vector3(0.14,0.17,-0.58),Vector3(0.19,0.04,-0.91),Vector3(0.37,-0.26,-0.72),t,Vector2(0.07,0.40),release)
			lr = _track(Vector3.ZERO,Vector3(0.22,0.34,1.02),Vector3(-0.70,0.51,1.32),Vector3(-0.17,0.71,0.63),t,Vector2(0.07,0.40),release)
			r = _track(RIGHT_HOME,Vector3(-0.25,-0.23,-0.48),Vector3(0.63,-0.06,-0.90),Vector3(0.81,-0.16,-0.70),t,Vector2(0.10,0.44),release)
			rr = _track(Vector3.ZERO,Vector3(0.38,0.54,-0.94),Vector3(-0.38,-1.61,-0.85),Vector3(-0.12,-2.02,-0.63),t,Vector2(0.10,0.44),release)
	return {"left": l, "right": r, "left_rotation": lr, "right_rotation": rr,
		"finger_angle": finger, "left_visible": left_visible, "right_visible": right_visible,
		"right_palm": style in [5,STEALTH,AERIAL], "boot": boot, "boot_rotation": boot_rotation,
		"weapon_pos": weapon_pos, "weapon_rot": weapon_rot}

static func preview_beat(style: int, t: float) -> float:
	# The counter's initial slip draws a small reaction, not an extra hit.
	return smoothstep(0.17, 0.30, t) * (1.0 - smoothstep(0.31, 0.45, t)) if style == 1 else 0.0

static func brace_scale(style: int) -> float:
	if _arcade(style):
		return ARCADE_BRACE[style-ARCADE_START]
	if style == EMPTY_SIDEARM:
		return 1.0
	if uses_sidearm(style):
		return [1.05,-1.15,1.15,.92,-.95,1.2,-1.24,.90][_sidearm_index(style)]
	return BRACE_SCALES[style] if style<10 else [1.03,-0.67,0.70,1.49,-0.34,-1.20,1.32,0.22][style-10]

static func impact_scale(style: int) -> float:
	if _arcade(style):
		return ARCADE_IMPACT[style-ARCADE_START]
	if style == EMPTY_SIDEARM:
		return 1.55
	if uses_sidearm(style):
		return [1.34,-1.12,1.05,1.42,-1.47,1.23,-1.6,1.55][_sidearm_index(style)]
	return IMPACT_SCALES[style] if style<10 else [-1.1,1.5,-1.8,2.6,2.0,-2.2,1.8,-1.5][style-10]

static func camera_angle(style: int, brace: float, impact: float, beat: float) -> Vector3:
	if _arcade(style):
		var focus: Vector2 = ARCADE_FOCUS[style-ARCADE_START]
		return Vector3(.025,focus.x,focus.y)*brace+Vector3(.048,-focus.x,focus.y*.50)*impact
	if style == EMPTY_SIDEARM:
		return Vector3(.025,-.035,.015)*brace+Vector3(.073,.055,.068)*impact
	if uses_sidearm(style):
		var rotation: Vector3 = SIDEARM_PATH[_sidearm_index(style)][4]
		return rotation*.065*brace+Vector3(.085,-rotation.y*.085,rotation.z*.08)*impact
	if style>=10:
		return (Extra.CAMERA[style-10][2] as Vector3)*(impact-brace*0.27)
	return WIND[style] * brace + IMPACT[style] * impact + Vector3(0.016,-0.039,0.031) * beat

static func camera_offset(style: int, brace: float, impact: float) -> Vector3:
	if _arcade(style):
		var focus: Vector2 = ARCADE_FOCUS[style-ARCADE_START]
		return Vector3(focus.x,.010,.008)*brace+Vector3(-focus.x*.80,focus.y*.40,.035)*impact
	if style == EMPTY_SIDEARM:
		return Vector3(-.018,-.009,.02)*brace+Vector3(.05,.018,.047)*impact
	if uses_sidearm(style):
		var stage: Vector3 = SIDEARM_PATH[_sidearm_index(style)][0]
		return stage*.26*brace+Vector3(-stage.x*.31,.022,.057)*impact
	if style>=10:
		return (Extra.CAMERA[style-10][0] as Vector3)*brace+(Extra.CAMERA[style-10][1] as Vector3)*impact
	return LEAN[style] * brace + KICK[style] * impact

static func shutdown_start(style: int) -> float:
	if _arcade(style):
		return (ARCADE_PHASES[style-ARCADE_START] as Vector3).z
	if style == EMPTY_SIDEARM:
		return .80
	if uses_sidearm(style):
		return .77+float(_sidearm_index(style)%3)*.037
	if style>=10:
		return [0.79,0.85,0.83,0.75,0.82,0.89,0.79,0.85][style-10]
	return [0.91, 0.93, 0.78, 0.82, 0.87, 0.80, 0.79, 0.75, 0.79, 0.84][style]

static func impact_pitch(style: int) -> float:
	if _arcade(style):
		return ARCADE_PITCH[style-ARCADE_START]
	if style == EMPTY_SIDEARM:
		return .90
	if uses_sidearm(style):
		return [.96,.83,1.05,.91,.75,1.07,.86,.98][_sidearm_index(style)]
	return [0.82,1.01,0.62,0.74,1.12,0.69,0.80,0.80,0.64,1.04,
		0.87,0.73,0.99,0.61,1.11,0.90,0.76,1.03][style]

static func impact_tint(style: int) -> Color:
	if _arcade(style):
		return ARCADE_TINTS[style-ARCADE_START]
	if style == EMPTY_SIDEARM:
		return Color("#b7d5e6")
	if uses_sidearm(style):
		return Color("#ffd8a0") if sidearm_pulse(style) else Color("#b7d5e6")
	return [Color("#9fffd2"),Color("#c9f5ff"),Color("#ed9864"),Color("#ffb771"),
		Color("#9ad9ff"),Color("#b4f5bc"),Color.WHITE,Color.WHITE,Color("#ffcc90"),Color("#cee2ff"),
		Color("#ffcfaa"),Color("#b6d9f8"),Color("#cfffa4"),Color("#ff9c73"),
		Color("#8ed4e8"),Color("#f1c0ff"),Color("#b2e4c6"),Color("#f8d990")][style]
