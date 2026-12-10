extends "res://scripts/enemy.gd"
## Fictional elemental bosses. A maximum of five world-space telegraphs per volley.
const CommandArena = preload("res://scripts/commander_arena.gd")
const AvatarMotion = preload("res://scripts/player.gd")
const PROFILES := [
	["VELVET SPARK","Shard Repeater / Raking Volley",Color("#ff985d"),1660.0,2.03,0.95],
	["THE CIRCUIT SCULPTOR","Seismic Mortar / Fault Bloom",Color("#ffd061"),2090.0,2.25,1.85],
	["EBONY KEY","Phase Lance / Crossfire",Color("#c8a5ff"),1610.0,1.94,1.65],
	["THE DRIFTING SPUR","Ion Cleaver / Impact Rush",Color("#66f0d1"),2010.0,2.23,1.85],
	["THE LONG WAKE","Tidal Emitter / Double Surge",Color("#7bcdff"),1850.0,2.11,1.85],
	["PRISM FURNACE","Furnace Spitter / Aegis Ward",Color("#ff6576"),2320.0,2.45,1.65],
	["GHOSTLIGHT JUSTICAR","Twin Foci / Flanking Shards",Color("#d3ffe0"),1830.0,2.10,1.55],
	["THE PAPER VOLCANO","Magma Array / Stepping Traps",Color("#ffa159"),2070.0,2.27,2.05],
	["THE GLASS CRESCENT","Coronal Spinner / Blood Moon",Color("#fcbcfd"),1940.0,2.17,1.5],
	["THE CRIMSON METRONOME","Drain Harp / Siphon Seal",Color("#ff819a"),1850.0,2.10,1.75],
	["LAST HORIZON","Rift Needle / Slipstep",Color("#9ef1fe"),2220.0,2.33,1.6],
]
# Original machine personas. These are broad performance / visual references,
# not likenesses, voices, dialogue, choreography or licensed music.
const PHRASES := [
	["SIDE-STEP THE BEAT", .90, 1.45],
	["CLEAR THE BLOOM", 1.30, 1.60],
	["CUT BETWEEN PHRASES", .75, 1.55],
	["CROSS THE DASH PATH", 1.20, 1.70],
	["STAND IN THE CALM CENTER", .96, 1.40],
	["MOVE OUT OF THE FURNACE", 1.14, 1.55],
	["BREAK ACROSS THE SWEEP", .99, 1.60],
	["REVERSE THE TRAP ORDER", .88, 1.40],
	["EXIT THE FAN", .72, 1.32],
	["BREAK THE SIPHON LINE", 1.05, 1.53],
	["MOVE OFF THE ARRIVAL MARK", .94, 1.60],
]
const MIRROR_PERIOD := 4
const MIRROR_WINDOW := 1.20
const MIRROR_WARN := .96
# Precision multiplier and plating multiplier during the signature phrase.
const COUNTER_TUNING := [
	[1.42,.87],[1.61,.75],[1.36,.91],[1.50,.82],[1.31,.93],
	[1.55,.87],[1.00,1.0],[1.28,.91],[1.37,.92],[1.48,.86],[1.33,.92],
]

# Individually authored crown/mantle proportions: count, radial spread,
# crown height, mantle spread, length, sweep. Cosmetic only.
const SILHOUETTES := [
	[5,.21,.35,.14,.39,.42],
	[3,.28,.20,.20,.46,.22],
	[2,.16,.48,.12,.57,.64],
	[4,.26,.31,.24,.39,.82],
	[6,.23,.29,.19,.61,.53],
	[3,.29,.25,.27,.45,.16],
	[2,.18,.39,.11,.55,.60],
	[7,.24,.36,.20,.38,.38],
	[8,.29,.31,.16,.46,.78],
	[9,.22,.27,.12,.62,.31],
	[1,.0,.57,.25,.51,.94],
]
const GHOSTLIGHT_PROFILE := 6
const GHOSTLIGHT_WARD_WINDOW := 1.05
const GHOSTLIGHT_CLOSE_PRESSURE := 8.0
const GHOSTLIGHT_CLOSE_WARD_FACTOR := .30
const GHOSTLIGHT_COUNTER_WINDUP := .30
const GHOSTLIGHT_COUNTER_WARD_EXTENSION := .46
const WARD_DAMAGE_FACTOR := 0.38
const ARENA_ARMOR_SCALE := 1.48
const ARENA_BREAK_RECOVERY := 1.92
const ARENA_BREAK_DAMAGE_FIRST := 45.0
const ARENA_BREAK_DAMAGE_FINAL := 58.0
const ARENA_WAVE_LIMIT := 5
const ARENA_VOLLEYS_REQUIRED := 2
const ARENA_EXPOSURE := 2.8
const ARENA_INTERCEPT_TIME := .91
const ARENA_ORBIT_BAND_WIDTH := 1.70
const ARENA_ORBIT_BAND_WARNING := 1.02
const ARENA_ORBIT_SIMILAR_DISTANCE := 1.10
const ARENA_INTERCEPT_MIN_SPEED := 3.2
const ARENA_LOCKED_MULTIPLIER := .30
const ARENA_ARMOR_FLOORS := [.76,.39,.09]
var is_commander := true
var commander_title := "VELVET SPARK"
var commander_ability := "Shard Repeater / Raking Volley"
var commander_color := Color("#ff985d")
var commander_telegraph := ""
var _profile := 0
var _boss_size := 2.0
var _boss_hud_hold := 0.0
var _sequence := 0
var _authored_volley := false
var _counter_left := 0.0
var _mirror_left := 0.0
var _blink_arrived := false
var _core: Node3D
var _core_mat: StandardMaterial3D
var _ward := 0.0
var _ghostlight_ward_used := false
var _ghostlight_close_impacts := 0
var _ward_visual: MeshInstance3D
var _ghostlight_shield: Node3D
var _summit_astrolabe_dial: Node3D
var _ghostlight_leaves: Array[Node3D] = []
var _ghostlight_open := 0.0
var _events: Array[Dictionary] = []
var _pattern_gap := 0.0
var _impact_field: Node3D
var _impact_left := 0.0
const PATTERN_GAP := .27
const IMPACT_LIFETIME := .22
var _glow: StandardMaterial3D
var _duel_target_locked := false
var _arena_floor := INF
var _arena_stage := 0
var _arena_recovery := 0.0
var _arena_exposed := 0.0
var _arena_volley_wait := .90
var _arena_volleys := 0
var _arena_volley_in_flight := false
var _arena_driving_volley := false
var _arena_center := Vector3.INF
var _arena_room: CommandArena
var _arena_last_feet := Vector3.INF
var _arena_drift := Vector3.ZERO
var _arena_prev_motion := Vector3.ZERO
const ARENA_LIFT_HEIGHT := 9.0
const ARENA_LIFT_RADIUS := 4.6
const ARENA_LIFT_WARNING := 1.40
const ARENA_LIFT_LANDING_HORIZON := .7
const ARENA_LIFT_LANDING_MAX_SHIFT := 5.5
const ARENA_JUMP_HISTORY := 3.4
var _arena_recent_launches: Array[float] = []
var _arena_previous_vertical_speed := 0.0
var _arena_turn_rate := 0.0
var _arena_orbit_range := INF
var _arena_orbit_repeat := 0

func set_arena_combat(deck_y: float,center := Vector3.INF,room: CommandArena=null) -> void:
	_arena_room = room
	_arena_floor = deck_y
	_arena_center = center
	max_health *= ARENA_ARMOR_SCALE
	health = max_health
	attack_range = 72.0
	pursuit_speed = 9.5


func configure_commander(profile: int) -> void:
	_profile = clampi(profile,0,PROFILES.size()-1)
	var data: Array = PROFILES[_profile]
	commander_title = data[0]
	commander_ability = data[1]
	commander_color = data[2]
	max_health = float(data[3]) * (1.0 if _profile==GHOSTLIGHT_PROFILE else 1.22)
	_boss_size = data[4]
	attack_repeat_delay = _attack_interval()
	attack_damage = 16.0
	attack_range = 55.0
	notice_radius = 124.0
	pursuit_speed = 6.8
	spawn_delay = 0.85
	exterior_creature = true
	fortress_crowd = false
	arena_min_z = -INF
	arena_max_z = INF

func _attack_interval() -> float:
	return float(PROFILES[_profile][5]) * (1.0 if _profile==GHOSTLIGHT_PROFILE else .83)

func _ready() -> void:
	super._ready()
	_visual_root.scale = Vector3.ONE*_boss_size
	var shapes: Array[CollisionShape3D] = [collision,_head_collision]
	shapes.append_array(_arm_collisions)
	for piece: CollisionShape3D in shapes:
		var body := piece.shape as CapsuleShape3D
		body.height *= _boss_size
		body.radius *= _boss_size
	collision.position.y *= _boss_size
	_update_collision_pose()
	_glow = _mat(commander_color,1.7,0.0)
	var mantle := _mat(Color("#201f2b").lerp(commander_color,0.14),0.15,0.28)
	if _profile not in [0,1,2,3,4,5,7,8,9,10,GHOSTLIGHT_PROFILE]:
		var silhouette: Array = SILHOUETTES[_profile]
		var crown_count: int = silhouette[0]
		var crown_radius: float = silhouette[1]
		var crown_height: float = silhouette[2]
		var wing_width: float = silhouette[3]
		var wing_length: float = silhouette[4]
		var sweep: float = silhouette[5]
		var crest := _pivot(_head,"CommanderCrown",Vector3.ZERO)
		crest.set_meta(&"silhouette_profile",_profile)
		for bit in crown_count:
			var angle := TAU*float(bit)/float(crown_count)
			var axis := Vector3(cos(angle),0,sin(angle))
			var point := axis*crown_radius+Vector3.UP*(.21+crown_height*.32)
			var spike := Vector3(.075+.009*(_profile%3),crown_height*(.74+.15*(bit%3)),.11+.02*(_profile%2))
			_fracture(crest,spike,point,mantle,Vector3(.13+sweep*.24,angle,sweep*.25),_profile*31+bit)
			_box(crest,Vector3(.025,crown_height*.25,.025),point+Vector3.UP*crown_height*.43,_glow)
		for side: float in [-1.0,1.0]:
			var wing := _pivot(_finisher_torso,"CommanderMantle",Vector3(side*.31,.40,.15))
			var layers := 2 if _profile in [2,6,10] else (4 if _profile in [4,8,9] else 3)
			for j in layers:
				var t := float(j)/float(maxi(1,layers-1))
				var center := Vector3(side*wing_width*t,.12+.23*t,.07+sweep*.18*t)
				var size := Vector3(wing_width*(1.1-.31*t),wing_length*(1.0-.28*t),.075+.025*(_profile%3))
				_fracture(wing,size,center,mantle,Vector3(.14+sweep*.45,side*.25,side*(.17+sweep*.69+.16*t)),_profile*31+j)
				_box(wing,Vector3(.025,wing_length*.30,.025),center+Vector3(0,.035,.05),_glow)
			_batch_details(wing)
		_batch_details(crest)
	var mount := _pivot(cannon,"CommanderProjector",Vector3(0.0,0.08,-0.06))
	for j in range(1+_profile%4):
		var spoke := float(j)*TAU/float(1+_profile%4)
		_cylinder(mount,.035+.009*(_profile%3),.24+.053*(_profile%4),Vector3(cos(spoke)*.105,sin(spoke)*.105,-.14),mantle,Vector3(PI*.5,0,0))
		_box(mount,Vector3(.04,.06,.026),Vector3(cos(spoke)*.105,sin(spoke)*.105,-.31),_glow)
	_build_persona_emblem()
	_ward_visual = _make_ring(self,0.14,0.24,commander_color)
	_ward_visual.position = Vector3.UP*(_boss_size*0.95)
	_ward_visual.scale = Vector3(6,5,6)
	_ward_visual.hide()
	_core = _pivot(_head,"CommanderOpenCore",Vector3(0,.13,-.235))
	_core_mat = _mat(Color("#ffecb3"),2.0,0.28)
	_box(_core,Vector3(.24,.22,.08),Vector3.ZERO,mantle)
	for j in 3:
		_box(_core,Vector3(.03,.13,.09),Vector3((j-1)*.065,0,-.05),_core_mat)
	_core.hide()
	if _is_ghostlight_relay():
		_build_ghostlight_justicar_shell()
		_build_ghostlight_protection()
	elif _profile==GHOSTLIGHT_PROFILE:
		_build_ghostlight_observatory_shell()
	elif _profile in [0,1,2,3,4,5,7,8,9,10]:
		_build_summit_persona_shell()

