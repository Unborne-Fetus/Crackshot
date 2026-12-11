extends CharacterBody3D
## A small independent wildlife controller. These animals aren't arena
## enemies, score targets, squad members or valid finisher/Deadlock locks.
signal defeated

const DOWNED_VISUAL_HOLD_SECONDS := 32.0
signal disturbed(point: Vector3, hit: bool)

const ContactFX = preload("res://scripts/basin_contact_fx.gd")
const Awareness = preload("res://scripts/combat_awareness.gd")
const Art = preload("res://scripts/basin_fauna_meshes.gd")
const Foley = preload("res://scripts/field_audio.gd")
const Species = preload("res://scripts/basin_fauna_species.gd")
const TERRITORIAL := 0
const DEFENSIVE := 1
const GLINTWEAVER := Species.FIRST + 2
const MIRE_SKIPPER := Species.FIRST + 4
const CINDER_KESTREL := Species.FIRST + 10
const LANTERN_MOTH := Species.FIRST + 7
const RUST_DREDGER := Species.FIRST + 6
const DREDGER_WALK_OFFSETS := [0.00,.47,.19,.68,.36,.85]
const DREDGER_RUN_OFFSETS := [0.00,.51,.55,.05,.11,.61]
const WEAVER_WALK_OFFSETS := [0.0,.50,.22,.72,.40,.90]
const WEAVER_RUN_OFFSETS := [0.0,.50,.52,.02,.04,.54]
const PASSIVE := 2
const TIDE_MANTA := 12
const WING_FOLEY_RANGE := 12.0
enum State { ROAM, CHASE, WINDUP, FLEE, RETURN, DOWN, ALERT }
const SPECIES_NAMES := ["EMBERBACK", "GLASSHORN", "LUMAWING"]
const HEALTH := [105.0, 79.0, 34.0]
const MOVE_SPEED := [5.55, 4.55, 6.3]
const HEIGHTS := [1.42, 1.53, 1.03]
const RADII := [.53, .49, .35]
const BODY_HEAVE := [.054, .047, .094]
const STRIDE := [1.01,1.30]
# Species-specific resting gestures: pitch, glance, sway, lift (radians/meters).
# In catalog order: sniff, survey, hover, probe, curl, twitch, graze, crouch,
# bow, settle, flutter, preen, bank, scan, pulse, retract, coil, spring, nod, sway.
const IDLE_GESTURES := [
	Vector4(-.13,.05,.02,.009), Vector4(.06,.19,.015,.005), Vector4(.07,.06,.12,.035),
	Vector4(-.12,.13,.025,.008), Vector4(.04,.02,.14,.013), Vector4(.02,.15,.09,.019),
	Vector4(-.20,.04,.015,-.013), Vector4(.09,.06,.05,-.024), Vector4(-.17,.10,.03,.012),
	Vector4(.04,.03,.08,-.018), Vector4(.07,.11,.16,.045), Vector4(-.10,.20,.055,.020),
	Vector4(.035,.06,.20,.035), Vector4(.09,.16,.11,.023), Vector4(.08,.035,.05,.065),
	Vector4(.11,.03,.018,-.027), Vector4(-.08,.07,.13,.012), Vector4(.12,.09,.065,.030),
	Vector4(-.18,.17,.025,.007), Vector4(.045,.08,.18,.055),
]
# Individually authored occasional rest accents. Each is a small
# visual-only pose (pitch, yaw, roll, vertical displacement), separate
# from the regular breathing cycle. Ground dwellers stay near their floor.
const IDLE_BREAK_GESTURES := [
	Vector4(-.080,.032,.012,-.009), # Emberback: nose dip
	Vector4(.032,-.090,.018,.006), # Glasshorn: over-shoulder survey
	Vector4(.028,.044,-.076,.027), # Lumawing: hover correction
	Vector4(-.073,-.058,.012,-.008), # Silt strider: probe
	Vector4(.046,.018,-.081,.009), # Ash roller: unfurl
	Vector4(.018,-.082,.047,.012), # Glintweaver: lateral glance
	Vector4(-.096,.019,.008,-.014), # Sail crest: graze
	Vector4(.065,-.029,-.022,-.018), # Mire skipper: settle
	Vector4(-.088,.046,.019,.004), # Crown mantis: bow
	Vector4(.035,-.016,.038,-.012), # Rust dredger: shell shift
	Vector4(.041,-.031,.085,.032), # Lantern moth: flutter
	Vector4(-.057,.083,-.026,.013), # Frost finch: preen
	Vector4(.021,-.046,-.092,.025), # Tide manta: bank
	Vector4(.069,.070,.018,.014), # Cinder kestrel: survey
	Vector4(.025,.015,.031,.052), # Vesper jelly: slow pulse
	Vector4(.084,.012,-.010,-.022), # Shard tortoise: withdraw
	Vector4(-.037,-.051,.072,.007), # Needle wyrm: coil
	Vector4(.076,.039,-.034,.018), # Veil runner: light stretch
	Vector4(-.083,-.074,.013,-.005), # Ridge antler: nod
	Vector4(-.025,.037,.094,.039), # Orchid siphon: sway
]
const ROAM_RADIUS := 13.0
const TERRITORY_RADIUS := 27.0
const LEASH := 34.0
const PROVOKED_TIME := 14.0
const WATER_CUTOFF := -2.62
# Existing behavior countdowns also time the visual gather and release.
const TERRITORIAL_TELL_SECONDS := .42
const DEFENSIVE_TELL_SECONDS := .55
# z translation, y compression, pitch. Only presentation uses these.
const GROUNDED_TELLS := {
	Species.Gait.GRAZE: [Vector3(.087,-.030,-.15),Vector3(-.20,.024,.18)],
	Species.Gait.SCUTTLE: [Vector3(.075,-.033,-.13),Vector3(-.155,.012,.15)],
	Species.Gait.STALK: [Vector3(.10,-.055,-.16),Vector3(-.24,.044,.25)],
	Species.Gait.UNDULATE: [Vector3(.10,.038,-.18),Vector3(-.21,.023,.11)],
}
const DREDGER_TELL := [Vector3(.061,-.026,-.081),Vector3(-.126,.006,.085)]
const WYRM_TELL := [Vector3(.15,.026,-.20),Vector3(-.265,.031,.16)]
const ROOF_GUARD_MASK := 16
const SCAN_DIRECTIONS := [0.0, .45, -.45, .94, -.94, 1.55, -1.55, 2.45, -2.45]
static var _meshes: Dictionary = {}
static var _paint: Material
static var _species_paints: Dictionary = {}
static var _emitter: Material
var species := TERRITORIAL
var _temperament := TERRITORIAL
var _gait := -1
var _height := 1.42
var _radius := .53
var _speed := 5.55
var _body_heave := .054
var _stride := 1.01
var species_name := "EMBERBACK"
var home := Vector3.ZERO
var max_health := 105.0
var health := 105.0
var enabled := true
var behavior_state := State.ROAM
var player: Node3D
var _is_configured := false
var _simulating := true
var _habitat_paused := false
var _defeat_tween: Tween
var _provoked := 0.0
var _flee := 0.0
var _alert_time := 0.0
var _alert_point := Vector3.ZERO
var _windup := 0.0
var _cooldown := 0.0
var _sense_at := 0.0
var _visible := false
var _steer_at := 0.0
var _steer := Vector3.ZERO
var _roam_pick := 0
var _roam_at := 0.0
var _roam_target := Vector3.ZERO
var _phase := 0.0
# Integrate the visual wing cadence instead of multiplying an accumulated clock by changing rates.
var _wing_phase := 0.0
var _wing_secondary_phase := 0.0
var _visual_glide_rate := -1.0
var _crawl_phase := 0.0
var _idle_phase := 0.0
var _idle_break_phase := 0.0
var _stride_phase := 0.0
var _grazer_foley_delay := 0.0
var _wing_foley_delay := 0.0
var _moving_mix := 0.0
var _alert_mix := 0.0
var _ember_strike_pose := 0.0
var _ember_motion_speed := 0.0
var _mire_stride_speed := 0.0
var _ground_tell_pose := Vector3.ZERO
var _ground_landing := 0.0
var _weaver_run_mix := 0.0
var _weaver_travel := Vector2(0,-1)
var _weaver_bank := 0.0
var _weaver_brake := 0.0
var _weaver_speed := 0.0
var _weaver_attack_pose := Vector3.ZERO
var _kestrel_clearance_at := 0.0
var _kestrel_flanks := Vector2.ZERO
var _kestrel_fold := Vector2.ZERO
var _kestrel_strike_pose := Vector3.ZERO
var _dredger_run_mix := 0.0
var _dredger_shell_up := Vector3.UP
var _glide := 0.0
var _leg_chains: Array = []
var _skeleton: Skeleton3D
var _rig: Node3D
var _signal_mesh: MeshInstance3D
var _limbs: Array[MeshInstance3D] = []