# The rooftop Justicar reads as a walking observatory: one open back ring,
# an inset horizontal mask and broad ceramic housings. Keep the relay
# guard's paired shoulder wheels and all gameplay/collision separate.
func _build_ghostlight_observatory_shell() -> void:
	var enamel := _mat(Color("#d3e6cb"),.10,.22)
	enamel.roughness = .55
	var frame := _mat(Color("#233544"),.04,.43)
	var seam := _mat(Color("#b58c56"),.06,.45)
	var fen := _mat(Color("#9aeab8"),.82,.10)
	var mask := _pivot(_head,"SummitObservatoryMask",Vector3.ZERO)
	for piece: Node3D in _head.get_children():
		if piece!=mask and piece!=_core and piece is MeshInstance3D:
			piece.hide()
	_loft(mask,"IvoryObservatory",Vector3.ZERO,[
		Vector4(-.04,.085,.072,.01),Vector4(.025,.145,.094,.005),
		Vector4(.114,.202,.144,.026),Vector4(.194,.222,.132,.021),
		Vector4(.230,.142,.091,.046)],enamel,8,1)
	_shell(mask,Vector3(.326,.065,.046),Vector3(0,.146,-.117),frame,.014)
	_shell(mask,Vector3(.257,.018,.027),Vector3(0,.146,-.144),fen,.006)
	_shell(mask,Vector3(.088,.044,.062),Vector3(0,.045,-.105),seam,.011)
	_batch_details(mask)
	var chest := _pivot(_finisher_torso,"SummitInstrumentCase",Vector3.ZERO)
	for piece: Node3D in _finisher_torso.get_children():
		if piece is MeshInstance3D and piece.material_override==body_mat:
			piece.hide()
	_loft(chest,"RecessedInstrumentHousing",Vector3.ZERO,[
		Vector4(.028,.087,.091,.025),Vector4(.107,.159,.132,.010),
		Vector4(.267,.254,.189,-.004),Vector4(.401,.271,.181,.007),
		Vector4(.478,.157,.114,.035)],frame,8,1)
	for side: float in [-1.0,1.0]:
		var plate := _justicar_plate(chest,Vector3(.113,.264,.061),Vector3(side*.153,.250,-.179),enamel,.023)
		plate.rotation.z = side*-.27
		_shell(chest,Vector3(.036,.089,.032),Vector3(side*.168,.294,-.215),fen,.008)
		_shell(chest,Vector3(.064,.139,.062),Vector3(side*.095,.296,.178),seam,.014)
	_batch_details(chest)
	var yoke := _pivot(_finisher_torso,"SummitObservatoryYoke",Vector3(0,.62,.31))
	var halo := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = .54
	ring.outer_radius = .64
	ring.rings = 36
	ring.ring_segments = 7
	halo.name = "OpenAstrolabe"
	halo.mesh = ring
	halo.material_override = enamel
	halo.rotation.x = PI*.5
	yoke.add_child(halo)
	# The fixed torus surrounds a lightweight, mostly open survey dial.
	# Its motion is decorative, not a tell or an encounter clock.
	_summit_astrolabe_dial = _pivot(yoke,"SummitAstrolabeDial",Vector3(0,0,-.055))
	for notch in 8:
		var angle := TAU*float(notch)/8.0
		var chip := _box(_summit_astrolabe_dial,Vector3(.035,.074,.030),
			Vector3(sin(angle)*.566,cos(angle)*.566,0),fen if notch%2==0 else seam)
		chip.rotation.z = -angle
	for arc in 2:
		for notch in 5:
			var angle := float(notch)*.26+float(arc)*PI+.24
			var slat := _box(_summit_astrolabe_dial,Vector3(.112,.026,.038),
				Vector3(sin(angle)*.424,cos(angle)*.424,-.003),seam)
			slat.rotation.z = -angle
	_batch_details(_summit_astrolabe_dial)
	for side: float in [-1.0,1.0]:
		var shell := _pivot(yoke,"IvoryCoupler",Vector3(side*.31,-.28,-.04))
		shell.rotation.z = side*.22
		_loft(shell,"TaperedCeramicCoupler",Vector3.ZERO,[
			Vector4(-.25,.055,.092,.0),Vector4(-.16,.096,.114,.0),
			Vector4(.06,.132,.143,-.045),Vector4(.15,.104,.103,-.05),
			Vector4(.20,.063,.066,-.048)],frame,8,1)
		_shell(shell,Vector3(.152,.190,.090),Vector3(0,.035,-.142),enamel,.026)
		_shell(shell,Vector3(.044,.089,.036),Vector3(0,.028,-.194),fen,.01)
		_shell(shell,Vector3(.074,.234,.062),Vector3(0,-.023,.126),seam,.015)
		_batch_details(shell)