func _configure_profile(kind: int) -> void:
	_mire_stride_speed = 0.0
	_visual_glide_rate = -1.0
	species = clampi(kind,TERRITORIAL,Species.FIRST+Species.ROWS.size()-1)
	if species<Species.FIRST:
		species_name = SPECIES_NAMES[species]
		_temperament = species
		_gait = -1
		_height = HEIGHTS[species]
		_radius = RADII[species]
		_speed = MOVE_SPEED[species]
		_body_heave = BODY_HEAVE[species]
		_stride = STRIDE[mini(species,STRIDE.size()-1)]
		max_health = HEALTH[species]
	else:
		var data := Species.info(species)
		species_name = data[0]
		_temperament = data[1]
		_gait = data[2]
		_height = maxf(float(data[4])+.14,float(data[3])*1.35)
		_radius = minf(float(data[3])*.86,_height*.46)
		_speed = data[8]
		_body_heave = .030 if _gait!=Species.Gait.BOUND else .13
		_stride = clampf(float(data[5])*.71,.63,1.24)
		max_health = data[7]

func configure(kind: int, where: Vector3, actor: Node3D) -> void:
	# Can be called before insertion; the saved home is in world coordinates.
	ContactFX.clear_actor(self)
	_grazer_foley_delay = 0.0
	_wing_foley_delay = 0.0
	_configure_profile(kind)
	home = where
	player = actor
	_is_configured = true
	if is_node_ready():
		_assemble()

func prepare_preview(kind: int) -> void:
	# Deliberately no habitat, collision shapes, or encounter simulation.
	_configure_profile(kind)
	_phase = fposmod(float(species)*1.31,TAU)
	_wing_phase = _phase
	_wing_secondary_phase = _phase*.31
	_crawl_phase = _phase*(.59 if species==4 else .85)*float(Species.idle_profile(species)[0])*float(Species.motion_profile(species)[3])
	_idle_phase = fposmod(float(species)*2.39996,TAU)
	_idle_break_phase=fposmod(float(species)*1.618,TAU)

func preview_idle(delta: float, _variant: int = 0) -> void:
	if not is_instance_valid(_rig) or not is_finite(delta) or delta<=0.0:
		return
	# Detail exhibits should run at their authored idle cadence even at
	# 10–20 FPS. Substep bounded elapsed time instead of discarding every
	# frame above 50 ms; do not replay an entire pause or stall.
	var remaining := minf(delta,.25)
	while remaining>.000001:
		var step := minf(remaining,.05)
		_update_rig(step,0.0)
		remaining-=step

func _ready() -> void:
	set_process(false)
	collision_layer = 2
	collision_mask = 1 | ROOF_GUARD_MASK
	floor_snap_length = .22
	floor_max_angle = deg_to_rad(44.0)
	if _is_configured:
		_assemble()
	else:
		set_physics_process(false)

func _assemble() -> void:
	if is_instance_valid(_rig):
		return
	global_position = home
	global_rotation.y = fposmod(home.x*.17+home.z*.39,TAU)
	_phase = fposmod(home.x*.21+home.z*.55,TAU)
	_wing_phase = _phase
	_wing_secondary_phase = _phase*.31
	_crawl_phase = _phase*(.59 if species==4 else .85)*float(Species.idle_profile(species)[0])*float(Species.motion_profile(species)[3])
	_idle_phase = fposmod(_phase+float(species)*2.39996,TAU)
	_idle_break_phase=fposmod(_phase+float(species)*1.618,TAU)
	_stride_phase = _phase/TAU
	_roam_target = home
	_roam_at = 0.1+fposmod(home.x*.13+home.z*.25,1.2)
	_sense_at = fposmod(home.x*.037+home.z*.052,.21)
	health = max_health
	var fit := CollisionShape3D.new()
	var hull := CapsuleShape3D.new()
	hull.height = _height
	hull.radius = _radius
	fit.shape = hull
	fit.position = Vector3.UP*(hull.height*.5)
	add_child(fit)
	# Match the projecting head and rump to the lofted anatomy. Do not put a
	# single oversized box across empty spaces between legs, tail or wings.
	if species == TERRITORIAL:
		_add_body_lobe(Vector3(0,.60,-.58),.26)
		_add_body_lobe(Vector3(0,.81,.59),.32)
	elif species == DEFENSIVE:
		_add_body_lobe(Vector3(0,.66,-.89),.35)
		_add_body_lobe(Vector3(0,.78,.68),.37)
	elif species==PASSIVE:
		_add_body_lobe(Vector3(0,.65,-.36),.13)
	else:
		var body_length := float(Species.info(species)[5])
		var lobe := _radius*.80
		for direction in [-1.0,1.0]:
			_add_body_lobe(Vector3(0,_height*.46,direction*body_length*.26),lobe)
	_build_visual()
	# These groups exist only for fauna-specific queries, not ordinary squad logic.
	add_to_group(&"basin_fauna")
	set_physics_process(enabled and _simulating and not _habitat_paused)

func _add_body_lobe(at: Vector3, radius: float) -> void:
	var fit := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	fit.shape = sphere
	fit.position = at
	add_child(fit)

func set_simulating(value: bool) -> void:
	if _simulating==value:
		return
	_simulating = value
	if is_node_ready() and _is_configured:
		set_physics_process(enabled and value and not _habitat_paused)
	if not value:
		set_process(false)
		velocity = Vector3.ZERO
		_windup = 0.0
		_visible = false
		_sense_at = 0.0

func set_habitat_paused(value: bool) -> void:
	if _habitat_paused==value:
		return
	_habitat_paused = value
	if value:
		set_process(false)
	if is_node_ready() and _is_configured:
		set_physics_process(enabled and _simulating and not value)
	if _defeat_tween!=null and _defeat_tween.is_valid():
		if value:
			_defeat_tween.pause()
		else:
			_defeat_tween.play()

func aim_point() -> Vector3:
	return global_position+Vector3.UP*(_height*.62)

# Ambient creatures do not count as combatants until they actively
# pursue or attack. Standard sidearm balance stays separate from hunting.
func is_active_hostile() -> bool:
	return enabled and _is_configured and not _habitat_paused and _temperament!=PASSIVE 		and behavior_state in [State.CHASE,State.WINDUP]

func take_damage(amount: float) -> void:
	if not enabled or not _is_configured or _habitat_paused or amount<=0.0:
		return
	var cue := player.global_position if _target_available() else aim_point()
	react_to_disturbance(cue,true)
	disturbed.emit(cue,true)
	health = maxf(0.0,health-amount)
	ContactFX.hit(self,aim_point(),health<=0.0,_radius*1.9)
	if health<=0.0:
		var carry := Vector3.ZERO
		if is_on_floor() and not _leg_chains.is_empty() and species!=RUST_DREDGER:
			# Keep what actually moved, not the intended heading: pursuit can
			# face forward while footing sends the rig along a slope or bank.
			var resolved := get_real_velocity().slide(get_floor_normal())
			if resolved.length_squared()>.36:
				var stride_carry := clampf(_radius*.51,.10,.16)
				carry = (global_basis.inverse()*resolved*.068).limit_length(stride_carry)
		enabled = false
		behavior_state = State.DOWN
		velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		set_physics_process(false)
		set_process(false)
		defeated.emit()
		if is_instance_valid(_rig) and not is_queued_for_deletion():
			_defeat_tween = create_tween().set_parallel(true)
			if species in [RUST_DREDGER,CINDER_KESTREL]:
				_animate_species_defeat()
			else:
				_animate_ordinary_defeat(carry)
			_defeat_tween.chain().tween_callback(hide).set_delay(DOWNED_VISUAL_HOLD_SECONDS)
		return
# Layer onto the actual pose at defeat, not a canonical rest pose. This is
# render-only; the actor has already stopped, emitted defeat, and dropped
# its collision. The original .42-second settle leads into the longer visual hold.
# A compact set of true mesh extrema, not a collider that could change
# hit detection. Cache the sample on the shared mesh; each leaf keeps its
# live skin weights so a tucked foot can support the belly when it lands.
func _defeat_support_points() -> Array:
	var result := []
	for node in _rig.get_children():
		if not node is MeshInstance3D or node==_signal_mesh:
			continue
		var mesh: Mesh = node.mesh
		if not mesh.has_meta(&"defeat_witnesses"):
			var arrays := mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var samples: Dictionary = {}
			var bones: PackedInt32Array = [] if node.skin==null else arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = [] if node.skin==null else arrays[Mesh.ARRAY_WEIGHTS]
			var floor_basis := [Vector3.UP,Vector3(-.65,1,0),Vector3(.65,1,0),Vector3(0,1,-.7),Vector3(0,1,.7)]
			for i in points.size():
				var bone := -1 if bones.is_empty() else bones[i*4+int(weights[i*4+1]>.51)]
				for j in floor_basis.size():
					var tilt: Vector3 = floor_basis[j]
					var key := Vector2i(bone,j)
					var previous: int = samples.get(key,-1)
					if previous<0 or points[i].dot(tilt)<points[previous].dot(tilt):
						samples[key]=i
			var list := []
			for i: int in samples.values():
				if bones.is_empty():
					list.append([points[i],-1,-1,0.0])
				else:
					list.append([points[i],bones[4*i],bones[4*i+1],weights[4*i+1]])
			mesh.set_meta(&"defeat_witnesses",list)
		result.append([node,mesh.get_meta(&"defeat_witnesses")])
	return result

func _defeat_support_depth(samples: Array, normal: Vector3) -> float:
	var floor := INF
	var skin: Array[Transform3D] = []
	if is_instance_valid(_skeleton):
		for i in _skeleton.get_bone_count():
			skin.append(_skeleton.get_bone_global_pose(i)*_skeleton.get_bone_global_rest(i).affine_inverse())
	for entry: Array in samples:
		var member: Node3D = entry[0]
		var basis := _rig.transform*member.transform
		for sample: Array in entry[1]:
			var point: Vector3 = sample[0]
			if int(sample[1])>=0:
				point = (skin[int(sample[1])]*point).lerp(skin[int(sample[2])]*point,float(sample[3]))
			floor=minf(floor,(basis*point).dot(normal))
	return floor

func _raise_defeat_support(t: float,support: Array) -> void:
	var normal: Vector3 = support[1]
	var depth := _defeat_support_depth(support[0],normal)
	if is_finite(depth):
		var safe := lerpf(minf(-.025,float(support[2])),-.025,smoothstep(0.0,.40,t))
		# Ordinary grass and slope seams should not swallow the silhouette.
		# Cap compensation so authored animation never jumps into the air.
		var raise := clampf((safe-depth)/maxf(.7,normal.y),0.0,.38*smoothstep(0.0,.32,t))
		_rig.position.y += raise

func _animate_ordinary_defeat(carry: Vector3) -> void:
	var start := _rig.transform
	var witnesses := _defeat_support_points()
	var floor := global_basis.inverse()*get_floor_normal() if is_on_floor() else Vector3.UP
	var support := [witnesses,floor,_defeat_support_depth(witnesses,floor)]
	if _leg_chains.is_empty():
		var appendages: Array[Vector3] = []
		for limb in _limbs:
			appendages.append(limb.rotation)
		_defeat_tween.tween_method(_pose_soft_defeat.bind(start,appendages,support),0.0,1.0,.42)
		return
	# Ground patterns carry weight differently: a tall grazer first catches
	# its fall, a stalker folds at the shoulders, a bounder compresses on
	# the forelegs, and scuttlers lose alternating pairs under the shell.
	var profile := Vector4(.23,.31,.55,.16) # sink, roll, first movement, pair lag
	match _gait:
		Species.Gait.GRAZE: profile = Vector4(.27,.22,.61,.20)
		Species.Gait.STALK: profile = Vector4(.31,.30,.47,.15)
		Species.Gait.BOUND: profile = Vector4(.19,.21,.34,.19)
		Species.Gait.SCUTTLE: profile = Vector4(.18,.23,.35,.12)
	var live: Array[Quaternion] = []
	var settled: Array[Quaternion] = []
	for i in _skeleton.get_bone_count():
		live.append(_skeleton.get_bone_pose_rotation(i))
	for j in _leg_chains.size():
		var chain: Array = _leg_chains[j]
		var foot: Vector3 = chain[2]
		foot.x *= .74 if _gait==Species.Gait.GRAZE else .64
		foot.z *= .82 if _gait==Species.Gait.BOUND else .72
		foot.y += profile.x*(1.42 if _gait==Species.Gait.GRAZE else .85)
		_pose_leg(j,foot)
	for i in live.size():
		settled.append(_skeleton.get_bone_pose_rotation(i))
		_skeleton.set_bone_pose_rotation(i,live[i])
	_defeat_tween.tween_method(_pose_ground_defeat.bind(start,live,settled,profile,support,carry),0.0,1.0,.42)

func _pose_ground_defeat(t: float,start: Transform3D,live: Array[Quaternion],
		settled: Array[Quaternion],profile: Vector4,support: Array,carry: Vector3) -> void:
	var soften := smoothstep(.0,profile.z*.70,t)
	var weight := smoothstep(profile.z*.40,.96,t)
	var angles := start.basis.get_euler()
	var side := -1.0 if species%2==0 else 1.0
	var catch_load := soften*(1.0-weight)
	# The visible shell spends its last little bit of momentum early, then
	# sits on the same folded support pose with no continuing slide.
	var settle := 1.0 - pow(1.0 - clampf(t/.67,0.0,1.0),3.0)
	_rig.position = start.origin+Vector3(side*.055*weight,-profile.x*weight,.055*weight-.066*catch_load)+carry*settle
	var pitch := .10 if _gait==Species.Gait.GRAZE else .21
	_rig.rotation = angles+Vector3(pitch*weight-.13*catch_load,side*.10*weight,side*(profile.y*weight-.045*catch_load))
	var catch_lean := sin(PI * smoothstep(0.0,.58,t))*.42
	_rig.rotation += Vector3(carry.z,0.0,-carry.x)*catch_lean
	for i in _leg_chains.size():
		var chain: Array = _leg_chains[i]
		var bias := .0 if float(chain[0].z)<0.0 else profile.w
		bias += .048 if float(chain[3])==side else 0.0
		var fold := smoothstep(bias,.73+bias,t)
		for j in 2:
			var index := i*2+j
			_skeleton.set_bone_pose_rotation(index,live[index].slerp(settled[index],fold))
	_raise_defeat_support(t,support)

func _pose_soft_defeat(t: float,start: Transform3D,appendages: Array[Vector3],support: Array) -> void:
	var angles := start.basis.get_euler()
	var side := -1.0 if species%2==0 else 1.0
	if _gait==Species.Gait.UNDULATE:
		var brace := sin(PI*smoothstep(.0,.66,t))
		var coil := smoothstep(.13,.98,t)
		var heavy := species==4
		_rig.position = start.origin+Vector3(side*.073*coil,-.09*coil,.085*coil)
		_rig.rotation = Vector3(angles.x+.13*coil,angles.y+side*.20*coil,lerpf(angles.z,side*(.15 if heavy else .19),coil))
		for i in appendages.size():
			var fold := smoothstep(.11+float(i)*.12,.76+float(i)*.11,t)
			_limbs[i].rotation = appendages[i]+Vector3(.14+float(i)*.047,side*.34,side*.16)*fold
			_limbs[i].rotation.z += side*.15*brace*(1.0-fold)
		_raise_defeat_support(t,support)
		return
	var hover := _gait==Species.Gait.HOVER or species==PASSIVE
	var flutter := sin(PI*smoothstep(0.0,.59,t))
	var drop := smoothstep(.07 if hover else .17,.95,t)
	_rig.position = start.origin.lerp(Vector3(start.origin.x+side*.075,.015,start.origin.z-(.09 if hover else .26)),drop)
	_rig.rotation = angles+Vector3(.23*drop-.12*flutter,side*.13*drop,side*(.36*drop+.11*flutter))
	for i in appendages.size():
		var wing := -1.0 if i%2==0 else 1.0
		var lag := float(i >> 1)*.08+(.045 if wing==side else 0.0)
		var fold := smoothstep(.19+lag,.85+lag,t)
		var rest := Vector3(-.12,-wing*(.87 if hover else 1.03),wing*(.20 if hover else .31))
		_limbs[i].rotation = appendages[i].lerp(rest,fold)
		_limbs[i].rotation.z += wing*.30*flutter*(1.0-fold)
	_raise_defeat_support(t,support)

func _animate_species_defeat() -> void:
	var start_position := _rig.position
	var start_rotation := _rig.rotation
	var support: Array = []
	if is_on_floor():
		var floor := global_basis.inverse()*get_floor_normal()
		var witnesses := _defeat_support_points()
		support = [witnesses,floor,_defeat_support_depth(witnesses,floor)]
	if species==CINDER_KESTREL:
		var wing_start: Array[Vector3] = [_limbs[0].rotation,_limbs[1].rotation]
		_defeat_tween.tween_method(_pose_kestrel_defeat.bind(start_position,start_rotation,wing_start,support),0.0,1.0,.42)
	else:
		var opened: Array[Quaternion] = []
		var tucked: Array[Quaternion] = []
		for i in _skeleton.get_bone_count():
			opened.append(_skeleton.get_bone_pose_rotation(i))
		for i in _leg_chains.size():
			var chain: Array = _leg_chains[i]
			var foot: Vector3 = chain[2]
			foot.x *= .67
			foot.z *= .77
			foot.y += .29
			_pose_leg(i,foot)
		for i in opened.size():
			tucked.append(_skeleton.get_bone_pose_rotation(i))
			_skeleton.set_bone_pose_rotation(i,opened[i])
		_defeat_tween.tween_method(_pose_dredger_defeat.bind(start_position,start_rotation,opened,tucked,support),0.0,1.0,.42)