# Additional silhouette families use the original pose anchors. These are
# solid decorative meshes, not additional collision, reach or abilities.
func _build_summit_persona_shell() -> void:
	var helm := _pivot(_head,"CommanderCrown",Vector3.ZERO)
	helm.set_meta(&"silhouette_profile",_profile)
	var frame := _pivot(_finisher_torso,"SummitPersonaFrame",Vector3.ZERO)
	for item: Node3D in _head.get_children():
		if item is MeshInstance3D:
			item.hide()
	for item: Node3D in _finisher_torso.get_children():
		if item is MeshInstance3D and item.material_override==body_mat:
			item.hide()
	var ink := _mat(Color("#172028"),.01,.34)
	var paint: StandardMaterial3D
	var accent := _mat(commander_color,.56,.17)
	match _profile:
		0:
			frame.name = "VelvetStageFins"
			paint = _mat(Color("#944145"),.08,.27)
			_loft(helm,"ClippedStageVisor",Vector3.ZERO,[
				Vector4(-.03,.084,.079,.018),Vector4(.029,.105,.112,.02),
				Vector4(.146,.191,.153,.008),Vector4(.218,.163,.096,.036)],paint,6,1)
			_shell(helm,Vector3(.232,.037,.057),Vector3(0,.14,-.131),ink,.012)
			for i in 3:
				_box(helm,Vector3(.034,.017,.024),Vector3((i-1)*.053,.141,-.167),accent)
			_loft(frame,"SlopingVelvetBib",Vector3.ZERO,[
				Vector4(.018,.070,.075,.018),Vector4(.091,.150,.139,.021),
				Vector4(.328,.245,.158,-.012),Vector4(.453,.156,.111,.024)],ink,6,1)
			# Rising fan only on the left, legible from either side of the arena.
			for i in 4:
				var fin := _justicar_plate(frame,Vector3(.108,.49-.063*float(i),.10),
					Vector3(-.27-.09*float(i),.61-.043*float(i),.18+.018*float(i)),paint,.021)
				fin.rotation.z = .35+float(i)*.18
				var pin := _box(frame,Vector3(.021,.112,.031),fin.position+Vector3(0,.02,-.063),accent)
				pin.rotation.z = fin.rotation.z
		1:
			frame.name = "SculptorQuarriedMantle"
			paint = _mat(Color("#c7a477"),.045,.14)
			_loft(helm,"CounterweightMask",Vector3.ZERO,[
				Vector4(-.04,.126,.076,.015),Vector4(.048,.182,.124,.015),
				Vector4(.166,.192,.139,.001),Vector4(.234,.128,.116,.019)],paint,4,1)
			_shell(helm,Vector3(.192,.122,.039),Vector3(0,.112,-.110),ink,.014)
			_shell(helm,Vector3(.065,.082,.019),Vector3(0,.115,-.135),accent,.010)
			_loft(frame,"BlockMasonBodice",Vector3.ZERO,[
				Vector4(.01,.10,.09,.015),Vector4(.17,.222,.137,.00),
				Vector4(.36,.267,.161,.00),Vector4(.49,.201,.129,.02)],ink,4,1)
			for side: float in [-1.,1.]:
				var pier := _justicar_plate(frame,Vector3(.33,.35,.30),Vector3(side*.34,.50,.11),paint,.037)
				pier.rotation.z = side*.13
				_shell(frame,Vector3(.237,.056,.062),Vector3(side*.35,.64,-.055),accent,.010)
				_shell(frame,Vector3(.195,.101,.277),Vector3(side*.363,.739,.115),paint,.019)
		2:
			frame.name = "EbonyKeywayTower"
			paint = _mat(Color("#302240"),.045,.37)
			var ivory := _mat(Color("#e3d7ef"),.08,.22)
			_loft(helm,"OctagonalKeywayVisor",Vector3.ZERO,[
				Vector4(-.043,.079,.069,.028),Vector4(.043,.116,.108,.018),
				Vector4(.168,.131,.128,.020),Vector4(.273,.113,.098,.047),
				Vector4(.309,.067,.063,.048)],paint,8,1)
			_shell(helm,Vector3(.126,.177,.041),Vector3(0,.141,-.114),ivory,.015)
			_shell(helm,Vector3(.039,.095,.026),Vector3(0,.156,-.141),ink,.008)
			_box(helm,Vector3(.019,.051,.019),Vector3(0,.175,-.157),accent)
			_loft(frame,"CutEbonyHousing",Vector3.ZERO,[
				Vector4(.020,.071,.062,.055),Vector4(.132,.128,.107,.023),
				Vector4(.306,.179,.151,.006),Vector4(.473,.145,.112,.048)],paint,6,1)
			# Offset tall carved rails frame open space above the shoulders.
			for side: float in [-1.,1.]:
				var spine := _pivot(frame,"KeywayColumnWest" if side<0.0 else "KeywayColumnEast",Vector3(side*.270,.525,.239))
				spine.rotation.z=side*.085
				var height := .58 if side<0.0 else .70
				_shell(spine,Vector3(.137,height,.177),Vector3(0,.169,0),paint,.020)
				_shell(spine,Vector3(.075,height*.77,.034),Vector3(0,.173,-.10),ivory,.008)
				_shell(spine,Vector3(.104,.063,.181),Vector3(side*.065,.330,.004),paint,.014)
				for j in 3:
					_box(spine,Vector3(.029,.017,.029),Vector3(0,.085+j*.113,.096),accent)
			_shell(frame,Vector3(.548,.125,.11),Vector3(0,.622,.224),paint,.018)
			_box(frame,Vector3(.162,.026,.021),Vector3(0,.602,.283),accent)
		3:
			frame.name = "DriftingSpurCrosswind"
			paint = _mat(Color("#8f5132"),.04,.33)
			var edge := _mat(Color("#e2b17a"),.08,.23)
			_loft(helm,"LowCrosswindProw",Vector3.ZERO,[
				Vector4(-.029,.084,.083,.025),Vector4(.033,.134,.127,.014),
				Vector4(.116,.212,.152,.012),Vector4(.172,.174,.101,.057)],paint,6,1)
			_shell(helm,Vector3(.271,.045,.047),Vector3(.018,.110,-.106),ink,.010)
			_box(helm,Vector3(.172,.015,.022),Vector3(.044,.112,-.139),accent)
			_loft(frame,"TaperedCrosswindCarapace",Vector3.ZERO,[
				Vector4(.022,.073,.080,.036),Vector4(.173,.165,.116,.012),
				Vector4(.343,.238,.163,.048),Vector4(.458,.189,.131,.077)],ink,6,1)
			# One long sweep and one counterweight read from either side.
			for j in 2:
				var vane := _pivot(frame,"CrosswindVane%d"%j,Vector3(-.26-.047*j,.375-.121*j,.221+.034*j))
				vane.rotation.z=.98+.24*j
				var tip := .69-.15*j
				_loft(vane,"CopperSweep",Vector3.ZERO,[
					Vector4(-.065,.090,.074,.018),Vector4(.090,.139,.110,.024),
					Vector4(tip*.62,.093,.092,.062),Vector4(tip,.029,.048,.117)],paint,6,1)
				_shell(vane,Vector3(.047,tip*.49,.029),Vector3(0,tip*.34,-.066),edge,.009)
				_shell(vane,Vector3(.042,tip*.39,.029),Vector3(0,tip*.32,.157),edge,.009)
			_box(frame,Vector3(.172,.030,.042),Vector3(.231,.433,-.038),accent)
			_shell(frame,Vector3(.265,.197,.263),Vector3(.243,.340,.111),paint,.028)
			_shell(frame,Vector3(.104,.089,.170),Vector3(.320,.368,.211),edge,.014)
		4:
			frame.name = "LongWakeHydrofoil"
			paint = _mat(Color("#498b9d"),.047,.29)
			_loft(helm,"SweptWakeVisor",Vector3.ZERO,[
				Vector4(-.042,.074,.103,.043),Vector4(.038,.143,.141,.055),
				Vector4(.153,.184,.189,.068),Vector4(.202,.104,.126,.093)],paint,8,1)
			_shell(helm,Vector3(.243,.035,.050),Vector3(0,.14,-.12),accent,.011)
			_loft(frame,"DeepTealHull",Vector3.ZERO,[
				Vector4(.015,.105,.082,.017),Vector4(.13,.148,.111,.000),
				Vector4(.326,.208,.183,-.022),Vector4(.457,.156,.144,.036)],ink,8,1)
			for side: float in [-1.,1.]:
				var wing := _pivot(frame,"KeelBlade",Vector3(side*.27,.31,.16))
				wing.rotation.z = side*.72
				wing.rotation.y = -side*.53
				_loft(wing,"SweptMarinePlate",Vector3.ZERO,[
					Vector4(-.36,.026,.04,.051),Vector4(-.30,.08,.068,.05),
					Vector4(-.08,.139,.084,.019),Vector4(.09,.126,.104,.012),
					Vector4(.18,.059,.047,.00)],paint,6,1)
				_shell(wing,Vector3(.03,.194,.029),Vector3(0,-.078,-.089),accent,.008)
				_shell(wing,Vector3(.07,.129,.037),Vector3(0,-.184,.096),accent,.011)
		5:
			frame.name = "PrismFurnaceCrucible"
			paint = _mat(Color("#81385b"),.052,.30)
			var ceramic := _mat(Color("#d59071"),.10,.18)
			_loft(helm,"CrucibleMask",Vector3.ZERO,[
				Vector4(-.049,.085,.093,.021),Vector4(.031,.156,.128,.038),
				Vector4(.117,.186,.150,.041),Vector4(.191,.154,.132,.059),
				Vector4(.226,.091,.091,.060)],paint,6,1)
			for side: float in [-1.,1.]:
				var shutter := _justicar_plate(helm,Vector3(.089,.064,.046),Vector3(side*.079,.113,-.093),ceramic,.011)
				shutter.rotation.z=side*.39
				var eye := _box(helm,Vector3(.044,.016,.020),Vector3(side*.078,.122,-.122),accent)
				eye.rotation.z=side*.39
			_loft(frame,"RefractoryPlenum",Vector3.ZERO,[
				Vector4(.015,.083,.082,.017),Vector4(.131,.162,.127,.023),
				Vector4(.313,.280,.204,.024),Vector4(.471,.232,.190,.039)],ink,6,1)
			# Six broad ceramic facets make a low polygonal collar, with a
			# clear center and a different contour from the Justice halo.
			for j in 6:
				var a := TAU*float(j)/6.0
				var facet := _pivot(frame,"CrucibleFacet%d"%j,Vector3(cos(a)*.435,.605,sin(a)*.335+.530))
				facet.rotation.y=-a+PI*.5
				facet.rotation.x=.24
				_loft(facet,"CeramicPrism",Vector3.ZERO,[
					Vector4(-.109,.074,.072,.00),Vector4(-.034,.153,.111,.00),
					Vector4(.101,.125,.090,.018),Vector4(.153,.076,.060,.026)],paint,6,1)
				_shell(facet,Vector3(.142,.055,.035),Vector3(0,.047,-.098),ceramic,.009)
				_box(facet,Vector3(.101,.018,.019),Vector3(0,.042,-.122),accent)
				_shell(facet,Vector3(.105,.128,.041),Vector3(0,-.063,.075),ink,.011)
			for side: float in [-1.,1.]:
				_shell(frame,Vector3(.136,.162,.482),Vector3(side*.244,.531,.335),ink,.022)
				_shell(frame,Vector3(.105,.044,.290),Vector3(side*.244,.612,.356),ceramic,.011)
			_shell(frame,Vector3(.153,.195,.055),Vector3(0,.273,.213),ceramic,.014)
		7:
			frame.name = "PaperVolcanoFoldedFolio"
			paint = _mat(Color("#d8af78"),.06,.12)
			var terracotta := _mat(Color("#963c27"),.04,.23)
			_loft(helm,"ScoredPaperMask",Vector3.ZERO,[
				Vector4(-.037,.079,.072,.010),Vector4(.047,.125,.109,.004),
				Vector4(.147,.149,.131,.017),Vector4(.209,.112,.099,.045)],paint,4,1)
			_shell(helm,Vector3(.177,.050,.030),Vector3(0,.129,-.122),terracotta,.009)
			_box(helm,Vector3(.141,.014,.018),Vector3(0,.131,-.143),accent)
			_loft(frame,"BurntFolioSpine",Vector3.ZERO,[
				Vector4(.015,.076,.075,.034),Vector4(.155,.161,.120,.030),
				Vector4(.356,.218,.164,.018),Vector4(.469,.151,.119,.052)],ink,4,1)
			for j in 3:
				var leaf := _pivot(frame,"PaperFold%d"%j,Vector3(0,.55+.105*j,.24+.113*j))
				leaf.rotation.x = .24
				var width := .535-.117*j
				for side: float in [-1.,1.]:
					var facet := _justicar_plate(leaf,Vector3(width,.248,.070),
						Vector3(side*width*.425,0,0),paint if j!=1 else terracotta,.012)
					facet.rotation.z=side*-.25
					var crease := _box(leaf,Vector3(width*.77,.022,.026),
						Vector3(side*width*.416,.017,-.055),terracotta if j!=1 else accent)
					crease.rotation.z=side*-.25

		8:
			frame.name = "GlassCrescentOrrery"
			paint = _mat(Color("#875881"),.045,.30)
			var frost := _mat(Color("#e4acc5"),.13,.16)
			_loft(helm,"BifocalOpalMask",Vector3.ZERO,[
				Vector4(-.05,.068,.080,.030),Vector4(.033,.143,.128,.014),
				Vector4(.142,.187,.153,.024),Vector4(.230,.138,.110,.044),
				Vector4(.256,.064,.057,.066)],ink,8,1)
			_shell(helm,Vector3(.179,.086,.039),Vector3(-.026,.132,-.132),paint,.013)
			_shell(helm,Vector3(.105,.035,.031),Vector3(-.050,.142,-.158),frost,.010)
			_box(helm,Vector3(.044,.031,.020),Vector3(.095,.127,-.126),accent)
			_loft(frame,"OrreryCounterweight",Vector3.ZERO,[
				Vector4(.014,.093,.070,.025),Vector4(.16,.119,.109,.025),
				Vector4(.36,.194,.151,.050),Vector4(.46,.150,.126,.057)],paint,7,1)
			for j in 7:
				var t := float(j)/6.0
				var a := lerpf(.25,3.40,t)
				var blade := _pivot(frame,"CrescentOptic%d"%j,Vector3(-.055-.510*sin(a),.49-.35*cos(a),.30+.10*t))
				blade.rotation.z = -a
				var thickness := .072+.101*sin(PI*t)
				_shell(blade,Vector3(thickness,.265,.155+.032*t),Vector3.ZERO,paint,.023)
				_shell(blade,Vector3(thickness*.70,.192,.047),Vector3(-.008,0,-.080),frost,.013)
				_box(blade,Vector3(.019,.095,.021),Vector3(.017,0,.090),accent)
			for y: float in [.36,.59]:
				_shell(frame,Vector3(.370,.068,.33),Vector3(-.201,y,.227),ink,.014)
		9:
			frame.name = "CrimsonMetronomeLyre"
			paint = _mat(Color("#7c273f"),.06,.27)
			var silver := _mat(Color("#97838b"),.035,.34)
			_loft(helm,"MetronomeVeil",Vector3.ZERO,[
				Vector4(-.048,.092,.064,.031),Vector4(.031,.121,.112,.014),
				Vector4(.139,.132,.145,.020),Vector4(.252,.075,.074,.059)],ink,6,1)
			_shell(helm,Vector3(.051,.143,.035),Vector3(0,.125,-.130),silver,.010)
			_box(helm,Vector3(.020,.098,.018),Vector3(0,.132,-.151),accent)
			_loft(frame,"LyreResonator",Vector3.ZERO,[
				Vector4(.011,.071,.075,.035),Vector4(.171,.208,.151,.079),
				Vector4(.338,.246,.171,.096),Vector4(.469,.137,.114,.126)],paint,6,1)
			for side: float in [-1.,1.]:
				var fork := _pivot(frame,"LyreForkLeft" if side<0 else "LyreForkRight",Vector3(side*.182,.39,.27))
				fork.rotation.z = side*-.34
				_loft(fork,"TaperedEnamelFork",Vector3.ZERO,[
					Vector4(-.112,.055,.064,.016),Vector4(.06,.079,.087,.024),
					Vector4(.303,.068,.081,.041),Vector4(.496,.036,.051,.044)],paint,6,1)
				_shell(fork,Vector3(.029,.297,.035),Vector3(0,.223,-.051),silver,.008)
			_shell(frame,Vector3(.401,.062,.084),Vector3(0,.674,.317),silver,.012)
			for j in 5:
				_box(frame,Vector3(.013,.247-(2-abs(j-2))*.017,.017),
					Vector3((j-2)*.061,.519,.311),accent if j==2 else silver)

		10:
			frame.name = "LastHorizonSurveyArch"
			paint = _mat(Color("#40606d"),.026,.42)
			var quartz := _mat(Color("#c1d0cb"),.075,.22)
			_loft(helm,"RecessedSurveyMask",Vector3.ZERO,[
				Vector4(-.047,.079,.086,.024),Vector4(.035,.137,.135,.016),
				Vector4(.136,.177,.131,.017),Vector4(.202,.159,.106,.035)],paint,4,1)
			_shell(helm,Vector3(.273,.051,.048),Vector3(0,.121,-.110),ink,.008)
			_box(helm,Vector3(.198,.013,.020),Vector3(0,.124,-.140),accent)
			_loft(frame,"SurveyBulkhead",Vector3.ZERO,[
				Vector4(.028,.090,.079,.026),Vector4(.103,.173,.123,.030),
				Vector4(.343,.224,.166,.024),Vector4(.468,.186,.120,.033)],ink,4,1)
			for side: float in [-1.,1.]:
				var foot := _pivot(frame,"SurveyArchPierWest" if side<0.0 else "SurveyArchPierEast",Vector3(side*.289,.55,.32))
				foot.rotation.z = -side*.22
				_shell(foot,Vector3(.123,.415,.205),Vector3.ZERO,paint,.022)
				_shell(foot,Vector3(.076,.282,.037),Vector3(0,.020,-.104),quartz,.010)
				_shell(frame,Vector3(.173,.109,.292),Vector3(side*.287,.354,.264),ink,.015)
			for j in 3:
				var t := float(j)
				_shell(frame,Vector3(.850-.133*t,.065,.231-.034*t),Vector3(0,.757+.055*t,.315),quartz if j==1 else paint,.014)
			_box(frame,Vector3(.580,.018,.020),Vector3(0,.801,.208),accent)
	# Vary the lower shape as well, using the independently animated
	# pivots so the costume follows the original gait and turn poses.
	for side: float in [-1.,1.]:
		var leg: Node3D = leg_left if side<0.0 else leg_right
		for item: Node3D in leg.get_children():
			if item is MeshInstance3D or String(item.name).begins_with("CinderMantle"):
				item.hide()
		var shell := _pivot(leg,"PersonaLowerShell",Vector3.ZERO)
		_shell(shell,Vector3(.095,.205,.115),Vector3(0,.052,-.029),ink,.019)
		if _profile==0:
			var length := .42 if side<0.0 else .32
			_loft(shell,"AngledVelvetPetticoat",Vector3.ZERO,[
				Vector4(-length,.061,.055,.037),Vector4(-length+.050,.136,.083,.022),
				Vector4(-.19,.125,.095,.004),Vector4(-.035,.063,.058,.014)],paint,6,1)
			_shell(shell,Vector3(.08,.051,.032),Vector3(side*.034,-length+.12,-.067),accent,.006)
			shell.rotation.z = side*.11
		elif _profile==1:
			_shell(shell,Vector3(.25,.36,.21),Vector3(0,-.218,.012),paint,.031)
			_shell(shell,Vector3(.21,.056,.23),Vector3(0,-.127,.015),ink,.008)
			_shell(shell,Vector3(.18,.037,.029),Vector3(0,-.324,-.103),accent,.006)
		elif _profile==2:
			_loft(shell,"EbonySlidingApron",Vector3.ZERO,[
				Vector4(-.47,.054,.057,.039),Vector4(-.38,.099,.079,.035),
				Vector4(-.125,.107,.095,.025),Vector4(-.021,.064,.061,.011)],paint,6,1)
			_shell(shell,Vector3(.047,.200,.028),Vector3(0,-.232,-.081),accent,.008)
		elif _profile==3:
			var reach := .43 if side<0.0 else .33
			_loft(shell,"CrosswindTaperGreave",Vector3.ZERO,[
				Vector4(-reach,.042,.050,.056),Vector4(-reach+.071,.120,.089,.036),
				Vector4(-.111,.090,.090,.014),Vector4(-.029,.056,.055,.008)],paint,6,1)
			_shell(shell,Vector3(.058,.133,.026),Vector3(side*.022,-reach+.111,-.058),accent,.007)
		elif _profile==5:
			_loft(shell,"FurnaceClinkerSkirt",Vector3.ZERO,[
				Vector4(-.38,.066,.060,.024),Vector4(-.27,.135,.097,.014),
				Vector4(-.09,.108,.119,.005),Vector4(-.028,.058,.068,.015)],paint,6,1)
			for j in 2:
				_shell(shell,Vector3(.112,.034,.036),Vector3(0,-.18-.071*j,-.096),accent,.007)
		elif _profile==7:
			_loft(shell,"FolioFoldGreave",Vector3.ZERO,[
				Vector4(-.40,.055,.048,.041),Vector4(-.314,.128,.082,.023),
				Vector4(-.116,.110,.089,.016),Vector4(-.031,.061,.059,.008)],paint,4,1)
			for j in 2:
				_shell(shell,Vector3(.088,.021,.029),Vector3(0,-.197-.084*j,-.071),accent,.004)
		elif _profile==9:
			_loft(shell,"LyreWeightedGreave",Vector3.ZERO,[
				Vector4(-.46,.054,.051,.018),Vector4(-.376,.115,.097,.014),
				Vector4(-.184,.088,.078,.011),Vector4(-.031,.048,.051,.017)],paint,6,1)
			_shell(shell,Vector3(.040,.159,.021),Vector3(0,-.269,-.055),accent,.006)

		elif _profile==8:
			var reach := .48 if side<0.0 else .30
			_loft(shell,"OrrerySuspensionApron",Vector3.ZERO,[
				Vector4(-reach,.039,.045,.062),Vector4(-reach+.063,.113,.091,.052),
				Vector4(-.123,.102,.104,.016),Vector4(-.026,.061,.062,.013)],paint,8,1)
			_shell(shell,Vector3(.036,.075,.027),Vector3(side*.041,-reach+.134,-.068),accent,.006)
		elif _profile==10:
			_loft(shell,"SurveySplitGreave",Vector3.ZERO,[
				Vector4(-.42,.056,.064,.038),Vector4(-.321,.089,.096,.010),
				Vector4(-.107,.083,.104,.016),Vector4(-.016,.062,.060,.003)],paint,4,1)
			for j in 2:
				_shell(shell,Vector3(.036,.215,.036),Vector3((j-.5)*.065,-.225,-.078),accent,.004)
		else:
			_loft(shell,"FoilVentralTip",Vector3.ZERO,[
				Vector4(-.54,.030,.050,.072),Vector4(-.42,.061,.068,.068),
				Vector4(-.19,.108,.101,.026),Vector4(-.04,.058,.060,.013)],paint,7,1)
			_shell(shell,Vector3(.027,.165,.023),Vector3(0,-.294,-.057),accent,.008)
			shell.rotation.z = side*.14
		_batch_details(shell)
	_batch_details(helm)
	_batch_details(frame)