func _pose_kestrel_defeat(t: float,start: Vector3,angles: Vector3,wings: Array[Vector3],support: Array) -> void:
	var drop := smoothstep(.08,.88,t)
	var open := sin(smoothstep(0.0,.49,t)*PI)*(1.0-drop)
	var tuck := smoothstep(.24,.95,t)
	_rig.position = start.lerp(Vector3(0.0,-.08,-.12),drop)
	_rig.rotation = angles.lerp(Vector3(.36,angles.y,.46),drop)
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		_limbs[i].rotation = wings[i].lerp(Vector3(-.20,-side*1.34,side*.31),tuck)
		_limbs[i].rotation.z += side*.49*open
	if not support.is_empty():
		_raise_defeat_support(t,support)

func _pose_dredger_defeat(t: float,start: Vector3,angles: Vector3,opened: Array[Quaternion],tucked: Array[Quaternion],support: Array) -> void:
	var sink := smoothstep(.14,.97,t)
	_rig.position = start.lerp(Vector3(0.0,-.22,.08),sink)
	_rig.rotation = angles.lerp(Vector3(.21,angles.y-.13,.17),sink)
	for i in opened.size():
		# Front pairs catch the mass first; the rear legs fold after.
		var bank := float(i >> 2)*.08
		var fold := smoothstep(bank,.83+bank,t)
		_skeleton.set_bone_pose_rotation(i,opened[i].slerp(tucked[i],fold))
	if not support.is_empty():
		_raise_defeat_support(t,support)

func react_to_disturbance(point: Vector3, hit_or_pack_alert: bool) -> void:
	if not enabled or not _is_configured or _habitat_paused or not point.is_finite():
		return
	_alert_time = maxf(_alert_time,2.6)
	_alert_point = point
	_sense_at = 0.0
	if _temperament==PASSIVE:
		_flee = maxf(_flee,4.2)
		_steer_at = 0.0
	elif _temperament==DEFENSIVE and hit_or_pack_alert:
		_provoked = PROVOKED_TIME


func _target_available() -> bool:
	if not is_instance_valid(player) or not player is CollisionObject3D or not player.is_inside_tree():
		return false
	var hp: Variant = player.get(&"health")
	var moving: Variant = player.get(&"active")
	return (hp==null or float(hp)>0.0) and (moving==null or moving==true)

func _target_center() -> Vector3:
	return player.global_position+Vector3.UP*(.56 if player.get(&"is_crouched")==true else .88)

func _sees_target() -> bool:
	if not _target_available():
		return false
	var eye := aim_point()
	var target := _target_center()
	if absf(target.y-eye.y)>4.5:
		return false
	var query := PhysicsRayQueryParameters3D.create(eye,target,1,[get_rid()])
	query.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(query).get("collider")==player

func _physics_process(delta: float) -> void:
	if not enabled or not _is_configured:
		return
	_provoked = maxf(0.0,_provoked-delta)
	_flee = maxf(0.0,_flee-delta)
	_alert_time = maxf(0.0,_alert_time-delta)
	_cooldown = maxf(0.0,_cooldown-delta)
	_sense_at -= delta
	var actor_near := _target_available()
	var offset := player.global_position-global_position if actor_near else Vector3.ZERO
	var vertical := absf(offset.y)
	offset.y = 0.0
	var distance := offset.length() if actor_near else INF
	var from_home := global_position-home
	from_home.y = 0.0
	var territory := from_home.length()
	var sense_limit := (10.0 if _temperament==PASSIVE else TERRITORY_RADIUS)
	if not actor_near or distance>sense_limit or vertical>5.0:
		_visible = false
	elif _sense_at<=0.0:
		_sense_at = .16+fposmod(home.x*.06+home.z*.04,.10)
		_visible = _sees_target()
	var intent := Vector3.ZERO
	var heading := Vector3.ZERO
	var speed := 2.0
	if territory>LEASH:
		behavior_state = State.RETURN
		intent = -from_home.normalized()
		speed = 3.15
		_windup = 0.0
	elif _temperament==PASSIVE and actor_near and ((_visible and distance<7.8) or _flee>0.0):
		behavior_state = State.FLEE
		var from_alert := global_position-_alert_point
		from_alert.y = 0.0
		intent = from_alert.normalized() if _flee>0.0 and not _visible else -offset.normalized()
		if intent.is_zero_approx():
			intent = global_basis.z
		# Bend away from the threat into the home tangent when near the limit.
		var outward := from_home.normalized()
		if territory>LEASH-5.0 and intent.dot(outward)>.12:
			intent = (intent-outward*maxf(.45,intent.dot(outward)+.2)).normalized()
		speed = _speed
	elif _temperament!=PASSIVE and actor_near and _visible and (_temperament==TERRITORIAL or _provoked>0.0) and distance<sense_limit:
		var direction := offset.normalized()
		if behavior_state not in [State.CHASE,State.WINDUP]:
			disturbed.emit(player.global_position,false)
		heading = direction
		var reach := 2.05 if _temperament==DEFENSIVE else 2.45
		if _windup>0.0:
			behavior_state = State.WINDUP
			_windup = maxf(0.0,_windup-delta)
			if _windup<=0.0:
				# The target may dodge or duck behind real cover during a telegraph.
				if distance<=reach and vertical<1.2 and _sees_target() and Awareness.consume_wildlife_strike(self,player):
					var damage := 12.0 if _temperament==TERRITORIAL else 8.0
					if player.has_method(&"take_damage_from"):
						player.call(&"take_damage_from",damage,global_position)
					elif player.has_method(&"take_damage"):
						player.call(&"take_damage",damage)
				_cooldown = 1.45 if _temperament==TERRITORIAL else 1.85
		elif distance<reach*.93 and vertical<1.05 and _cooldown<=0.0 and not Awareness.fire_wave_recovering(player):
			behavior_state = State.WINDUP
			_windup = _tell_duration()
		else:
			behavior_state = State.CHASE
			if distance>reach*.79:
				intent = direction
				speed = _speed
	elif _alert_time>0.0:
		behavior_state = State.ALERT
		_windup = 0.0
		heading = _alert_point-global_position
		heading.y = 0.0
	else:
		_windup = 0.0
		if territory>ROAM_RADIUS*1.55:
			behavior_state = State.RETURN
			intent = -from_home.normalized()
			speed = 3.15
		else:
			behavior_state = State.ROAM
			_roam_at -= delta
			if _roam_at<=0.0:
				_roam_pick += 1
				var angle := fposmod(home.x*.085+home.z*.049+float(_roam_pick)*2.39996,TAU)
				var radius := (0.31+fposmod(float(_roam_pick)*.171,.69))*ROAM_RADIUS
				_roam_target = home+Vector3(cos(angle),0,sin(angle))*radius
				_roam_at = 4.6+fposmod(float(_roam_pick)*.77,2.7)
				_steer_at = 0.0
			intent = _roam_target-global_position
			intent.y = 0.0
			if intent.length_squared()<1.2:
				intent = Vector3.ZERO
			else:
				intent = intent.normalized()
	if species==CINDER_KESTREL:
		_kestrel_clearance_at -= delta
		if _kestrel_clearance_at <= 0.0:
			_kestrel_clearance_at = .17
			_kestrel_flanks = _sample_kestrel_flanks()
		if behavior_state in [State.ROAM,State.RETURN]:
			intent = _kestrel_skirt_wall(intent)
	if not intent.is_zero_approx():
		intent = _safe_step(intent,delta)
	else:
		_steer_at = 0.0
	if heading.is_zero_approx():
		heading = intent
	if heading.length_squared()>.07:
		global_rotation.y = lerp_angle(global_rotation.y,atan2(-heading.x,-heading.z),1.0-exp(-11.0*delta))
	var wanted := intent*speed
	velocity.x = move_toward(velocity.x,wanted.x,20.0*delta)
	velocity.z = move_toward(velocity.z,wanted.z,20.0*delta)
	var drift := Vector3(velocity.x,0.0,velocity.z)
	if is_on_floor() and drift.length_squared()>1.30:
		# The cached preferred direction can turn before the moving body
		# has actually braked. Protect the current drift as well, rather
		# than coasting over the edge while resolving that turn.
		var brake_look := .38+minf(.78,drift.length()*.12)
		if not _has_footing(global_position+drift.normalized()*brake_look):
			velocity.x = 0.0
			velocity.z = 0.0
			_steer_at = 0.0
	var was_supported := is_on_floor()
	velocity.y = -.22 if was_supported else maxf(-21.0,velocity.y-18.0*delta)
	var approach_y := velocity.y
	move_and_slide()
	if not was_supported and is_on_floor() and not Species.flight(_gait) and species!=PASSIVE:
		# A transition from downward travel to actual terrain contact, not
		# the ordinary ground snap. No body/collider displacement from the pose.
		_ground_landing = maxf(_ground_landing,smoothstep(2.8,8.6,-approach_y))
	var traveled := get_position_delta()
	var speed_now := Vector2(traveled.x,traveled.z).length()/maxf(0.001,delta)
	var direction := Vector2(0,-1)
	if species==GLINTWEAVER and speed_now>.12:
		# During pursuit the body can face its focus while sliding around
		# terrain. Drive the feet from resolved travel, not that facing.
		var local := global_basis.inverse()*traveled
		direction = Vector2(local.x,local.z).normalized()
	# A genuinely stationary, unalerted animal has no foot contacts to
	# follow from tick to tick. Present its idle at the display rate (60 Hz
	# physics repeated every other frame on a 120 Hz desktop). Moving, alert
	# and defeated poses still use their original physics or tween clocks.
	var rendered_idle := behavior_state==State.ROAM and _alert_time<=0.0 and speed_now<=.06
	set_process(rendered_idle)
	_grazer_foley_delay = maxf(0.0,_grazer_foley_delay-delta)
	if not rendered_idle:
		# Only the live, grounded step path can emit sound; the museum
		# specimens and render-only idle updates do not call this path.
		var hear_hooves := _gait==Species.Gait.GRAZE and distance<=14.0 and vertical<=4.0 \
			and was_supported and is_on_floor() and speed_now>.45 and _grazer_foley_delay<=0.0
		var previous_wing_phase := _wing_phase
		_update_rig(delta,speed_now,direction,hear_hooves)
		if species in [PASSIVE,TIDE_MANTA,LANTERN_MOTH]:
			_wing_foley_delay = maxf(0.0,_wing_foley_delay-delta)
			if distance<=WING_FOLEY_RANGE and vertical<=5.0 and speed_now>.45 and _glide<.58:
				_play_wing_downstroke(previous_wing_phase)