func _build_persona_emblem() -> void:
	# Machine badge motifs, not faces, replica costumes or borrowed logos.
	# They sit below the core, which lights up only during a punish window.
	var emblem := _pivot(_finisher_torso,"CommanderPersonaBadge",Vector3(0,.31,-.31))
	var ink := _mat(commander_color.lerp(Color("#fff2c8"),.37),.65,.25)
	var black := _mat(Color("#1f2029"),.03,.52)
	match _profile:
		0: # Broken gold stage-star.
			for side: float in [-1.0,1.0]:
				var ray := _box(emblem,Vector3(.027,.15,.028),Vector3(side*.05,.014,0),ink)
				ray.rotation.z = side*-.49
			_box(emblem,Vector3(.049,.06,.035),Vector3(0,-.069,-.006),ink)
		1: # Three offset mobile vanes.
			for j in 3:
				var vane := _box(emblem,Vector3(.084-.008*j,.025,.028),Vector3((j-1)*.06,(j-1)*.04,0),ink)
				vane.rotation.z = .32-.21*j
		2: # Five ivory slivers and three raised ebony bars.
			for j in 5:
				_box(emblem,Vector3(.028,.095,.03),Vector3((j-2)*.038,0,0),ink)
			for j in [0,1,3]:
				_box(emblem,Vector3(.016,.055,.034),Vector3((j-1.5)*.038,.025,-.023),black)
		3: # Paired ochre road-line chevrons.
			for j in 2:
				for side: float in [-1.0,1.0]:
					var branch := _box(emblem,Vector3(.026,.085,.028),Vector3(side*.034,.045-j*.075,0),ink)
					branch.rotation.z = side*-1.0
		4: # Long low beats like layered surf.
			for j in 3:
				_box(emblem,Vector3(.18-.044*j,.019,.028),Vector3(0,j*.034-.034,-.004*j),ink)
		5: # Three corners around a dark center.
			for j in 3:
				var a := TAU*float(j)/3.0
				var facet := _box(emblem,Vector3(.076,.035,.03),Vector3(sin(a)*.051,cos(a)*.051,0),ink)
				facet.rotation.z = -a
		6: # The theatre mask remains bespoke; give it one quiet stage glyph.
			_box(emblem,Vector3(.13,.026,.034),Vector3.ZERO,ink)
			_box(emblem,Vector3(.026,.11,.034),Vector3.ZERO,ink)
		7: # Paper fan in three fold angles.
			for j in 5:
				var fraction := float(j-2)
				var fold := _box(emblem,Vector3(.016,.098,.026),Vector3(.028*fraction,0,-.003*j),ink)
				fold.rotation.z = -.29*fraction
		8: # Crescent made of short crystalline facets.
			for j in 7:
				var a := lerpf(-1.2,1.2,float(j)/6.0)
				_box(emblem,Vector3(.03,.022,.033),Vector3(-cos(a)*.04,sin(a)*.068,0),ink)
		9: # Counterweight and asymmetrical tick.
			var needle := _box(emblem,Vector3(.021,.12,.034),Vector3(.015,0,0),ink)
			needle.rotation.z = -.39
			_box(emblem,Vector3(.09,.019,.05),Vector3(0,-.051,0),ink)
		10: # Two separated pieces of a horizon.
			_box(emblem,Vector3(.082,.025,.038),Vector3(-.063,.025,0),ink)
			_box(emblem,Vector3(.082,.025,.038),Vector3(.063,-.025,0),ink)
	_batch_details(emblem)

func _is_ghostlight_relay() -> bool:
	return _profile==GHOSTLIGHT_PROFILE and commander_title.ends_with(" / RELAY GUARD")

# This is an opaque, articulated sculpture, not a larger health collider.
# A dark mask in a pale split portal and two open shoulder wheels distinguish
# the Ghostlight relay commander even with its animated ward fully hidden.
func _build_ghostlight_justicar_shell() -> void:
	for piece:Node3D in _head.get_children():
		piece.hide()
	for piece:Node3D in _finisher_torso.get_children():
		if piece is MeshInstance3D and (piece.material_override==body_mat or piece.material_override==visor):
			piece.hide()
	var pearl:=_mat(Color("#ccdad3"),.07,.27)
	pearl.roughness=.53
	var night:=_mat(Color("#14232c"),0.0,.33)
	var bronze:=_mat(Color("#906547"),.025,.33)
	var glass:=_mat(Color("#8fe9d6"),1.08,.10)
	glass.roughness=.25

	var mask:=_pivot(_head,"JusticarMonolithicMask",Vector3.ZERO)
	_loft(mask,"ChiselledPorcelainShell",Vector3.ZERO,[
		Vector4(-.047,.064,.084,.03),Vector4(.018,.128,.115,.015),
		Vector4(.096,.163,.155,.016),Vector4(.191,.170,.151,.021),
		Vector4(.244,.112,.103,.047),Vector4(.275,.068,.081,.054)],pearl,8,1)
	# The different side/back profile is solid and visible even when
	# the face is occluded by a phase shield or ordinary desk-height cover.
	for side:float in [-1.,1.]:
		var cheek:=_justicar_plate(mask,Vector3(.061,.173,.125),Vector3(side*.117,.074,-.078),night,.014)
		cheek.rotation.z=side*.27
		var eye:=_justicar_plate(mask,Vector3(.057,.064,.026),Vector3(side*.052,.137,-.137),glass,.008)
		eye.rotation.z=-side*.29
		_fracture(mask,Vector3(.065,.082,.072),Vector3(side*.151,.092,.036),bronze,Vector3(0,side*.16,0),602+int(side))
	_shell(mask,Vector3(.181,.081,.032),Vector3(0,.205,-.121),night,.016)
	_shell(mask,Vector3(.062,.128,.041),Vector3(0,.124,-.135),night,.010)
	_shell(mask,Vector3(.114,.153,.060),Vector3(0,.096,.174),night,.017)
	_box(mask,Vector3(.053,.074,.010),Vector3(0,.109,.207),glass)
	_batch_details(mask)

	var frame:=_pivot(_finisher_torso,"JusticarReliquaryFrame",Vector3.ZERO)
	_loft(frame,"TaperedFivePlateCore",Vector3.ZERO,[
		Vector4(.013,.088,.084,.025),Vector4(.074,.152,.110,.017),
		Vector4(.226,.204,.137,.005),Vector4(.376,.246,.133,-.015),
		Vector4(.467,.242,.126,.014),Vector4(.523,.133,.093,.034)],night,8,1)
	for side:float in [-1.,1.]:
		var plate:=_justicar_plate(frame,Vector3(.136,.317,.061),Vector3(side*.137,.279,-.126),pearl,.021)
		plate.rotation.z=-side*.28
		var back:=_justicar_plate(frame,Vector3(.119,.263,.078),Vector3(side*.110,.283,.135),bronze,.018)
		back.rotation.z=side*.19
		_box(frame,Vector3(.027,.131,.019),Vector3(side*.126,.370,-.164),glass)
		_justicar_aureole(frame,side,pearl,night,bronze,glass)
	_shell(frame,Vector3(.072,.173,.056),Vector3(0,.23,-.146),bronze,.011)
	_batch_details(frame)
	# Replace the common pointed lower carapaces with long, flat reliquary
	# skirt blades. They retain the same independently animated pivots.
	for side:float in [-1.,1.]:
		var mantle:Node3D=leg_left if side<0.0 else leg_right
		for piece:Node3D in mantle.get_children():
			if piece is MeshInstance3D or String(piece.name).begins_with("CinderMantle"):
				piece.hide()
		var keel:=_pivot(mantle,"JusticarSuspendedKeel",Vector3(side*.035,-.012,0))
		keel.rotation.z=side*-.08
		_loft(keel,"SplayedCeremonialPlate",Vector3.ZERO,[
			Vector4(-.533,.078,.061,.003),Vector4(-.490,.122,.078,.005),
			Vector4(-.278,.140,.094,.023),Vector4(-.121,.124,.098,.036),
			Vector4(-.028,.077,.069,.038),Vector4(.011,.045,.055,.041)],night,8,1)
		var blade:=_justicar_plate(keel,Vector3(.137,.393,.055),Vector3(side*.013,-.292,-.072),pearl,.031)
		blade.rotation.z=-side*.075
		_shell(keel,Vector3(.177,.075,.056),Vector3(0,-.457,-.069),bronze,.015)
		_box(keel,Vector3(.036,.123,.015),Vector3(side*.033,-.227,-.105),glass)
		_batch_details(keel)

func _justicar_plate(parent:Node3D,size:Vector3,at:Vector3,paint:Material,corner:float) -> MeshInstance3D:
	_shell(parent,size,at,paint,corner)
	return parent.get_child(parent.get_child_count()-1) as MeshInstance3D

func _justicar_aureole(parent:Node3D,side:float,enamel:Material,iron:Material,bronze:Material,glass:Material) -> void:
	var yoke:=_pivot(parent,"JusticarShoulderAureoleL" if side<0 else "JusticarShoulderAureoleR",Vector3(side*.335,.426,.098))
	yoke.rotation.y=side*.64
	yoke.rotation.z=side*.12
	# A continuous octagonal brass race, with alternating external facets.
	# It frames empty space rather than enlarging the vulnerable silhouette.
	var race:=TorusMesh.new()
	race.inner_radius=.131
	race.outer_radius=.205
	race.rings=8
	race.ring_segments=5
	var wheel:=_pivot(yoke,"WheelRace",Vector3.ZERO)
	var ring:=_sized_mesh(wheel,race,Vector3(1.0,.87,1.17),Vector3.ZERO,bronze)
	ring.name="OpenShoulderRace"
	ring.rotation.x=PI*.5
	for i in [0,1,3,4,5,7]:
		var angle:=TAU*float(i)/8.+PI*.125
		var mid:=Vector3(cos(angle)*.185,sin(angle)*.219,0)
		var rim:=_justicar_plate(yoke,Vector3(.132,.051,.090),mid,enamel,.011)
		rim.rotation.z=angle+PI*.5
	for direction:float in [-1.0,1.0]:
		var inset:=_justicar_plate(yoke,Vector3(.026,.052,.082),Vector3(0,.208,direction*.040),glass,.008)
		inset.rotation.z=direction*.22
	_shell(yoke,Vector3(.144,.066,.108),Vector3(-side*.154,-.132,-.010),iron,.016)
	_shell(yoke,Vector3(.121,.106,.065),Vector3(-side*.138,-.084,.080),bronze,.012)

func _build_ghostlight_protection() -> void:
	# Place the split visor above the regular silhouette, not over the face.
	# A dark void between the broad paired pieces reads even without bloom.
	var crown := _pivot(_finisher_torso,"GhostlightSplitHalo",Vector3(0,.76,.24))
	var obsidian := _mat(Color("#131e24"),0.0,.28)
	var teal := _mat(Color("#52cbc3"),.82,.05)
	for side: float in [-1.0,1.0]:
		for i in 4:
			var angle := float(i)*TAU/10.0+.36
			var at := Vector3(side*cos(angle)*.48,sin(angle)*.56,0)
			_fracture(crown,Vector3(.24,.19,.105),at,obsidian,Vector3(0,0,side*angle),190+i)
			_box(crown,Vector3(.14,.025,.025),at+Vector3(0,.02,-.071),teal)
	_batch_details(crown)
	# Four waist-to-shoulder leaves, with color and motion both indicating
	# impact mitigation. Mount on the boss root so locomotion can't hide it.
	_ghostlight_shield = _pivot(self,"GhostlightWardShell",Vector3.UP*(_boss_size*.86))
	var panel := _mat(Color("#51c3bd"),.24,.04)
	panel.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	panel.albedo_color.a=.39
	panel.cull_mode=BaseMaterial3D.CULL_DISABLED
	var edge := _mat(Color("#9fffe9"),.90,.04)
	for face in 4:
		var wing := _pivot(_ghostlight_shield,"GhostlightWardLeaf%d"%face,Vector3.ZERO)
		var crystal := CylinderMesh.new()
		crystal.top_radius=.69
		crystal.bottom_radius=.49
		crystal.height=1.54
		crystal.radial_segments=4
		crystal.rings=0
		var pane := MeshInstance3D.new()
		pane.mesh=crystal
		pane.material_override=panel
		pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pane.scale=Vector3(1.0,1.0,.24)
		wing.add_child(pane)
		# The Remnant ward mark consists of three separated shard pairs.
		# No intersecting strokes or cross silhouette at any phase.
		var insignia:=_pivot(wing,"SplitShardInsignia",Vector3.ZERO)
		for level:int in 3:
			for side:float in [-1.,1.]:
				var stroke:=_box(insignia,Vector3(.16,.029,.023),
					Vector3(side*(.115+.027*float(level)),.38-float(level)*.30,.135),edge)
				stroke.rotation.z=side*.52
		_ghostlight_leaves.append(wing)
	_sync_ghostlight_ward(0.0)
	_ghostlight_shield.hide()

func _sync_ghostlight_ward(delta: float) -> void:
	if not is_instance_valid(_ghostlight_shield):
		return
	var protected_now := is_finite(_arena_floor) and (_arena_exposed<=0.0 or _arena_recovery>0.0)
	# The full shell state matches the actual armor logic, not the text HUD.
	# Retract briskly at the start of exposure so the player sees a
	# state change instead of an armor cue over the entire opening.
	_ghostlight_open=move_toward(_ghostlight_open,0.0 if protected_now else 1.0,delta*(13.0 if protected_now else 7.5))
	_ghostlight_shield.visible=enabled and active and is_finite(_arena_floor) and (protected_now or _ghostlight_open<.94)
	var t := smoothstep(0.0,1.0,_ghostlight_open)
	for face in _ghostlight_leaves.size():
		var yaw := PI*.5*float(face)+PI*.25
		var axis := Vector3(sin(yaw),0,cos(yaw))
		var wing := _ghostlight_leaves[face]
		wing.position=axis*(.96+1.41*t)+Vector3.UP*(.56*t)
		wing.rotation=Vector3(-t*.82,yaw,0)
		wing.scale=Vector3.ONE*lerpf(1.0,.26,t)
	_ward_visual.hide()

func _sight_origin() -> Vector3:
	return global_position+Vector3.UP*1.34*_boss_size

func aim_point() -> Vector3:
	return global_position+Vector3.UP*0.99*_boss_size

func _fit_shape(hit: CollisionShape3D,pose: Transform3D) -> void:
	super._fit_shape(hit,Transform3D(pose.basis,pose.origin*_boss_size))

func commander_engaged() -> bool:
	return enabled and active and visible and (is_finite(_arena_floor) or is_pursuing() or _boss_hud_hold>0.0)

func can_be_finished() -> bool:
	return enabled and health<=max_health*0.15 and (not is_finite(_arena_floor) or (_arena_stage==2 and _arena_exposed>0.0 and _ward<=0.0))

func reset_enemy() -> void:
	_clear_patterns()
	super.reset_enemy()
	_visual_root.scale = Vector3.ONE*_boss_size
	if is_instance_valid(_summit_astrolabe_dial):
		_summit_astrolabe_dial.rotation.z = 0.0
	_sequence = 0
	_boss_hud_hold = 0.0
	_ghostlight_ward_used = false
	_ghostlight_close_impacts = 0
	_arena_stage = 0
	_arena_recovery = 0.0
	_arena_exposed = 0.0
	_arena_volley_wait = .90
	_arena_volleys = 0
	_reset_arena_motion()
	attack_repeat_delay = _attack_interval()

func _reset_arena_motion() -> void:
	_arena_last_feet = Vector3.INF
	_arena_drift = Vector3.ZERO
	_arena_prev_motion = Vector3.ZERO
	_arena_turn_rate = 0.0
	_arena_orbit_range = INF
	_arena_orbit_repeat = 0
	_arena_recent_launches.clear()
	_arena_previous_vertical_speed = 0.0

# Fitted armor catches a substantial part of every shotgun pellet. Head hits
# still reward precision, but they don't inherit the ordinary mob execute.
func scale_projectile_hit(amount: float, role: int, critical: bool) -> float:
	if amount>0.0 and role!=4 and _try_mirror_note(amount):
		# One contact opens one dodgeable return, even for a pellet burst.
		amount *= .45
	var tuning: Array = COUNTER_TUNING[_profile]
	if critical and (_counter_left>0.0 or (is_finite(_arena_floor) and _arena_exposed>0.0)):
		amount *= float(tuning[0])
	elif not critical and _authored_volley and not _events.is_empty():
		amount *= float(tuning[1])
	match role:
		0:
			var plate := 0.64 if critical else 0.52
			# Ghostlight's short, visible ward deflects close pellet barrages.
			# Normal exposure, precision roles and every other boss are unchanged.
			if _ghostlight_under_close_pressure():
				plate *= GHOSTLIGHT_CLOSE_WARD_FACTOR
			return amount*plate
		1: return amount*(1.85 if critical else 1.0)
		2: return amount*(1.30 if critical else 0.92)
		3: return amount*(2.7 if critical else 1.0)
		4: return amount*(1.30 if critical else 1.0)
	return amount

func _try_mirror_note(amount: float) -> bool:
	if _mirror_left<=0.0 or not enabled or not active or not _valid_target() or _events.size()>=ARENA_WAVE_LIMIT:
		return false
	var source := _sight_origin()
	var aim := _player_center()
	if source.distance_squared_to(aim)>32.0*32.0 or not _ray_reaches_player(source,aim):
		return false
	_mirror_left = 0.0
	_queue_line(source,aim,MIRROR_WARN,clampf(amount*.23,8.0,20.0),.95,"mirror_note")
	commander_telegraph = "RETURN NOTE QUEUED / MOVE ACROSS ITS LINE"
	return true

func take_damage(amount: float) -> void:
	if enabled and amount>0.0:
		_boss_hud_hold = 10.0
	var applied := amount*(WARD_DAMAGE_FACTOR if _ward>0.0 else 1.0)
	if is_finite(_arena_floor) and enabled:
		if _arena_exposed<=0.0 or _arena_recovery>0.0:
			# The armor is explicitly visible. Hits soften it, but one
			# burst cannot bypass the volleys needed to open this stage.
			var floor_hp: float = max_health*ARENA_ARMOR_FLOORS[_arena_stage]
			applied = minf(applied*ARENA_LOCKED_MULTIPLIER,maxf(0.0,health-floor_hp))
		elif _arena_stage<2:
			var threshold := max_health*(.70 if _arena_stage==0 else .33)
			if health>=threshold and health-applied<=threshold:
				_begin_arena_break()
				applied = maxf(0.0,health-threshold)
	var halfway := max_health*0.5
	# Preserve the first half of the fight, and don't keep a distant player
	# waiting on a ward that can't deliver an attack from that far away.
	if not is_finite(_arena_floor) and _profile==GHOSTLIGHT_PROFILE and not _ghostlight_ward_used and enabled and active and visible \
			and health>halfway and health-applied<=halfway and _valid_target() \
			and global_position.distance_squared_to(player.global_position)<=attack_range*attack_range \
			and _begin_ghostlight_ward():
		applied = health-halfway
	super.take_damage(applied)
	if not enabled:
		_clear_patterns()

func _begin_arena_break() -> bool:
	if not _valid_target():
		return false
	var feet := player.global_position
	feet.y = _arena_floor+.1
	var before := _events.size()
	var first := _arena_stage==0
	_queue_zone(feet,1.0,6.1 if first else 7.0,ARENA_BREAK_DAMAGE_FIRST if first else ARENA_BREAK_DAMAGE_FINAL,"arena_break")
	if _events.size()==before:
		return false
	var pulse: Dictionary = _events.pop_back()
	_clear_patterns()
	_events.append(pulse)
	if not first:
		# Inner circle goes first; a visibly separate outer wave follows.
		# Move all the way out or time a jump through the second tell.
		_queue_zone(feet,1.46,9.6,26.0,"aftershock")
	_arena_stage += 1
	_arena_exposed = 0.0
	_arena_volleys = 0
	_arena_volley_wait = .40
	_ward = 1.0 if first else 1.46
	_arena_recovery = ARENA_BREAK_RECOVERY
	_ward_visual.show()
	_cancel_fire_tell()
	cooldown = maxf(cooldown,_arena_recovery)
	commander_telegraph = "ARMOR BREAK / CLEAR THE RING" if _arena_stage==1 else "LAST STAND / TWO SHOCKWAVES"
	attack_repeat_delay = _attack_interval()*(.74 if _arena_stage==1 else .58)
	return true

func _begin_ghostlight_ward() -> bool:
	var before := _events.size()
	_queue_zone(player.global_position,GHOSTLIGHT_WARD_WINDOW,4.2,30.0,"zone")
	if _events.size()==before:
		return false # No readable ground marker, no mitigation.
	var pulse: Dictionary = _events.pop_back()
	_clear_patterns()
	_events.append(pulse)
	_ghostlight_ward_used = true
	_cancel_fire_tell()
	cooldown = maxf(cooldown,GHOSTLIGHT_WARD_WINDOW+0.30)
	_ward = GHOSTLIGHT_WARD_WINDOW
	_ward_visual.show()
	commander_telegraph = "GHOSTLIGHT WARD / LEAVE THE RING"
	return true

## Keep the collision solid while the commander is alive. A straight,
## full-speed ram is worth roughly one strong attack, not a full encounter.
func take_motorcycle_hit(closing_speed_ratio: float) -> bool:
	var portion := .22*smoothstep(.20,1.0,closing_speed_ratio)
	if portion<=0.0:
		return false
	take_damage(max_health*portion)
	return true

func _advance_shot_death(delta: float) -> void:
	if _shot_death_time<0.0:
		return
	super._advance_shot_death(delta)
	_visual_root.scale *= _boss_size

func apply_shot_pressure(direction: Vector3,duration: float,impulse: float) -> void:
	if is_finite(_arena_floor):
		# A hit still moves the model's recoil, but does not cancel a
		# committed arena pattern or keep the commander staggered.
		_recoil = maxf(_recoil,.22)
		return
	super.apply_shot_pressure(direction,duration*0.42,impulse*0.35)
	_record_ghostlight_close_impact(impulse)

func _ghostlight_under_close_pressure() -> bool:
	return _profile==GHOSTLIGHT_PROFILE and _ward>0.0 and _valid_target() \
		and global_position.distance_squared_to(player.global_position)<=GHOSTLIGHT_CLOSE_PRESSURE*GHOSTLIGHT_CLOSE_PRESSURE

func _record_ghostlight_close_impact(impulse: float) -> void:
	# The impact callback is once per separate close shotgun shot.
	# Gridline flinches have no impulse and cannot prime this pattern.
	if impulse<=0.0 or _ghostlight_close_impacts>=2 or not _ghostlight_under_close_pressure():
		return
	_ghostlight_close_impacts += 1
	if _ghostlight_close_impacts!=2:
		return
	var before := _events.size()
	_queue_zone(player.global_position,_ward+GHOSTLIGHT_COUNTER_WINDUP,3.30,35.0,"zone")
	if _events.size()>before:
		_ward += maxf(GHOSTLIGHT_COUNTER_WARD_EXTENSION,PATTERN_GAP+float(_events.back().duration)+.10)
		commander_telegraph = "GHOSTLIGHT COUNTER / TWO SEPARATE RINGS"


func _in_live_duel() -> bool:
	if not enabled or not active or not _arena_center.is_finite() or not is_finite(_arena_floor) or not _valid_target():
		return false
	# Use the physical room's exact bounds. Outpost commanders are
	# world-owned; relay commanders already live under their room.
	var room := _arena_room if is_instance_valid(_arena_room) else get_parent() as CommandArena
	if is_instance_valid(room) and room.global_position.is_equal_approx(_arena_center):
		return room.contains_feet(player.global_position)
	var at := player.global_position-_arena_center
	return absf(at.x)<=CommandArena.HALF_WIDTH and absf(at.z)<=CommandArena.HALF_LENGTH and at.y>=-.45 and at.y<=CommandArena.CEILING

func _holds_pursuit_target() -> bool:
	return _duel_target_locked