func _play_wing_downstroke(previous: float) -> void:
	# The lead wing's sinusoid crosses the midline on its downstroke.
	# Compare phase buckets rather than issuing a sound on a free-running timer.
	if _wing_foley_delay>0.0 or floori((previous+PI)/TAU)==floori((_wing_phase+PI)/TAU) \
		or fposmod(_wing_phase,TAU)<PI or get_tree().get_node_count_in_group(&"basin_wing_foley")>=1:
		return
	var source := _rig.global_position
	if _foley_screened(source):
		return
	_wing_foley_delay = .34
	var manta := species==TIDE_MANTA
	var moth := species==LANTERN_MOTH
	# Share the preloaded membrane sample and voice cap. The small moth
	# has a softer, higher flutter without growing the effects bank.
	var voice := Foley.spatial(self,&"wing_rustle",source,-33.0 if moth else (-26.0 if manta else -29.0),WING_FOLEY_RANGE)
	if voice!=null:
		# A wing rustle travels with its flyer while it plays. Unlike a
		# hoof contact, it shouldn't stay at the original world position.
		var origin := to_local(source)
		voice.top_level = false
		voice.position = origin
		voice.add_to_group(&"basin_wing_foley")
		voice.unit_size = 2.3 if moth else 3.3
		voice.pitch_scale = 1.38 if moth else (.78 if manta else 1.13)

func _foley_screened(source: Vector3) -> bool:
	if not is_instance_valid(player):
		return true
	var excluded: Array[RID] = [get_rid()]
	if player is CollisionObject3D:
		excluded.append((player as CollisionObject3D).get_rid())
	var ear := player.global_position+Vector3.UP*.82
	var sight := PhysicsRayQueryParameters3D.create(ear,source,1,excluded)
	return not get_world_3d().direct_space_state.intersect_ray(sight).is_empty()

func _play_grazer_hoof(point: Vector3) -> void:
	# Keep at most two small incidental voices, below warnings and impacts.
	_grazer_foley_delay = .26
	if get_tree().get_node_count_in_group(&"basin_grazer_foley")>=2:
		return
	var source := to_global(point)
	# Rise slightly above the contact for the ray so the hoof's own
	# floor or a shallow slope cannot mask its open-air sound.
	if _foley_screened(source+Vector3.UP*.18):
		return
	var floor_hit: KinematicCollision3D
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_normal().dot(Vector3.UP)>=cos(floor_max_angle+.01):
			floor_hit = hit
			break
	var cue := &"grit"
	if floor_hit!=null and is_instance_valid(floor_hit.get_collider()):
		cue = Foley.surface(floor_hit.get_collider())
	var voice := Foley.spatial(self,cue,source,-29.0 if species==6 else -26.0,14.0)
	if voice!=null:
		voice.add_to_group(&"basin_grazer_foley")
		voice.unit_size = 2.5
		# The broad Sail Crest steps softly, while the heavier Shard
		# Tortoise has a lower contact pitch than the tall Ridge Antler.
		voice.pitch_scale = 1.02 if species==18 else (.80 if species==15 else .94)

func _process(delta: float) -> void:
	if not enabled or not is_physics_processing() or not _simulating or _habitat_paused:
		set_process(false)
		return
	# Reuse the real actor's bounded visual stepping. A stalled desktop
	# frame doesn't replay the entire interruption in a single jump.
	preview_idle(delta)

func _sample_kestrel_flanks() -> Vector2:
	# A wide bird can clear a center ray and still clip a wing into rock.
	# Two short probes per 0.17 s, on this species only, above its hull.
	var at := global_position + Vector3.UP*.72
	var right := global_basis.x.normalized()
	var physics := get_world_3d().direct_space_state
	var omit: Array[RID] = [get_rid()]
	if player is CollisionObject3D:
		omit.append((player as CollisionObject3D).get_rid())
	var blocking := Vector2.ZERO
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		var query := PhysicsRayQueryParameters3D.create(at,at+right*side*1.49,1|ROOF_GUARD_MASK,omit)
		var hit := physics.intersect_ray(query)
		if not hit.is_empty():
			blocking[i] = 1.0-smoothstep(.35,1.49,at.distance_to(Vector3(hit.position)))
	return blocking

func _kestrel_skirt_wall(wanted: Vector3) -> Vector3:
	if wanted.is_zero_approx():
		return wanted
	var toward_wall := _kestrel_flanks.y-_kestrel_flanks.x
	var normal := global_basis.x.normalized()*signf(toward_wall)
	var pressure := absf(toward_wall)*maxf(0.0,wanted.dot(normal))
	# Bias toward the existing route's tangent only when there is room on
	# the other side. The original slope/obstacle scan still validates it.
	if pressure<.085 or minf(_kestrel_flanks.x,_kestrel_flanks.y)>.55:
		return wanted
	return (wanted-normal*pressure*.66).normalized()

func _safe_step(wanted: Vector3,delta: float) -> Vector3:
	if not is_on_floor():
		return Vector3.ZERO
	_steer_at -= delta
	if _steer_at>0.0 and _steer.dot(wanted)>.77:
		return _steer
	_steer_at = .14
	_steer = Vector3.ZERO
	var at := global_position
	var world := get_world_3d().direct_space_state
	var exclude: Array[RID] = [get_rid()]
	if is_instance_valid(player) and player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())
	for turn: float in SCAN_DIRECTIONS:
		var next := wanted.rotated(Vector3.UP,turn)
		var point := at+next*(1.12+minf(.95,Vector2(velocity.x,velocity.z).length()*.15))
		var front := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.48,point+Vector3.UP*.48,1|ROOF_GUARD_MASK,exclude)
		if not world.intersect_ray(front).is_empty():
			continue
		if not _has_footing(point):
			continue
		_steer = next
		break
	return _steer

func _has_footing(point: Vector3) -> bool:
	var exclude: Array[RID] = [get_rid()]
	if is_instance_valid(player) and player is CollisionObject3D:
		exclude.append((player as CollisionObject3D).get_rid())
	var query := PhysicsRayQueryParameters3D.create(point+Vector3.UP*.95,point-Vector3.UP*.95,1,exclude)
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(query)
	if floor_hit.is_empty() or float(floor_hit.position.y)<WATER_CUTOFF or float(floor_hit.normal.y)<.68:
		return false
	var rise := float(floor_hit.position.y)-global_position.y
	return rise>=-.72 and rise<=.84

func _tell_duration() -> float:
	return TERRITORIAL_TELL_SECONDS if _temperament==TERRITORIAL else DEFENSIVE_TELL_SECONDS