func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D
	var live_duel := _in_live_duel()
	if _duel_target_locked and not live_duel:
		clear_pursuit()
		_reset_arena_motion()
	_duel_target_locked = live_duel
	if is_finite(_arena_floor):
		# Keep the physical line-of-sight checks in the shared controller.
		# The explicit volley loop owns arena attack cadence.
		cooldown = 10.0
	super._physics_process(delta)
	if not enabled or not active or not _valid_target() or (is_finite(_arena_floor) and _arena_center.is_finite() and not live_duel):
		if not _events.is_empty() or _ward>0.0 or _counter_left>0.0 or _mirror_left>0.0 or is_instance_valid(_impact_field):
			_clear_patterns()
		if is_instance_valid(_ghostlight_shield):
			_ghostlight_shield.hide()
		return
	if is_instance_valid(_summit_astrolabe_dial):
		_summit_astrolabe_dial.rotation.z = fposmod(_summit_astrolabe_dial.rotation.z+delta*.28,TAU)
	_boss_hud_hold = maxf(0.0,_boss_hud_hold-delta)
	_ward = maxf(0.0,_ward-delta)
	_mirror_left = maxf(0.0,_mirror_left-delta)
	_counter_left = maxf(0.0,_counter_left-delta)
	if is_instance_valid(_core):
		_core.visible = _counter_left>0.0 or _arena_exposed>0.0
	_arena_recovery = maxf(0.0,_arena_recovery-delta)
	_ward_visual.visible = _ward>0.0 or _mirror_left>0.0 or (is_finite(_arena_floor) and _arena_exposed<=0.0)
	if _ward_visual.visible:
		_ward_visual.rotate_y(delta*1.4)
	_tick_pattern_queue(delta)
	if is_finite(_arena_floor):
		_tick_arena_cycle(delta)
		_sync_ghostlight_ward(delta)
	elif _events.is_empty():
		if _authored_volley:
			_authored_volley = false
			_counter_left = float(PHRASES[_profile][2])
		if _counter_left>0.0:
			_core.show()
			commander_telegraph = "CORE EXPOSED / PRECISION"
		else:
			commander_telegraph = "AEGIS ACTIVE" if _ward>0.0 else ""

func _tick_pattern_queue(delta: float) -> void:
	if is_instance_valid(_impact_field):
		_impact_left -= delta
		if _impact_left<=0.0:
			_clear_impact_visual()
		else:
			var material := _impact_field.get_meta(&"pulse_material") as StandardMaterial3D
			material.albedo_color.a = .78*clampf(_impact_left/IMPACT_LIFETIME,0.0,1.0)
	_pattern_gap = maxf(0.0,_pattern_gap-delta)
	for index in _events.size():
		(_events[index].marker as Node3D).visible = index==0 and _pattern_gap<=0.0
	if not _events.is_empty() and _pattern_gap<=0.0:
		_commit_unrevealed_floor_mark(_events[0])
		_tick_pattern_at(0,delta)

func _commit_unrevealed_floor_mark(wave: Dictionary) -> void:
	# Only hidden follow-up floor marks can choose a newer tile. Once a
	# mark appears, its warning and impact share exactly the same position.
	if not wave.has("unrevealed_flank"):
		return
	var offset: Vector3 = wave.unrevealed_flank
	wave.erase("unrevealed_flank")
	var room := get_parent() as CommandArena
	if not is_instance_valid(room) or not _valid_target() or not room.contains_feet(player.global_position):
		return
	var current_tile := Vector3(player.global_position.x,_arena_floor,player.global_position.z)
	var mark_at := current_tile+offset
	if not room.contains_feet(mark_at):
		# At the outside rail keep the warning on the current lane.
		# Mirror the offset rather than reuse the obsolete queued tile.
		mark_at = current_tile-offset
		if not room.contains_feet(mark_at):
			return
	var excluded: Array[RID] = [get_rid()]
	if player is CollisionObject3D:
		excluded.append((player as CollisionObject3D).get_rid())
	var query := PhysicsRayQueryParameters3D.create(mark_at+Vector3.UP*.38,mark_at-Vector3.UP*.44,1,excluded)
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(query)
	if floor_hit.is_empty() or (floor_hit.normal as Vector3).y<.85:
		return
	wave.target = floor_hit.position
	(wave.marker as Node3D).global_position = wave.target+Vector3.UP*.075

func _tick_pattern_at(index: int,delta: float) -> void:
	var wave: Dictionary = _events[index]
	var marker := wave.marker as MeshInstance3D
	if bool(wave.get("requires_arrival",false)) and not _blink_arrived:
		_events.remove_at(index)
		marker.hide()
		marker.queue_free()
		return
	if String(wave.kind)=="mirror_note":
		commander_telegraph = "RETURN NOTE / MOVE ACROSS THE LINE"
	wave.time = float(wave.time)-delta
	if float(wave.time)<=.30:
		Awareness.reserve_commander_impact(player,maxf(0.0,float(wave.time)))
	if float(wave.time)<=0.0:
		_events.remove_at(index)
		# The exact impact is visible before the damage callback everywhere.
		_show_pattern_impact(wave)
		_pattern_gap = PATTERN_GAP
		_apply_pattern(wave)
		marker.hide()
		marker.queue_free()
	else:
		var ratio := clampf(1.0-float(wave.time)/float(wave.duration),0.0,1.0)
		if String(wave.kind) not in ["line","drain","mirror_note"]:
			(marker.material_override as StandardMaterial3D).emission_energy_multiplier = lerpf(.55,1.75,ratio*ratio)

func _append_pattern(wave: Dictionary) -> void:
	# The field used to count down every marker at the same time. Give
	# each beat its own warning and keep the original damage shapes.
	var in_arena := is_finite(_arena_floor)
	var wait := maxf(float(wave.duration),.72 if in_arena else .48) if _events.is_empty() else (.72 if in_arena else .54)
	if bool(wave.get("authored",false)) or _authored_volley:
		wait = maxf(wait, float(wave.duration))
	wave.duration = wait
	wave.time = wait
	(wave.marker as Node3D).visible = _events.is_empty() and _pattern_gap<=0.0
	_events.append(wave)

func _promote_latest_pattern(wait: float) -> void:
	var cue: Dictionary = _events.pop_back()
	if not _events.is_empty():
		(_events[0].marker as Node3D).hide()
	_events.push_front(cue)
	cue.duration = wait
	cue.time = wait
	(cue.marker as Node3D).visible = _pattern_gap<=0.0

func _show_pattern_impact(wave: Dictionary) -> void:
	_clear_impact_visual()
	_impact_field = Node3D.new()
	_impact_field.name = "CommanderImpactSource"
	add_child(_impact_field)
	_impact_left = IMPACT_LIFETIME
	var mat := _mat(Color(.83,1.0,1.0,.78),3.8,0.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_impact_field.set_meta(&"pulse_material",mat)
	var target: Vector3 = wave.target
	var radius: float = wave.radius
	var kind: String = wave.kind
	if kind in ["line","drain","mirror_note"]:
		var source: Vector3 = wave.start
		var line := target-source
		var visible_end := target+line.normalized()*1.2
		var beam := _box(_impact_field,Vector3(radius*.9,radius*.9,source.distance_to(visible_end)),Vector3.ZERO,mat)
		beam.top_level = true
		beam.global_transform = Transform3D(Basis(Quaternion(Vector3.BACK,line.normalized())),source.lerp(visible_end,.5))
	elif kind=="arena_lift_field":
		var ring:=_make_ring(_impact_field,.89,1.0,Color.WHITE)
		ring.material_override=mat
		ring.top_level=true
		ring.global_position=target+Vector3.UP*.075
		ring.scale=Vector3(radius,1.0,radius)
		_draw_lift_field(ring,Color("#fff4d4"),.64)
	elif kind in ["arena_orbit_band","arena_rising_band"]:
		var band := _make_ring(_impact_field,float(wave.inner_radius),radius,Color.WHITE)
		band.material_override = mat
		band.top_level = true
		band.global_position = target+Vector3.UP*.32
		band.scale.y = .08
		if kind=="arena_rising_band":
			var walls := Node3D.new()
			band.add_child(walls)
			walls.scale.y = 12.5
			_draw_rising_band(walls,float(wave.inner_radius),radius,float(wave.ceiling),Color("#fff4d4"),.62)
	elif kind in ["ghostlight_lane","signature_lane"]:
		var axis: Vector3 = wave.axis
		var length: float = wave.half_length
		var pulse := _box(_impact_field,Vector3(radius*2.0,.55,length*2.0),Vector3.ZERO,mat)
		pulse.top_level = true
		pulse.global_transform = Transform3D(Basis(Quaternion(Vector3.BACK,axis)),target+Vector3.UP*.34)
	else:
		var ring := _make_ring(_impact_field,maxf(.2,radius-.25),radius,Color.WHITE)
		ring.material_override = mat
		ring.top_level = true
		ring.global_position = target+Vector3.UP*.32
		if kind in ["ring","aftershock"]:
			var inner_radius := 2.5 if kind=="ring" else 6.0
			var inner := _make_ring(_impact_field,inner_radius,inner_radius+.18,Color.WHITE)
			inner.material_override = mat
			inner.top_level = true
			inner.global_position = target+Vector3.UP*.25
		for index in (12 if kind in ["ring","aftershock"] else 8):
			var angle := TAU*float(index)/(12.0 if kind in ["ring","aftershock"] else 8.0)
			var compass := Vector3(cos(angle),0,sin(angle))
			var fraction := .80 if kind in ["ring","aftershock"] else (.44 if index%2==0 else .72)
			var plume := _box(_impact_field,Vector3(.18,1.65,.18),Vector3.ZERO,mat)
			plume.top_level = true
			plume.global_position = target+compass*radius*fraction+Vector3.UP*.89
		if kind not in ["ring","aftershock"]:
			var core := _box(_impact_field,Vector3(.62,2.45,.62),Vector3.ZERO,mat)
			core.top_level = true
			core.global_position = target+Vector3.UP*1.29

func _clear_impact_visual() -> void:
	if is_instance_valid(_impact_field):
		_impact_field.hide()
		_impact_field.queue_free()
	_impact_field = null
	_impact_left = 0.0

func _tick_arena_cycle(delta: float) -> void:
	_track_arena_launches(delta)
	var feet: Vector3 = player.global_position
	var motion := (feet-_arena_last_feet)/maxf(delta,.001) if _arena_last_feet.is_finite() else Vector3.ZERO
	motion.y = 0.0
	var blend := 1.0-exp(-12.0*delta)
	var turn := 0.0
	var min_motion := ARENA_INTERCEPT_MIN_SPEED*ARENA_INTERCEPT_MIN_SPEED
	if motion.length_squared()>min_motion and _arena_prev_motion.length_squared()>min_motion:
		turn = atan2(_arena_prev_motion.cross(motion).y,_arena_prev_motion.dot(motion))/maxf(delta,.001)
	# Dashes/teleports and abrupt reversals are evasions, not a sustained arc.
	# Only smooth changes in direction feed the next volley prediction.
	if absf(turn)<=2.8:
		_arena_turn_rate = lerpf(_arena_turn_rate,turn,blend)
	else:
		_arena_turn_rate = 0.0
	_arena_prev_motion = motion
	_arena_drift = _arena_drift.lerp(motion.limit_length(15.5),blend)
	_arena_last_feet = feet
	if not _events.is_empty() or _arena_recovery>0.0:
		return
	if _arena_exposed>0.0:
		_arena_exposed = maxf(0.0,_arena_exposed-delta)
		if _arena_exposed>0.0:
			commander_telegraph = "EXPOSED / ATTACK NOW"
			return
		# Missing a window requires one more complete volley, not a reset
		# of all fight progress.
		_arena_volleys = ARENA_VOLLEYS_REQUIRED-1
		_arena_volley_wait = .46
	if _arena_volley_in_flight:
		_arena_volley_in_flight = false
		_arena_volleys += 1
		if _arena_volleys>=ARENA_VOLLEYS_REQUIRED:
			_ward = 0.0
			_arena_exposed = ARENA_EXPOSURE
			_ward_visual.hide()
			commander_telegraph = "EXPOSED / ATTACK NOW"
			return
		_arena_volley_wait = .64 if _arena_stage==0 else .44
	_arena_volley_wait -= delta
	commander_telegraph = "ARMOR UP / DODGE VOLLEY %d OF %d"%[_arena_volleys+1,ARENA_VOLLEYS_REQUIRED]
	if _arena_volley_wait>0.0:
		return
	_arena_driving_volley = true
	_shoot(_player_center())
	_arena_driving_volley = false
	_arena_volley_in_flight = not _events.is_empty()
	if not _arena_volley_in_flight:
		_arena_volley_wait = .25

func _track_arena_launches(delta: float) -> void:
	for i in range(_arena_recent_launches.size()-1,-1,-1):
		_arena_recent_launches[i]-=delta
		if _arena_recent_launches[i]<=0.0:
			_arena_recent_launches.remove_at(i)
	if player is CharacterBody3D:
		var vertical:float=player.velocity.y
		# Read the actual grounded/air jump impulse, not altitude: falling
		# from cover, a single jump, and standing on a prop aren't spam.
		if vertical>5.0 and vertical-_arena_previous_vertical_speed>5.0:
			if _arena_recent_launches.size()>=3:
				_arena_recent_launches.pop_front()
			_arena_recent_launches.append(ARENA_JUMP_HISTORY)
		_arena_previous_vertical_speed=vertical

func _valid_target() -> bool:
	return is_instance_valid(player) and player.get(&"active")==true and player.has_method(&"take_damage") and (not ("health" in player) or float(player.get(&"health"))>0.0)

func _shoot(destination: Vector3) -> void:
	if is_finite(_arena_floor) and not _arena_driving_volley:
		return
	if not _valid_target() or not _events.is_empty() or _arena_recovery>0.0 or _counter_left>0.0:
		return
	_sequence += 1
	_blink_arrived = false
	_boss_hud_hold = 10.0
	_recoil = 1.0
	var start := cannon.global_position
	var feet := player.global_position
	var forward := Vector3(feet.x-global_position.x,0,feet.z-global_position.z).normalized()
	var across := forward.cross(Vector3.UP)
	# The arena's adaptive lane/landing cadence must stay stable when it is
	# already answering orbiting or repeated jumps. Do not lengthen those
	# volleys with a separate signature.
	var adaptive_arena := is_finite(_arena_floor) and (
		_arena_recent_launches.size()>=2 or _arena_drift.length_squared()>ARENA_INTERCEPT_MIN_SPEED*ARENA_INTERCEPT_MIN_SPEED)
	_authored_volley = _sequence%2==0 and _profile!=GHOSTLIGHT_PROFILE and not adaptive_arena
	if _authored_volley:
		_queue_signature(start,destination,feet,forward,across)
	else:
		match _profile:
			0:
				commander_telegraph = "RAKING VOLLEY"
				for j in 3:
					_queue_line(start+across*(j-1)*0.65,destination+across*(j-1)*1.6,.20+.22*j,10.0,0.48)
			1:
				commander_telegraph = "FAULT BLOOM"
				_queue_zone(feet,.94,5.8,43.0,"zone")
			2:
				commander_telegraph = "LANCE CROSSFIRE"
				_queue_line(start-across*2.0,destination+across*1.5,.54,25.0,0.72)
				_queue_line(start+across*2.0,destination-across*1.5,1.02,24.0,0.72)
			3:
				commander_telegraph = "IMPACT RUSH"
				_queue_zone(global_position.lerp(feet,.82),.65,3.25,34.0,"rush")
			4:
				commander_telegraph = "DOUBLE SURGE / LEAVE THE RING"
				_queue_zone(feet,.48,2.55,23.0,"zone")
				_queue_zone(feet,.98,5.05,28.0,"ring",Vector3.ZERO if is_finite(_arena_floor) else Vector3.INF)
			5:
				commander_telegraph = "FURNACE WARD"
				_ward = 1.15
				_queue_zone(feet,.84,4.0,38.0,"zone")
			GHOSTLIGHT_PROFILE:
				commander_telegraph = "FLANKING SHARDS"
				if _is_ghostlight_relay() and is_finite(_arena_floor) and _sequence%2==0:
					_queue_ghostlight_sweep(feet)
				else:
					var lead_flank := -across*2.7
					var following_flank := across*2.7
					# The rooftop warning is promoted behind the arena opener.
					# Each hidden flank settles once just before its own warning.
					var live_relay := _is_ghostlight_relay() and is_finite(_arena_floor)
					_queue_zone(feet+lead_flank,.56,2.95,24.0,"zone",lead_flank if live_relay else Vector3.INF)
					_queue_zone(feet+following_flank,.76,2.95,24.0,"zone",following_flank if live_relay else Vector3.INF)
					_queue_line(start,destination,1.15,28.0,.58)
			7:
				commander_telegraph = "MAGMA STEPPING TRAPS"
				for j in 4:
					_queue_zone(feet+forward*(j-1)*2.9,.45+.18*j,2.15,27.0,"zone")
			8:
				commander_telegraph = "BLOOD MOON" if health<max_health*0.5 else "CORONAL BURST"
				attack_repeat_delay = 0.78 if health<max_health*0.5 else 1.25
				for j in (5 if health<max_health*.5 else 3):
					_queue_line(start,destination+across*(j-1)*0.80,.24+j*.12,12.0,.82)
			9:
				commander_telegraph = "SIPHON SEAL"
				_queue_line(start,destination,.66,32.0,.75,"drain")
				_queue_zone(feet+forward*2.0,.97,2.15,20.0,"zone")
			10:
				commander_telegraph = "RIFT SLIPSTEP"
				_queue_line(start,destination,.28,15.0,.54)
				_queue_zone(global_position+across*(4.4 if _sequence%2==0 else -4.4),.62,2.8,27.0,"blink")

	if is_finite(_arena_floor):
		# The arena itself powers a committed ground pulse. Standing still
		# behind a column will not nullify a ring directly under your feet.
		# Keep a bounded queue; show only the current beat.
		if _events.size()>=ARENA_WAVE_LIMIT:
			var replaced: Dictionary = _events.pop_back()
			(replaced.marker as Node3D).queue_free()
		var intercept := _arena_drift.length_squared()>ARENA_INTERCEPT_MIN_SPEED*ARENA_INTERCEPT_MIN_SPEED and _arena_center.is_finite()
		var fixed_range := _remember_arena_orbit(feet,intercept)
		if _arena_recent_launches.size()>=3 and fixed_range and _queue_arena_orbit_band(feet,true):
			commander_telegraph += " / RISING BAND: MOVE IN OR OUT"
		elif _arena_recent_launches.size()>=3:
			var landing := _arena_lift_landing(feet)
			_queue_zone(landing,ARENA_LIFT_WARNING,ARENA_LIFT_RADIUS,32.0+8.0*float(_arena_stage),"arena_lift_field")
			_promote_latest_pattern(ARENA_LIFT_WARNING)
			commander_telegraph += (" / LANDING FIELD: BREAK YOUR ROUTE" if landing.distance_squared_to(feet)>.8
				else " / LIFT FIELD: MOVE SIDEWAYS OUT OF THE RING")
		elif intercept and (_sequence%3==0 or fixed_range) and _queue_arena_orbit_band(feet):
			commander_telegraph += " / STEP INSIDE OR OUTSIDE THE BAND"
		elif intercept:
			# Integrate a projected turn, not just the current tangent: a
			# steady walking orbit should meet the marked intercept. Snapshot
			# once so reversing, stopping or cutting inward can beat it.
			var lead := feet
			var path_step := ARENA_INTERCEPT_TIME/6.0
			for segment: int in 6:
				var horizon := path_step*(float(segment)+.5)
				lead += _arena_drift.rotated(Vector3.UP,_arena_turn_rate*(horizon+.07))*path_step
			lead.x = clampf(lead.x,_arena_center.x-27.0,_arena_center.x+27.0)
			lead.z = clampf(lead.z,_arena_center.z-30.0,_arena_center.z+30.0)
			_queue_zone(lead,ARENA_INTERCEPT_TIME,4.2+float(_arena_stage)*.40,30.0+8.0*float(_arena_stage),"arena_intercept")
			_promote_latest_pattern(ARENA_INTERCEPT_TIME)
			commander_telegraph += " / BREAK YOUR ROUTE"
		else:
			var pulse_wait := .99 if _arena_stage==0 else .85
			_queue_zone(feet,pulse_wait,4.4+float(_arena_stage)*.45,28.0+8.0*float(_arena_stage),"arena_pulse")
			_promote_latest_pattern(pulse_wait)
			commander_telegraph += " / MOVE OFF MARKER"

func _queue_signature(start: Vector3, destination: Vector3, feet: Vector3, forward: Vector3, across: Vector3) -> void:
	var cue: Array = PHRASES[_profile]
	var warn: float = cue[1]
	commander_telegraph = String(cue[0])
	var floor_y := _arena_floor if is_finite(_arena_floor) else feet.y
	var stage := Vector3(feet.x,floor_y,feet.z)
	match _profile:
		0: # Velvet Spark: a long count, a quick step, then a held offbeat.
			_queue_line(start,destination-across*2.0,warn,17.0,.68)
			_queue_line(start,destination+across*2.0,.50,17.0,.68)
			_queue_zone(feet,1.00,2.70,24.0,"zone")
		1: # Heavy sculpting pressure knocks back from the marked floor.
			_queue_zone(feet,warn,4.75,33.0,"shove")
			_queue_zone(feet,1.00,6.2,25.0,"ring")
		2: # Ebony Key: crossing, alternating bars with deliberate rests.
			_queue_signature_lane(stage,forward,warn,14.0,1.05,23.0)
			_queue_signature_lane(stage,across,.92,9.0,1.32,27.0)
			if _sequence%MIRROR_PERIOD==0:
				_mirror_left = MIRROR_WINDOW
				commander_telegraph = "MIRROR OPEN / WAIT FOR THE CORE"
		3: # The Drifting Spur: a fully marked lateral dodge check and a rush.
			var travel := (feet-global_position)
			travel.y = 0.0
			travel = travel.limit_length(8.5)
			_queue_signature_lane(global_position+travel*.5,forward,warn,maxf(1.6,travel.length()*.5),1.20,26.0)
			_queue_zone(global_position+travel,.65,2.65,29.0,"rush_shove")
		4: # A wide undertow with a safe inner eye; the next cue moves it.
			_queue_zone(feet,warn,7.2,31.0,"ring")
			var offset := across*3.8
			# The hidden follow-up uses the gate already used by Ghostlight:
			# commit once at reveal on valid arena floor, then never track.
			_queue_zone(feet+offset,1.12,5.7,27.0,"ring",offset if is_finite(_arena_floor) else Vector3.INF)
		5: # A rare return window; patience opens the vulnerable beat.
			_ward = 1.05
			if _sequence%MIRROR_PERIOD==0:
				_mirror_left = MIRROR_WINDOW
				commander_telegraph = "MIRROR OPEN / WAIT FOR THE CORE"
			_queue_zone(feet,warn,4.15,29.0,"shove")
		7: # Reverse ladder: farthest trap lands first, not last.
			for j in 4:
				_queue_zone(feet+forward*(2-j)*2.7,warn if j==0 else .57,2.25,25.0,"zone")
		8: # Paired flanks become a center snap; aim offsets aren't tracked.
			for j in 3:
				var shift: float = [2.6,-2.6,0.0][j]
				_queue_line(start,destination+across*shift,warn if j==0 else .56,19.0,.75)
		9: # A siphon with a pause before the follow-up, pulling toward source.
			_queue_line(start,destination,warn,29.0,.82,"drain")
			var offset := -forward*2.7
			_queue_zone(feet+offset,1.14,2.85,26.0,"draw",offset if is_finite(_arena_floor) else Vector3.INF)
		10: # Signal the lateral landing before the blink; return from there.
			var landing := global_position+across*(4.6 if _sequence%4==0 else -4.6)
			_queue_zone(landing,warn,2.8,25.0,"blink")
			_queue_line(landing+Vector3.UP*1.4,destination,.82,24.0,.82)
			if _events.size()>=2:
				_events.back()["requires_arrival"] = true

func _queue_signature_lane(center: Vector3, axis: Vector3, wait: float, half_length: float, width: float, damage: float) -> void:
	if axis.length_squared()<.1:
		return
	var deck := PlaneMesh.new()
	deck.size = Vector2(width*2.0,half_length*2.0)
	var marker := MeshInstance3D.new()
	marker.name = "CommanderSignatureLane"
	marker.mesh = deck
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := _mat(Color("#ffb86e"),.75,0.0)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color.a = .58
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = material
	marker.top_level = true
	add_child(marker)
	marker.global_transform = Transform3D(Basis(Quaternion(Vector3.BACK,axis)),center+Vector3.UP*.084)
	_append_pattern({"marker":marker,"time":wait,"duration":wait,"target":center,"axis":axis,
		"half_length":half_length,"radius":width,"damage":damage,"kind":"signature_lane"})

# A fixed forecast for this fictional arena floor field, not a tracker.
# Only a sustained airborne route influences it, and only before the warning.
func _arena_lift_landing(feet: Vector3) -> Vector3:
	if not _arena_center.is_finite() or not player is CharacterBody3D or player.is_on_floor():
		return feet
	var height := feet.y-_arena_floor
	var drift := Vector3(player.velocity.x,0,player.velocity.z)
	if height<.28 or drift.length_squared()<6.25 or _arena_drift.length_squared()<6.25:
		return feet
	# A trajectory already turning sharply or reversing is an active dodge.
	if drift.normalized().dot(_arena_drift.normalized())<.9 or absf(_arena_turn_rate)>1.24:
		return feet
	var up:float=player.velocity.y
	var fall_pull:float=AvatarMotion.GRAVITY
	var until_landing := clampf((up+sqrt(up*up+2.0*fall_pull*height))/fall_pull,0.0,ARENA_LIFT_LANDING_HORIZON)
	var projected_drift := _arena_drift.lerp(drift,.36).limit_length(11.0)*until_landing
	var landing := feet+projected_drift.limit_length(ARENA_LIFT_LANDING_MAX_SHIFT)
	landing.x=clampf(landing.x,_arena_center.x-27.0,_arena_center.x+27.0)
	landing.z=clampf(landing.z,_arena_center.z-30.0,_arena_center.z+30.0)
	return landing

func _remember_arena_orbit(feet: Vector3, moving: bool) -> bool:
	# A reversal is a good answer to the projected spot, but not a change
	# in spacing. Learn only when successive volleys observe the same arc.
	var offset := feet-_arena_center
	offset.y = 0.0
	var radius := offset.length()
	if not moving or radius<8.0 or radius>27.0 or absf(offset.normalized().dot(_arena_drift.normalized()))>.42:
		_arena_orbit_range = INF
		_arena_orbit_repeat = 0
		return false
	if absf(radius-_arena_orbit_range)>ARENA_ORBIT_SIMILAR_DISTANCE:
		_arena_orbit_range = radius
		_arena_orbit_repeat = 0
		return false
	_arena_orbit_repeat += 1
	return _arena_orbit_repeat>=1

func _queue_arena_orbit_band(feet: Vector3,rising := false) -> bool:
	# A continued arc and an instant reversal share the same radius. Commit
	# this readable beat to that radius rather than guessing their direction.
	var offset := feet-_arena_center
	offset.y = 0.0
	var radius := offset.length()
	if radius < 8.0 or radius > 27.0:
		return false
	if absf(offset.normalized().dot(_arena_drift.normalized()))>.42:
		return false
	var center := Vector3(_arena_center.x,_arena_floor,_arena_center.z)
	var inner := radius-ARENA_ORBIT_BAND_WIDTH
	var outer := radius+ARENA_ORBIT_BAND_WIDTH
	var time := ARENA_LIFT_WARNING if rising else ARENA_ORBIT_BAND_WARNING
	var kind := "arena_rising_band" if rising else "arena_orbit_band"
	var ceiling := 0.0
	if rising:
		ceiling = CommandArena.CEILING
		var room := get_parent() as CommandArena
		if is_instance_valid(room) and room.contains_feet(center+Vector3.UP*CommandArena.RELAY_LOCK_HEIGHT):
			ceiling = CommandArena.RELAY_LOCK_HEIGHT
	var tint := Color("#ffcf6a") if rising else commander_color.lerp(Color("#fff2bd"),.58)
	var mark := _make_ring(self,inner,outer,tint)
	mark.top_level = true
	mark.global_position = center+Vector3.UP*.075
	mark.scale.y = .025
	if rising:
		# Two dotted walls show the separate safe core and outer lane.
		var walls := Node3D.new()
		mark.add_child(walls)
		walls.scale.y = 40.0
		_draw_rising_band(walls,inner,outer,ceiling,tint,.32)
	_append_pattern({"marker":mark,"time":time,"duration":time,"target":center,"radius":outer,
		"inner_radius":inner,"ceiling":ceiling,"damage":30.0+8.0*float(_arena_stage),"kind":kind})
	_promote_latest_pattern(time)
	return true

func _draw_rising_band(holder: Node3D,inner: float,outer: float,height: float,tint: Color,alpha: float) -> void:
	var filament := _mat(Color(tint,alpha),1.25,0.0)
	filament.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	filament.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for edge: float in [inner,outer]:
		for i in 6:
			var angle := TAU*float(i)/6.0
			var radial := Vector3(cos(angle),0.0,sin(angle))*edge
			var post := _box(holder,Vector3(.027,height,.027),radial+Vector3.UP*height*.5,filament)
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rim := _make_ring(holder,maxf(.05,edge-.10),edge+.10,tint)
		rim.material_override = filament
		rim.position.y = height

func _queue_ghostlight_sweep(feet: Vector3) -> void:
	var axis := Vector3.RIGHT if _sequence%4==0 else Vector3.BACK
	var across := Vector3.UP.cross(axis)
	# One committed wide strip and a delayed neighboring strip. Halt or
	# cross the safe seam instead of permanently holding the same orbit.
	var drift := _arena_drift.dot(across)
	var direction := signf(drift) if absf(drift)>ARENA_INTERCEPT_MIN_SPEED else (-1.0 if _sequence%4==0 else 1.0)
	var center := Vector3(_arena_center.x,_arena_floor,_arena_center.z)
	var lateral := clampf((feet-center).dot(across),-16.5,16.5)
	# Keep the second strip toward the interior whenever near the rail.
	if absf(lateral+direction*8.0)>20.0:
		direction=-direction
	_queue_ghostlight_lane(center+across*lateral,axis,1.02,2.65,26.0)
	_queue_ghostlight_lane(center+across*(lateral+direction*8.0),axis,1.32,2.75,31.0)

func _queue_ghostlight_lane(center: Vector3, axis: Vector3, wait: float, half_width: float, damage: float) -> void:
	var half_length := 24.0
	var deck := PlaneMesh.new()
	deck.size=Vector2(half_width*2.0,half_length*2.0)
	var marker := MeshInstance3D.new()
	marker.name="GhostlightLaneWarning"
	marker.mesh=deck
	marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := _mat(Color("#ff9b46"),.38,0.0)
	glow.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color.a=.52
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override=glow
	marker.top_level=true
	add_child(marker)
	marker.global_transform=Transform3D(Basis(Quaternion(Vector3.BACK,axis)),center+Vector3.UP*.086)
	_append_pattern({"marker":marker,"time":wait,"duration":wait,"target":center,"axis":axis,
		"half_length":half_length,"radius":half_width,"damage":damage,"kind":"ghostlight_lane"})

func _make_ring(holder: Node3D,inner: float,outer: float,tint: Color) -> MeshInstance3D:
	var mark := MeshInstance3D.new()
	var rings := TorusMesh.new()
	rings.inner_radius = inner
	rings.outer_radius = outer
	rings.rings = 24
	rings.ring_segments = 8
	mark.mesh = rings
	mark.material_override = _mat(tint,2.4,0.0)
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mark)
	return mark