func _ground_tell(delta: float, wind: float) -> Vector3:
	if wind<=0.0 and _ground_tell_pose.length_squared()<.000001:
		_ground_tell_pose = Vector3.ZERO
		return _ground_tell_pose
	var pulses: Array = GROUNDED_TELLS.get(_gait,GROUNDED_TELLS[Species.Gait.GRAZE])
	if species==RUST_DREDGER:
		pulses = DREDGER_TELL
	elif _gait==Species.Gait.UNDULATE and species!=4:
		pulses = WYRM_TELL
	var load := smoothstep(.01,.33,wind)*(1.0-smoothstep(.46,.79,wind))
	var release := smoothstep(.57,.98,wind)
	var goal: Vector3 = pulses[0]*load+pulses[1]*release
	# Blend on interruptions and completion instead of resetting every joint
	# to a locomotion frame the instant attack permission changes.
	var stiffness := (21.0 if species==RUST_DREDGER else 24.0) if wind>0.0 else (8.5 if species==RUST_DREDGER else 11.0)
	_ground_tell_pose = _ground_tell_pose.lerp(goal,1.0-exp(-stiffness*delta))
	return _ground_tell_pose

func _update_rig(delta: float, actual_speed: float, travel: Vector2 = Vector2(0,-1), hear_hooves := false) -> void:
	# Use successful movement, not pursuit intent, to avoid running in place.
	var intensity := smoothstep(.07,1.13,actual_speed)
	_moving_mix = lerpf(_moving_mix,intensity,1.0-exp(-delta*10.0))
	var warn := 1.0 if behavior_state==State.WINDUP else 0.0
	_alert_mix = lerpf(_alert_mix,warn,1.0-exp(-delta*12.0))
	# Passive winged harmonics repeat at 1000 turns. The other authored
	# body waves multiply two-decimal species rates by .67 or .53, so
	# use their exact common period rather than snapping at 128 turns.
	var phase_period := TAU*(1000.0 if species==PASSIVE else 10000.0)
	_phase = fposmod(_phase + delta * (4.1 + actual_speed*1.65),phase_period)
	var strike := clampf(1.0-_windup/_tell_duration(),0.0,1.0)*warn
	_ground_landing *= exp(-delta*9.0)
	var idle_pose := _resting_gesture(delta)
	if species==GLINTWEAVER:
		_pose_glintweaver(actual_speed,delta,idle_pose,travel)
		return
	if species>=Species.FIRST and _leg_chains.is_empty():
		_pose_new_airborne(actual_speed,delta,idle_pose)
		return
	if species==PASSIVE:
		var glide_target := 1.0 if _moving_mix>.54 and sin(_phase*.117+home.x*.17)>.15 else 0.0
		_glide = lerpf(_glide,glide_target,1.0-exp(-delta*4.3))
		var idle_rate := float(Species.idle_profile(species)[0])
		var beat := sin(_advance_wing_phase(delta,(4.1+actual_speed*1.65)*1.42*lerpf(idle_rate,1.0,_moving_mix)))
		_rig.position = Vector3(0,.085+ .41*_moving_mix +.079*beat*(1.0-_glide)+.053*sin(_phase*.43)*_glide+idle_pose.w,0)
		_rig.rotation = Vector3(-.10*_moving_mix+.046*cos(_phase*.58)+idle_pose.x,idle_pose.y,.105*sin(_phase*.38)*_moving_mix+idle_pose.z)
		for i in _limbs.size():
			var side := -1.0 if i%2==0 else 1.0
			var row := float(i >> 1)
			var cycle := _wing_phase-row*.70
			var flex := sin(cycle) + .20*sin(cycle*2.0)
			var flight := lerpf(.43+.43*_moving_mix,.10,_glide)
			_limbs[i].rotation.z = side*(.14+flight*flex)
			_limbs[i].rotation.y = side*(.13*cos(cycle)*(1.0-_glide)-row*.18-.08*_glide)
			_limbs[i].rotation.x = .14*cos(cycle)*flight
		return
	var idle := Species.idle_profile(species)
	var idle_wave := _phase*float(idle[0])
	var rest_mix := (1.0-_moving_mix)*(1.0-_alert_mix)
	var motion := Species.motion_profile(species)
	var dredger := species==RUST_DREDGER
	if dredger:
		_dredger_run_mix = lerpf(_dredger_run_mix,smoothstep(2.18,3.34,actual_speed),1.0-exp(-7.5*delta))
	# Ground snaps can alternate a real walk with a zero-distance frame.
	# Emberback's visual stride length cannot follow those instantaneous
	# samples or eight planted toes change reach at once. Still advance
	# the phase from traveled distance, so a stopped actor does not tread.
	var gait_speed := actual_speed
	if species==TERRITORIAL:
		_ember_motion_speed = lerpf(_ember_motion_speed,actual_speed,1.0-exp(-delta*9.0))
		gait_speed = _ember_motion_speed
		# The one-frame strike completion used to reset the whole shell
		# by 25 cm and 15 degrees on the next behavior tick. Retain only
		# the visual follow-through; the strike timing stays unchanged.
		if warn>0.0:
			_ember_strike_pose = pow(strike,4.0)
		else:
			_ember_strike_pose = move_toward(_ember_strike_pose,0.0,delta*4.0)
		strike = pow(_ember_strike_pose,.25)
	var stride: float = _stride*lerpf(.63,1.08,smoothstep(1.4,5.2,gait_speed))*float(motion[0])
	var previous_stride := _stride_phase
	_stride_phase = fposmod(_stride_phase + actual_speed*delta/stride,1.0)
	if species==MIRE_SKIPPER:
		# The stretch of an ongoing bound eases back as translation slows;
		# its phase still advances only with the original resolved travel.
		_mire_stride_speed = lerpf(_mire_stride_speed,actual_speed,1.0-exp(-9.0*delta))
		stride = _stride*lerpf(.63,1.08,smoothstep(1.4,5.2,_mire_stride_speed))*float(motion[0])
	var gait := TAU*_stride_phase
	var tell := Vector3(-.25*pow(strike,5.0),0,-.13*_alert_mix+.27*pow(strike,4.0)) if species==TERRITORIAL else _ground_tell(delta,strike)
	var compression := (.036 if dredger else .053)*_ground_landing
	var sway := sin(gait)*_moving_mix
	_rig.position = Vector3(sway*(.036 if species==DEFENSIVE else .026),
		float(idle[3])*sin(idle_wave)*rest_mix+float(_body_heave)*sin(gait*2.0)*_moving_mix*float(motion[5])+idle_pose.w+tell.y-compression,
		tell.x)
	_rig.rotation.x = tell.z+.053*_ground_landing + .027*cos(gait*2.0)*_moving_mix+float(idle[1])*sin(idle_wave*.67)*rest_mix+idle_pose.x
	_rig.rotation.y = idle_pose.y
	_rig.rotation.z = sway*(.087 if species==DEFENSIVE else .059)*float(motion[4])+float(idle[2])*sin(idle_wave*.53)*rest_mix+idle_pose.z
	var floor_normal := global_basis.inverse()*get_floor_normal() if is_on_floor() else Vector3.UP
	if dredger:
		# Bank the broad shell with the terrain before solving the original
		# leg targets. Filtering in world space avoids a jump when turning.
		var ground_normal := get_floor_normal() if is_on_floor() else Vector3.UP
		_dredger_shell_up = _dredger_shell_up.slerp(ground_normal,1.0-exp(-12.0*delta)).normalized()
		_rig.position.y -= .076*_dredger_run_mix*_moving_mix
		# Preserve the charging crouch without driving the low front lip
		# through level ground when the authored pitch and heave combine.
		_rig.rotation.x -= .045*_dredger_run_mix*_moving_mix
		_rig.rotation.z += sway*lerpf(.064,-.028,_dredger_run_mix)
		_rig.basis = Basis(Quaternion(Vector3.UP,global_basis.inverse()*_dredger_shell_up))*_rig.basis
	var undo_body := _rig.transform.affine_inverse()
	for i in _leg_chains.size():
		var chain: Array = _leg_chains[i]
		var side: float = chain[3]
		var row: int = chain[4]
		var trotting := smoothstep(2.25,4.5,actual_speed)
		var phase_offset := .50*posmod(row+int(side>0.0),2) + .036*row
		if species==DEFENSIVE:
			var stagger := [.06,.63,.37,.88]
			var diagonal := [.02,.52,.52,.02]
			phase_offset = lerpf(float(stagger[i]),float(diagonal[i]),trotting)
		elif _gait==Species.Gait.BOUND:
			phase_offset = .42*row + .067*int(side>0)
		elif _gait==Species.Gait.STALK:
			phase_offset = .25*row + .50*int(side>0)
		elif _gait==Species.Gait.SCUTTLE:
			phase_offset = .33*row + .50*int(side>0)
		elif _gait==Species.Gait.GRAZE:
			phase_offset = .33*row + .40*int(side>0)
		var phase := fposmod(_stride_phase+phase_offset,1.0)
		var duty := lerpf(.70,.58,trotting) if species==DEFENSIVE else float(motion[2])
		if dredger:
			var support := _dredger_step(i,_stride_phase,_dredger_run_mix)
			phase = support.x
			duty = support.y
		var swing := clampf((phase-duty)/(1.0-duty),0.0,1.0)
		var stance_z := (phase-duty*.5)*stride
		var swing_z := lerpf(duty*stride*.5,-duty*stride*.5,smoothstep(0.0,1.0,swing))
		var lift_scale := (.25 if species==DEFENSIVE else .33) if _gait<0 else (.38 if _gait==Species.Gait.BOUND else .13 if _gait==Species.Gait.SCUTTLE else .21)
		if dredger:
			lift_scale = lerpf(.11,.20,_dredger_run_mix)
		var lift := pow(sin(PI*swing),1.32)*lift_scale*float(motion[1])
		var contact: Vector3 = chain[2]
		contact.z += (stance_z if phase<duty else swing_z)*_moving_mix
		contact.x += side*(lift*.19*_moving_mix + .075*_alert_mix)
		# Project onto the engine's current support plane so plant feet
		# follow the slope without 8 extra physics raycasts per actor.
		contact.y -= clampf((floor_normal.x*contact.x+floor_normal.z*contact.z)/maxf(.69,floor_normal.y),-.36,.36)
		contact.y += lift*_moving_mix
		_pose_leg(i,undo_body*contact)
		if hear_hooves and fposmod(previous_stride+phase_offset,1.0)>phase:
			# The solved visual foot just changed from swing to stance.
			_play_grazer_hoof(contact)
			hear_hooves = false