func _queue_zone(at: Vector3, wait: float, radius: float, damage: float,kind: String,flank_offset := Vector3.INF) -> void:
	var ignored: Array[RID] = [get_rid()]
	if player is CollisionObject3D:
		ignored.append((player as CollisionObject3D).get_rid())
	var is_ground_emitter := is_finite(_arena_floor) and kind in ["arena_pulse","arena_intercept","arena_break","aftershock","arena_lift_field"]
	var target := Vector3(at.x,_arena_floor,at.z)
	if not is_ground_emitter:
		var probe := PhysicsRayQueryParameters3D.create(at+Vector3.UP*0.38,at-Vector3.UP*4.0,1,ignored)
		var floor_hit := get_world_3d().direct_space_state.intersect_ray(probe)
		if floor_hit.is_empty():
			return
		target = floor_hit.position
	var tint := Color("#ffcf6a") if kind=="arena_lift_field" else (commander_color.lightened(.45) if kind in ["aftershock","arena_intercept"] else commander_color)
	var mark := _make_ring(self,0.89 if kind in ["aftershock","arena_lift_field"] else 0.96,1.0,tint)
	mark.top_level = true
	mark.global_position = target+Vector3.UP*.075
	mark.scale = Vector3(radius,1,radius)
	if kind=="ring":
		# Show the safe eye before impact, not merely the outer boundary.
		var eye := 2.5/radius
		var inner := _make_ring(mark,maxf(.04,eye-.04),eye+.04,tint.lightened(.30))
		inner.position.y = .008
	if kind=="arena_lift_field":
		_draw_lift_field(mark,tint,.33)
	var wave := {"marker":mark,"time":wait,"duration":wait,"target":target,"radius":radius,"damage":damage,"kind":kind}
	if flank_offset.is_finite():
		wave["unrevealed_flank"]=flank_offset
	_append_pattern(wave)

func _draw_lift_field(mark:MeshInstance3D,tint:Color,opacity:float) -> void:
	var filament:=_mat(Color(tint,opacity),1.25,0.0)
	filament.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	filament.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 8:
		var bearing:=TAU*float(i)/8.0
		var foot:=Vector3(cos(bearing)*.975,0,sin(bearing)*.975)
		var post:=_box(mark,Vector3(.016,ARENA_LIFT_HEIGHT,.016),foot+Vector3.UP*ARENA_LIFT_HEIGHT*.5,filament)
		post.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var air_ring:=_make_ring(mark,.97,1.0,tint)
	air_ring.material_override=filament
	air_ring.position.y=ARENA_LIFT_HEIGHT

func _queue_line(start: Vector3,end: Vector3,wait: float,damage: float,radius: float,kind: String="line") -> void:
	var line := end-start
	if line.length_squared()<.01:
		return
	var reflected := kind=="mirror_note"
	var light := _mat(Color("#ffbe6e"),2.7,0.0) if reflected else _glow
	var width := .115 if reflected else .052
	var mark := _box(self,Vector3(width,width,line.length()+.88),Vector3.ZERO,light)
	mark.top_level = true
	mark.global_transform = Transform3D(Basis(Quaternion(Vector3.BACK,line.normalized())),(start+end)*0.5)
	_append_pattern({"marker":mark,"time":wait,"duration":wait,"start":start,"target":end,"radius":radius,"damage":damage,"kind":kind,"authored":reflected})

func _apply_pattern(wave: Dictionary) -> void:
	if not _valid_target():
		return
	var target: Vector3 = wave.target
	var from: Vector3 = wave.get("start",global_position+Vector3.UP*0.9)
	var radius: float = wave.radius
	var kind: String = wave.kind
	var aim := _player_center()
	if kind=="arena_lift_field":
		var offset:Vector3=player.global_position-target
		if Vector2(offset.x,offset.z).length()>radius or offset.y<-.2 or offset.y>ARENA_LIFT_HEIGHT:
			return
		from=target+Vector3.UP*.25
		if from.distance_squared_to(aim)>.01 and not _ray_reaches_player(from,aim):
			return
	elif kind in ["arena_orbit_band","arena_rising_band"]:
		var feet: Vector3 = player.global_position
		var horizontal := Vector2(feet.x-target.x,feet.z-target.z).length()
		var vertical := feet.y-target.y
		var outside_height := (vertical<-.20 or vertical>float(wave.ceiling)) if kind=="arena_rising_band" else absf(vertical)>1.40
		if horizontal < float(wave.inner_radius) or horizontal > radius or outside_height:
			return
		# The field originates from this part of the floor, not the center.
		from = Vector3(feet.x,target.y+.25,feet.z)
		if from.distance_squared_to(aim)>.01 and not _ray_reaches_player(from,aim):
			return
	elif kind in ["ghostlight_lane","signature_lane"]:
		var axis: Vector3 = wave.axis
		var across := Vector3.UP.cross(axis)
		var delta := player.global_position-target
		if absf(delta.dot(axis))>float(wave.half_length) or absf(delta.dot(across))>radius or absf(delta.y)>1.40:
			return
		from = target+axis*delta.dot(axis)+Vector3.UP*.25
		if from.distance_squared_to(aim)>.01 and not _ray_reaches_player(from,aim):
			return
	elif kind in ["line","drain","mirror_note"]:
		var direction := from.direction_to(target)
		var nearest := Geometry3D.get_closest_point_to_segment(aim,from,target+direction*1.2)
		if nearest.distance_squared_to(aim)>radius*radius or not _ray_reaches_player(from,aim):
			return
	else:
		if kind in ["blink","rush","rush_shove"]:
			var travel := target-global_position
			travel.y = 0.0
			travel = travel.limit_length(5.5 if kind=="blink" else 8.5)
			if absf(target.y-global_position.y)>=.95 or test_move(global_transform,travel):
				return
			global_position += travel
			reset_physics_interpolation()
			if kind=="blink":
				_blink_arrived = true
			from = global_position+Vector3.UP*.8
		else:
			from = target+Vector3.UP*.25
		var horizontal := Vector2(aim.x-target.x,aim.z-target.z).length()
		if horizontal>radius or ((kind=="ring" and horizontal<2.5) or (kind=="aftershock" and horizontal<6.0)) or absf(player.global_position.y-target.y)>1.40:
			return
		if kind not in ["arena_pulse","arena_intercept","arena_break","aftershock","arena_lift_field"] and not _ray_reaches_player(_sight_origin(),aim):
			return
		if from.distance_squared_to(aim)>0.01 and not _ray_reaches_player(from,aim):
			return
	var old_hp := float(player.get(&"health")) if "health" in player else -1.0
	if player.has_method(&"take_damage_from"):
		player.call(&"take_damage_from",float(wave.damage),from)
	else:
		player.call(&"take_damage",float(wave.damage))
	if old_hp>=0.0 and float(player.get(&"health"))>=old_hp:
		return
	if kind=="drain":
		health = minf(max_health,health+120.0)
	elif kind in ["shove","rush_shove","draw"] and player is CharacterBody3D:
		var displacement := player.global_position-(global_position if kind=="draw" else target)
		displacement.y = 0.0
		if displacement.length_squared()<.02:
			displacement = player.global_position-global_position
			displacement.y = 0.0
		var motion := displacement.normalized()*(-6.0 if kind=="draw" else 7.5)
		var body := player as CharacterBody3D
		body.velocity += motion
		if player.has_method(&"interrupt_sprint"):
			player.call(&"interrupt_sprint",.2)

func _clear_patterns() -> void:
	for item: Dictionary in _events:
		var mark: Node3D = item.marker
		if is_instance_valid(mark):
			mark.hide()
			mark.queue_free()
	_events.clear()
	_pattern_gap = 0.0
	_authored_volley = false
	_mirror_left = 0.0
	_counter_left = 0.0
	if is_instance_valid(_core):
		_core.hide()
	_clear_impact_visual()
	_arena_volley_in_flight = false
	commander_telegraph = ""
	_ward = 0.0
	if is_instance_valid(_ward_visual):
		_ward_visual.hide()
	if is_instance_valid(_ghostlight_shield):
		_ghostlight_shield.hide()
	_ghostlight_open=0.0