static func _dredger_step(index: int,cycle: float,run: float) -> Vector2:
	var walk := float(DREDGER_WALK_OFFSETS[index])
	var charge := float(DREDGER_RUN_OFFSETS[index])
	# The three-foot load transfers change order and duty, not just cadence.
	return Vector2(fposmod(cycle+walk+wrapf(charge-walk,-.5,.5)*run,1.0),lerpf(.77,.55,run))

func _weaver_step(index: int, cycle: float, run: float) -> Vector2:
	# At walking speed, the feet ripple front-to-back without landing
	# together. At speed, the creature switches to two offset tripods.
	var phase := fposmod(cycle+float(WEAVER_WALK_OFFSETS[index])
		+ wrapf(float(WEAVER_RUN_OFFSETS[index])-float(WEAVER_WALK_OFFSETS[index]),-.5,.5)*run,1.0)
	var duty := lerpf(.76,.53,run)
	var stride := lerpf(.77,1.23,run)
	if phase <= duty:
		return Vector2((phase-duty*.5)*stride,0.0)
	var swing := (phase-duty)/(1.0-duty)
	return Vector2(lerpf(duty*stride*.5,-duty*stride*.5,smoothstep(0.0,1.0,swing)),
		pow(sin(PI*swing),1.35)*lerpf(.10,.26,run))

func _pose_glintweaver(actual_speed: float,delta: float,idle_pose: Vector4, travel: Vector2) -> void:
	# Visual stride length and foot timing follow measured ground travel.
	var changing := maxf(0.0,_weaver_speed-actual_speed)
	_weaver_speed = lerpf(_weaver_speed,actual_speed,1.0-exp(-7.0*delta))
	_weaver_brake = lerpf(_weaver_brake,smoothstep(.46,2.5,changing),1.0-exp(-13.0*delta))
	if actual_speed>.12 and not travel.is_zero_approx():
		_weaver_travel = Vector2.from_angle(lerp_angle(_weaver_travel.angle(),travel.angle(),1.0-exp(-15.0*delta)))
	_weaver_bank = lerpf(_weaver_bank,_weaver_travel.x*_moving_mix,1.0-exp(-9.0*delta))
	_weaver_run_mix = lerpf(_weaver_run_mix,smoothstep(2.35,4.72,actual_speed),1.0-exp(-8.5*delta))
	var run := _weaver_run_mix
	_stride_phase = fposmod(_stride_phase+actual_speed*delta/lerpf(.77,1.23,run),1.0)
	var gait := _stride_phase*TAU
	var wind := 0.0
	if behavior_state==State.WINDUP:
		# Presentation shares the existing defensive 0.55 s tell, without
		# altering the combat countdown, attack reach, or hit outcome.
		wind = clampf(1.0-_windup/.55,0.0,1.0)
	var gather := smoothstep(0.0,.30,wind)*(1.0-smoothstep(.48,.82,wind))
	var drive := smoothstep(.55,.98,wind)
	var goal := Vector3(-.24*drive + .14*gather,
		-.13*gather + .061*drive,-.24*gather + .24*drive)
	# Attack completion or obstruction can't snap the rig back to rest.
	_weaver_attack_pose = _weaver_attack_pose.lerp(goal,1.0-exp(-(21.0 if wind>0.0 else 9.5)*delta))
	var attack := _weaver_attack_pose
	var skitter := cos(gait*2.0)
	var traveling := 1.0-_alert_mix
	_rig.position = Vector3(.038*sin(gait)*_moving_mix*(1.0-.57*run)+.062*_weaver_bank*traveling,
		idle_pose.w + attack.y + (skitter*.017-run*.093)*_moving_mix-.042*_weaver_brake*traveling-.034*_ground_landing,attack.x)
	_rig.rotation = Vector3(idle_pose.x + attack.z -.15*run*_moving_mix + .12*_weaver_brake*traveling+.041*_ground_landing,
		idle_pose.y, idle_pose.z + .081*sin(gait)*_moving_mix*(1.0-.68*run)-.17*_weaver_bank*traveling)
	var floor_normal := global_basis.inverse()*get_floor_normal() if is_on_floor() else Vector3.UP
	var undo_body := _rig.transform.affine_inverse()
	for i in _leg_chains.size():
		var chain: Array = _leg_chains[i]
		var side: float = chain[3]
		var row: int = chain[4]
		var step := _weaver_step(i,_stride_phase,run)*_moving_mix
		var foot: Vector3 = chain[2]
		# The loaded foot moves opposite the actor's travel when viewed
		# from the body. A sideways stride no longer drags fore/aft.
		foot.z -= _weaver_travel.y*step.x
		foot.z += attack.x*(.62 if row==0 else .14)
		foot.x -= _weaver_travel.x*step.x*.71
		foot.x += side*(step.y*.33 + maxf(0.0,attack.x)*.43 - .12*run*_moving_mix)
		foot.y += step.y - clampf((floor_normal.x*foot.x+floor_normal.z*foot.z)/maxf(.69,floor_normal.y),-.36,.36)
		_pose_leg(i,undo_body*foot)

func _resting_gesture(delta: float) -> Vector4:
	# A separate, periodic clock keeps gestures independent of stride speed.
	# Fade them out during movement and windup; never affect the physics body.
	var rate := float(Species.idle_profile(species)[0])
	_idle_phase = fposmod(_idle_phase+delta*(.58+rate*.63),TAU)
	var amplitude: Vector4 = IDLE_GESTURES[species]
	var pulse := pow(maxf(0.0,sin(_idle_phase)),3.0)
	var sweep := sin(_idle_phase+PI*.5)
	var rest := (1.0-_moving_mix)*(1.0-_alert_mix)
	# Longer, independently phased breaks interrupt the small recurring
	# idle gesture without changing locomotion or the physics body.
	_idle_break_phase=fposmod(_idle_break_phase+delta*(.19+.037*float(species%7)),TAU)
	var accent := pow(maxf(0.0,sin(_idle_break_phase)),8.0)
	# Let the occasional gesture take over the regular cycle rather than
	# stacking two conflicting poses. Both clocks keep advancing, so the
	# original idle resumes smoothly without a phase jump.
	var primary := Vector4(amplitude.x*pulse,amplitude.y*sweep,amplitude.z*sin(_idle_phase*2.0),amplitude.w*pulse)
	var secondary: Vector4 = IDLE_BREAK_GESTURES[species]
	return primary.lerp(secondary,accent)*rest

func _advance_wing_phase(delta: float,rate: float) -> float:
	var step := maxf(delta,0.0)*maxf(rate,0.0)
	# Half-rate twist uses a 4 PI period; slower sway has its own bounded clock.
	_wing_phase = fposmod(_wing_phase+step,TAU*2.0)
	_wing_secondary_phase = fposmod(_wing_secondary_phase+step*.31,TAU)
	return _wing_phase

func _pose_new_airborne(actual_speed: float,delta: float,idle_pose: Vector4) -> void:
	var motion := Species.motion_profile(species)
	if _gait==Species.Gait.UNDULATE:
		var roller := species==4
		var idle_rate := float(Species.idle_profile(species)[0])
		# Integrate the variable-rate crawl separately: multiplying the
		# accumulated body phase by movement mix causes a pose jump when
		# the creature changes speed, even far from a clock boundary.
		var crawl_rate := (4.1+actual_speed*1.65)*(.59 if roller else .85)*lerpf(idle_rate,1.0,_moving_mix)*float(motion[3])
		_crawl_phase = fposmod(_crawl_phase+delta*crawl_rate,TAU)
		var crawl := sin(_crawl_phase)
		var idle_mix := lerpf(.17,1.0,_moving_mix)
		var wind := clampf(1.0-_windup/_tell_duration(),0.0,1.0) if behavior_state==State.WINDUP else 0.0
		var pose := _ground_tell(delta,wind)
		_rig.position = Vector3(.038*crawl*idle_mix,.018+.037*absf(crawl)*idle_mix+idle_pose.w+pose.y-.027*_ground_landing,pose.x)
		_rig.rotation = Vector3(.088*crawl*idle_mix+idle_pose.x+pose.z,idle_pose.y,(.28 if roller else .11)*sin(_phase*.47)*idle_mix*float(motion[4])+idle_pose.z)
		for i in _limbs.size():
			_limbs[i].rotation.y = .29*sin(_phase*1.02*float(motion[3])-i*float(motion[6]))*idle_mix
			_limbs[i].rotation.x = pose.z*(.84-float(i)*.16)
			_limbs[i].rotation.z = .16*sin(_phase-i*float(motion[6]))*idle_mix
		return
	var idle := Species.idle_profile(species)
	var hover := _gait==Species.Gait.HOVER
	var glide_target := 1.0 if not hover and actual_speed>2.6 else 0.0
	_glide = lerpf(_glide,glide_target,1.0-exp(-4.0*delta))
	var rate := (4.1+actual_speed*1.65)*lerpf(float(idle[0])*(1.58 if hover else 1.18),1.58 if hover else 1.18,_moving_mix)*float(motion[3])
	if not hover and _temperament==PASSIVE:
		# The passive gliders keep a stroke in motion through an abrupt
		# brake instead of dropping its angular speed on the contact frame.
		# Integrate the eased visual cadence; neither glide weight nor the
		# bird's actual terrain speed and state use this value.
		if _visual_glide_rate < 0.0:
			_visual_glide_rate = rate
		var response := 9.0 if rate > _visual_glide_rate else 7.8
		_visual_glide_rate = lerpf(_visual_glide_rate,rate,1.0-exp(-response*delta))
		rate = _visual_glide_rate
	var beat := _advance_wing_phase(delta,rate)
	if species==CINDER_KESTREL:
		_kestrel_fold = _kestrel_fold.lerp(_kestrel_flanks,1.0-exp(-9.0*delta))
	_rig.position = Vector3(0,.16+(.18 if hover else .26)*_moving_mix+.07*sin(_phase*.68)*float(motion[5])+idle_pose.w,0)
	_rig.rotation = Vector3(-.16*_moving_mix+.05*cos(beat)+idle_pose.x,idle_pose.y,.11*sin(_phase*.36)*_moving_mix*float(motion[4])+float(idle[2])*sin(_wing_secondary_phase)*(1.0-_moving_mix)+idle_pose.z)
	for i in _limbs.size():
		var side := -1.0 if i%2==0 else 1.0
		var cadence := beat-float(motion[6])*float(i >> 1)
		_limbs[i].rotation.z = side*(.14+sin(cadence)*lerpf(.62,.13,_glide))
		_limbs[i].rotation.x = .17*cos(cadence)*float(motion[4])
		_limbs[i].rotation.y = side*.06*sin(cadence*.5)*float(motion[4])
		if species==CINDER_KESTREL:
			# Fold the wing backward and damp its flap on the wall side;
			# the opposite wing remains independently articulated.
			var fold := _kestrel_fold[i]
			_limbs[i].rotation.z *= 1.0-.78*fold
			_limbs[i].rotation.y -= side*1.38*fold
			_limbs[i].rotation.x -= .13*fold
	if species==CINDER_KESTREL:
		_rig.rotation.z += .19*(_kestrel_fold.y-_kestrel_fold.x)
		_pose_kestrel_strike(delta)

func _pose_kestrel_strike(delta: float) -> void:
	# The generic wing branch previously returned without posing its
	# defensive attack. Layer a feathered gather, dip and glide-out on the
	# already-existing tell; never drive the real actor or damage from it.
	var wind := 0.0
	if behavior_state==State.WINDUP:
		wind = clampf(1.0-_windup/.55,0.0,1.0)
	var gather := smoothstep(0.03,.31,wind)*(1.0-smoothstep(.48,.79,wind))
	var drive := smoothstep(.57,.98,wind)
	var next := Vector3(.12*gather-.26*drive,.15*gather-.13*drive,-.24*gather+.39*drive)
	_kestrel_strike_pose = _kestrel_strike_pose.lerp(next,1.0-exp(-(20.0 if wind>0.0 else 10.0)*delta))
	var motion := _kestrel_strike_pose
	_rig.position.z += motion.x
	_rig.position.y += motion.y
	_rig.rotation.x += motion.z
	for index in _limbs.size():
		var side := -1.0 if index==0 else 1.0
		_limbs[index].rotation.z += side*motion.y*2.3*(1.0-_kestrel_fold[index])
		_limbs[index].rotation.y += side*motion.x*.75*(1.0-_kestrel_fold[index])

func _pose_leg(index: int,target: Vector3) -> void:
	var chain: Array = _leg_chains[index]
	var hip: Vector3 = chain[0]
	var knee: Vector3 = chain[1]
	var toe: Vector3 = chain[2]
	var a := hip.distance_to(knee)
	var b := knee.distance_to(toe)
	var axis := hip.direction_to(target)
	if axis.length_squared()<.01:
		axis = hip.direction_to(toe)
	var length := clampf(hip.distance_to(target),absf(a-b)+.015,a+b-.015)
	var rest_axis := hip.direction_to(toe)
	var bend := ((knee-hip) - rest_axis*rest_axis.dot(knee-hip)).normalized()
	bend = (bend - axis*axis.dot(bend)).normalized()
	if bend.is_zero_approx():
		bend = axis.cross(Vector3.RIGHT).normalized()
	var along := (a*a+length*length-b*b)/(2.0*length)
	var socket := hip + axis*along + bend*sqrt(maxf(0.0,a*a-along*along))
	var upper := Quaternion(hip.direction_to(knee),hip.direction_to(socket))
	var shin := Quaternion(knee.direction_to(toe),socket.direction_to(hip+axis*length))
	_skeleton.set_bone_pose_rotation(index*2,upper)
	_skeleton.set_bone_pose_rotation(index*2+1,upper.inverse()*shin)

static func has_visual_cache(kind: int) -> bool:
	return _meshes.has(kind)

func _build_visual() -> void:
	_rig = Node3D.new()
	_rig.name = "FaunaSilhouette"
	add_child(_rig)
	if _paint==null:
		var materials := Art.palette()
		_paint = materials[0]
		_emitter = materials[1]
	if not _species_paints.has(species):
		var skin := _paint.duplicate() as ShaderMaterial
		skin.set_shader_parameter(&"skin_profile",Species.skin_profile(species))
		_species_paints[species]=skin
	var species_paint: ShaderMaterial = _species_paints[species]
	if not _meshes.has(species):
		_meshes[species] = Art.build(species)
	var art: Dictionary = _meshes[species]
	var torso := MeshInstance3D.new()
	torso.name = "Body"
	torso.mesh = art.body
	torso.material_override = species_paint
	_rig.add_child(torso)
	_signal_mesh = MeshInstance3D.new()
	_signal_mesh.name = "Bioluminescence"
	_signal_mesh.mesh = art.light
	_signal_mesh.material_override = _emitter
	_signal_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig.add_child(_signal_mesh)
	if art.has("chains"):
		_leg_chains = art.chains
		_skeleton = Skeleton3D.new()
		_skeleton.name = "Gait"
		_rig.add_child(_skeleton)
		for i in _leg_chains.size():
			var chain: Array = _leg_chains[i]
			var hip: Vector3 = chain[0]
			var knee: Vector3 = chain[1]
			var joint := i*2
			_skeleton.add_bone("Hip_%d"%i)
			_skeleton.add_bone("Knee_%d"%i)
			_skeleton.set_bone_parent(joint+1,joint)
			_skeleton.set_bone_rest(joint,Transform3D(Basis.IDENTITY,hip))
			_skeleton.set_bone_rest(joint+1,Transform3D(Basis.IDENTITY,knee-hip))
			_skeleton.reset_bone_pose(joint)
			_skeleton.reset_bone_pose(joint+1)
	for component: Array in art.limbs:
		var limb := MeshInstance3D.new()
		limb.mesh = component[0]
		limb.position = component[1]
		limb.material_override = species_paint
		limb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_limbs.append(limb)
		_rig.add_child(limb)
		if is_instance_valid(_skeleton):
			limb.skeleton = limb.get_path_to(_skeleton)
			limb.skin = _skeleton.create_skin_from_rest_transforms()
			limb.custom_aabb = art.bounds
