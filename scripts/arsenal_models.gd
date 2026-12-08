extends RefCounted

const FittedGrips := preload("res://scripts/fitted_grips.gd")
const Contacts := preload("res://scripts/marshal_contact_parts.gd")
const SoftLimb := preload("res://scripts/soft_limb_mesh.gd")
const Handling := preload("res://scripts/viewmodel_choreography.gd")
const SuperView := preload("res://scripts/super_view_choreography.gd")
const BreakbeamExterior := preload("res://scripts/breakbeam_exterior.gd")
const GridlineConcept := preload("res://scripts/gridline_concept_exterior.gd")
const SniperJasper := preload("res://scripts/sniper_jasper_exterior.gd")
const ColtNavy := preload("res://scripts/colt_navy.gd")
# Approved Breakbeam model section at the visible support hand, in chassis
# space. The discarded graybox fore-end is nearly twice this cross-section.
const BREAKBEAM_CONTACT := Vector4(.0455,.039,-.0254,-.430)
const SUGILITE_FINISH := preload("res://shaders/motorcycle_body_finish.gdshader")
const COMPACT_SIDEARM_SCALE := 0.85
const SIDEARM_GRIP_CENTER := Vector3(0,-.105,.035)
## Original first-person art rig. Parts are visual only and have no collisions or gameplay dimensions.

# Decorative receiver opening, in the cosmetic chassis' local space.
const INSPECT_CHAMBER := Vector3(-.055,.015,-.116)
const INSPECT_PORT_X := -.074
const INSPECT_PORT_HALF := Vector2(.034,.078)
# Body colors for the inspection prop only. Existing gameplay ammo is
# untouched. Red cases are live; both blue finish variants are blanks.
const INSPECT_BLANK_FIRST := 2
const INSPECT_SHELL_CASES := [Color("#d84437"),Color("#b72736"),Color("#2875cc"),Color("#204ca7")]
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
var _soft_meshes: Dictionary = {}

func _init() -> void:
	_grain = _pattern(0)
	_wood = _pattern(1)
	_grip = _pattern(2)
	_black = _material(Color("#252a2c"), 0.32, 0.54, _grain)
	_edge = _material(Color("#858e8a"), 0.50, 0.49, _grain)
	_recess = _material(Color("#111619"), 0.13, 0.78)
	_glove = _material(Contacts.GRAPHITE, 0.53, 0.51)
	_sleeve = _material(Color("#393d3d"), 0.0, 0.91, _grip)
	_cartridge = _material(Color("#daa74f"), 0.45, 0.48, _grain)
	_bolt = _material(Color("#b1bab7"), 0.47, 0.47, _grain)
	_gauntlet = _material(Contacts.BRONZE, 0.69, 0.43, _grain)
	_gasket = _material(Contacts.JOINT, 0.22, 0.65)
	_suit_ink = _material(Color("#c6d5c5"), 0.20, 0.69)
	_weave = _material(Color("#353a3b"), 0.0, 0.92, _grip)
	_field_ink = _material(Contacts.ALLOY, 0.66, .36)

func build(index: int, weapon_name: String, accent: Color, cosmetic_finish: bool=true,compact_sidearm: bool=false) -> Dictionary:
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
	if index == 2 and compact_sidearm:
		_compact_pistol(chassis,rig)
	var right_anchor: Vector3 = [
		Vector3(.040,-.111,.029),Vector3(.039,-.103,.044),
		Vector3(.042,-.105,.052),Vector3(.044,-.115,.088)][index]
	var right_hand := _pivot(gun,right_anchor,"FiringGlove")
	var support_anchor: Vector3 = [Vector3(-.058,-.103,-.429),Vector3(-.049,-.064,-.363),
		Vector3(-.029,-.145,.059),Vector3(-.044,-.065,-.385)][index]
	if index==0 and cosmetic_finish:
		support_anchor += Vector3(.019,.022,0.0)
	rig["hand_rest"] = support_anchor
	_tailored_hand(right_hand,false,"trigger")
	_add_suit_cuff(right_hand,false,_field_ink)
	var fitted_right := _fit_grip(right_hand,index,1.0,false)
	right_hand.get_node("PaddedGlove").hide()
	var left_hand := _pivot(gun, rig["hand_rest"], "SupportGlove")
	if index == 2:
		# The left glove is staged only for reload or the paired visual.
		# The normal gameplay pose keeps a single hand on the prop.
		left_hand.position = support_anchor
		rig["hand_rest"] = left_hand.position
		rig["foregrip"] = false
		_tailored_hand(left_hand,true,"pistol_cup")
		var dual_skin := _pivot(left_hand,Vector3.ZERO,"OffhandGripProfile")
		_tailored_hand(dual_skin,true,"trigger")
		dual_skin.hide()
		rig["offhand_skin"] = dual_skin
	else:
		_tailored_hand(left_hand,true,"support")
	_add_suit_cuff(left_hand,true,_field_ink)
	var fitted_left: Node3D
	if index!=2:
		var grip_frame := Transform3D(Basis.from_euler(Vector3(.28,-.06,-.48)),support_anchor)
		fitted_left = _fit_grip(left_hand,index,-1.0,true,grip_frame,BREAKBEAM_CONTACT if index==0 and cosmetic_finish else Vector4.ZERO)

	var digit := fitted_right.get_node("ContactFinger0") as MeshInstance3D
	rig["press_digit"] = digit
	var digit_path: Array[Vector3] = FittedGrips.rear_finger(index,0,1.0)
	rig["press_joint"] = right_hand.transform.affine_inverse()*digit_path[0]
	rig.merge(_install_conversion(index, chassis, accent, accent_mat, rig))
	rig.merge({"model":gun,"chassis":chassis,"offhand":left_hand,"role":index,
		"firing":right_hand,"firing_rest":right_hand.position,"fitted_firing":fitted_right,"fitted_support":fitted_left})
	if index==3 and cosmetic_finish:
		SniperJasper.install(rig)
	if index==0:
		if cosmetic_finish:
			BreakbeamExterior.install(rig)
		var seat := Transform3D(Basis.from_euler(Handling.HOME),support_anchor)
		rig["shotgun_grip_seat"] = (rig.action.transform*rig.short_grip.transform).affine_inverse()*seat
		rig["shotgun_firing_seat"] = right_hand.transform
		rig.merge(_shotgun_inspection_props(gun))
	if index in [0,1]:
		var reward_mount := _pivot(gun,Vector3.ZERO,"RewardVisualMount")
		rig["reward_mount"] = reward_mount
		rig["reward_shell"] = _build_reward_shell(reward_mount,index)
		reward_mount.hide()
	apply_pose(rig, 0.0, false, 0.0)
	apply_form(rig, 0.0, 0.0)
	return rig

## Presentation only: use the held Gridline Super silhouette with a sentry-only finish
## on the North Ramp mounts, with no hands or player combat state.
func build_mounted_gridline() -> Dictionary:
	var model := Node3D.new()
	model.name = "MountedGridline"
	var chassis := _pivot(model,Vector3.ZERO,"PersistentChassis")
	var rig := {"model":model,"chassis":chassis,"muzzle":Vector3(0,.040,-.714)}
	GridlineConcept.install(rig)
	GridlineConcept.apply_sentry_gunmetal(rig)
	GridlineConcept.show_form(rig,1.0,false)
	GridlineConcept.update_liquid(rig,.86,Vector2.ZERO)
	return rig

## Called each frame, always restoring rest transforms after interruption or swap.
func apply_pose(rig: Dictionary, progress: float, reloading: bool, shot_pose: float, equip_progress: float=1.0,shell_count: int=2) -> void:
	rig["reload_pose"] = reloading
	if int(rig.role) in [0,1]:
		# These inspections move only the visual chassis.
		rig.chassis.transform = Transform3D.IDENTITY
	if rig.has("inspect_lens"):
		rig.inspect_lens.hide()
		rig.inspect_round.hide()
		rig.inspect_cover.position.z = 0.0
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
	rig["reload_progress"] = t
	Handling.settle_rig(rig,t,equip_progress,shot_pose,reloading,shell_count)
	if rig.get("colt_navy",false):
		ColtNavy.pose(rig,t,reloading,shot_pose)
		return
	if not reloading:
		moving.position.z += pow(clampf(shot_pose,0.0,1.0),1.7)*float(rig["recoil_move"])
		return
	if bool(rig["shell"]):
		Handling.shell_feed(rig,t,shell_count)
	else:
		Handling.sweep(rig,t)

## Model-space shot origin stays separate from gameplay ballistics. The
## second pistol has its own bore and slide, not a mirrored muzzle effect.
func apply_form(rig: Dictionary,amount: float,shot_pose: float,shot_side: int=0,rewarded: bool=false) -> Vector3:
	var model: Node3D = rig.model
	var t := clampf(amount,0.0,1.0) if not rewarded else 0.0
	var prior: float = rig.get("form_progress",0.0)
	var returning: bool = rig.get("form_returning",false)
	if not is_equal_approx(t,prior):
		returning = t<prior
	rig["form_progress"] = t
	rig["form_returning"] = returning
	SuperView.solve(rig,t,shot_pose,shot_side,returning,rig.get("reload_pose",false))
	if rig.get("colt_navy",false):
		ColtNavy.dual_pose(rig,shot_pose,shot_side)
	if int(rig.role)==1:
		GridlineConcept.show_form(rig,t,rewarded)
	var fitted_support := rig.get("fitted_support") as Node3D
	if is_instance_valid(fitted_support):
		var released: bool = rig.get("reload_pose",false) or (t>.09 and t<.90)
		fitted_support.visible = not released
		rig.offhand.get_node("PaddedGlove").visible = released

	if int(rig.role)==2:
		var offhand_skin: Node3D = rig.offhand_skin
		offhand_skin.visible = rig.secondary.visible
		if offhand_skin.visible:
			rig.offhand.show()
		elif not bool(rig.get("reload_pose",false)):
			rig.offhand.hide()
		rig.offhand.get_node("PaddedGlove").visible = not offhand_skin.visible
	if rewarded and int(rig.role)==0:
		# The reward tube is its own fitted bore. Don't let a restored
		# shotgun barrel stick through it when the super kit is suppressed.
		rig.extension.hide()
		if rig.has("carbon_collar"):
			rig.carbon_collar.hide()
		rig.short_grip.position.z = .096
	if int(rig.role)==0:
		_fit_shotgun_holds(rig,t)
	_pose_press_digit(rig,shot_pose,shot_side)
	var end: Vector3 = rig.muzzle
	if rig.get("short_active",false):
		end = rig.short_muzzle
	return model.transform*end

# A tiny visual finger press follows successful shot presentation and
# springs back. The cuff, palm and other fingers never leave their holds.
func _pose_press_digit(rig: Dictionary,shot: float,side: int) -> void:
	var digit: MeshInstance3D = rig.press_digit
	var is_paired: bool = int(rig.role)==2 and rig.secondary.visible
	var motion := smoothstep(.10,.84,clampf(shot,0.0,1.0))
	var primary := 0.0 if is_paired and side==1 else motion
	var bend := Basis(Vector3.RIGHT,-.31*primary)
	var joint: Vector3 = rig.press_joint
	digit.transform = Transform3D(bend,joint-bend*joint)
	if int(rig.role)==2:
		var alternate: Node3D = rig.offhand_skin.get_node("PaddedGlove/Finger0")
		alternate.rotation.x = -.32*motion if is_paired and side==1 else 0.0

# The player's visual hand rides the same articulated node as the imported
# grip, not a second copy of the fore-end's position/rotation timeline.
func _fit_shotgun_holds(rig: Dictionary,form: float) -> void:
	var loading: bool = rig.get("reload_pose",false)
	var progress: float = rig.get("reload_progress",0.0)
	var contacting := (progress<=.022 or progress>=.760) if loading else not (form>.09 and form<.90)
	if contacting:
		rig.offhand.transform = rig.chassis.transform*rig.action.transform*rig.short_grip.transform*rig.shotgun_grip_seat
	rig.fitted_support.visible = contacting
	rig.offhand.get_node("PaddedGlove").visible = not contacting
	rig.firing.transform = rig.chassis.transform*rig.shotgun_firing_seat

func secondary_muzzle(rig: Dictionary) -> Vector3:
	var model: Node3D = rig.model
	var left := rig.get("secondary") as Node3D
	if not is_instance_valid(left):
		return model.transform*Vector3(rig.muzzle)
	return model.transform*(left.transform*Vector3(rig.second_muzzle))

# Shrink presentation descendants around the center of the firing grip.
# Keep the root, sleeves and glove paths at full size, and retain node names
# so the same articulated meshes still participate in inspect and reload.
func _compact_pistol(parent: Node3D,rig: Dictionary) -> void:
	var size := Vector3.ONE * COMPACT_SIDEARM_SCALE
	var fit := Transform3D(Basis.from_scale(size),SIDEARM_GRIP_CENTER * (1.0-COMPACT_SIDEARM_SCALE))
	for part: Node3D in parent.get_children():
		part.transform = fit * part.transform
	for point: String in ["muzzle","action_home","feed_home","contact"]:
		rig[point] = fit * Vector3(rig[point])
	rig["recoil_move"] = float(rig.recoil_move) * COMPACT_SIDEARM_SCALE
	rig["action_travel"] = float(rig.action_travel) * COMPACT_SIDEARM_SCALE
	rig["sidearm_scale"] = COMPACT_SIDEARM_SCALE

func _install_conversion(index: int,chassis: Node3D,hue: Color,light: Material,rig: Dictionary) -> Dictionary:
	var alloy := _material(hue.darkened(.56),.31,.47,_grain)
	match index:
		0:
			var extension := _pivot(chassis,Vector3.ZERO,"SeverableForepiece")
			# The original front geometry is retained on one rigid parent so it
			# can drop out of frame as a piece and be re-seated on expiry.
			for label: String in ["SlidingMuzzle","SlidingSleeve"]:
				var fragment := chassis.get_node(label) as Node3D
				var pose := fragment.transform
				chassis.remove_child(fragment)
				extension.add_child(fragment)
				fragment.transform = pose
			var collar := _pivot(chassis,Vector3(0,.052,-.438),"ShortBore")
			_cylinder(collar,Vector3.ZERO,.058,.055,.040,alloy,BARREL_ROT,10)
			_cylinder(collar,Vector3(0,0,-.022),.045,.045,.006,_recess,BARREL_ROT,10)
			_cylinder(collar,Vector3(0,0,-.023),.033,.033,.006,_black,BARREL_ROT,10)
			_cylinder(collar,Vector3(0,-.087,.015),.039,.036,.028,_edge,BARREL_ROT,10)
			var cutter := _pivot(chassis,Vector3.ZERO,"ArcCutTool")
			_hull(cutter,Vector3(-.067,0,.054),Vector3(.083,.089,.19),alloy,Vector3(.10,0,-.12))
			_hull(cutter,Vector3(-.06,-.051,.065),Vector3(.043,.139,.053),_gasket)
			_hull(cutter,Vector3(.046,0,0),Vector3(.165,.039,.092),_black)
			var blade := _pivot(cutter,Vector3(.075,.004,-.031),"ArcWheel")
			_cylinder(blade,Vector3.ZERO,.072,.072,.012,_edge,Vector3(PI*.5,0,0),13)
			_cylinder(blade,Vector3(0,0,-.009),.054,.054,.009,light,Vector3(PI*.5,0,0),10)
			for i in 10:
				var angle := TAU*float(i)/10.0
				_hull(blade,Vector3(cos(angle)*.069,sin(angle)*.069,0),Vector3(.018,.014,.012),light,Vector3(0,0,angle))
			var flash := _pivot(chassis,Vector3.ZERO,"ArcSparks")
			for i in 6:
				var angle := TAU*float(i)/6.0
				_hull(flash,Vector3(cos(angle)*.074,sin(angle)*.074,0),Vector3(.077,.009,.008),light,Vector3(0,0,angle))
			var pump: Node3D = rig.action
			return {"extension":extension,"short_bore":collar,"short_muzzle":Vector3(0,.052,-.464),
				"short_grip":pump.get_node("WalnutGrip"),"cutter":cutter,"cut_wheel":blade,"sparks":flash}
		1:
			var fitted := Vector3(-.046,-.136,-.563)
			var socket := _pivot(chassis,fitted+Vector3(0,.128,0),"CoolantDock")
			_hull(socket,Vector3(.026,.022,0),Vector3(.084,.039,.083),_black)
			_cylinder(socket,Vector3(0,-.011,0),.045,.045,.030,_edge,Vector3.ZERO,16)
			_cylinder(socket,Vector3(0,-.030,0),.037,.037,.014,_black,Vector3.ZERO,16)
			for i in 6:
				var a:=float(i)*TAU/6.0
				_hull(socket,Vector3(.044*cos(a),-.011,.044*sin(a)),Vector3(.013,.023,.017),_edge,Vector3(0,-a,0))
			var coolant := _pivot(chassis,fitted,"CoolantModule")
			var standard := _pivot(chassis,Vector3(-.103,.059,-.329),"BlueOpaliteModule")
			_hull(standard,Vector3(.027,-.007,0),Vector3(.028,.047,.137),_black)
			for z:float in [-.070,.070]:
				_cylinder(standard,Vector3(0,0,z),.025,.025,.014,_edge,BARREL_ROT,16)
			_cylinder(coolant,Vector3(0,.086,0),.040,.040,.020,_edge,Vector3.ZERO,20)
			_cylinder(coolant,Vector3(0,.105,0),.030,.030,.026,_black,Vector3.ZERO,20)
			_cylinder(coolant,Vector3(0,-.098,0),.039,.035,.012,_edge,Vector3.ZERO,20)
			return {"coolant":coolant,"coolant_home":fitted,"coolant_socket":socket,"standard_coolant":standard}

		2:
			var second := _pivot(chassis,Vector3.ZERO,"OffhandSidearm")
			var second_rig := _pistol(second)
			if rig.has("sidearm_scale"):
				_compact_pistol(second,second_rig)
			return {"secondary":second,"second_slide":second_rig.action,"second_slide_home":second_rig.action_home,
				"second_cylinder":second_rig.feed,"second_muzzle":second_rig.muzzle,"second_grip":Vector3(-.037,-.103,.077)}
		_:
			var mag := _pivot(chassis,rig.feed_home,"SleekChargeMagazine")
			# Reuse the game's non-emissive, part-local veined stone finish.
			# Only the existing display casing and colored insets change.
			var stone := ShaderMaterial.new()
			stone.shader = SUGILITE_FINISH
			stone.set_shader_parameter(&"sugilite",true)
			stone.set_shader_parameter(&"finish_value",1.0)
			stone.set_shader_parameter(&"polish_roughness",.31)
			var stripe := _material(Color("#be83d1"),.14,.39,_grain)
			# Slim only the sculpted game-art shell. The seat, conversion
			# anchor, hand pose and nonvisual gameplay remain original.
			var cover := _pivot(mag,Vector3.ZERO,"SugiliteOuterSleeve")
			cover.scale = Vector3(.78,1.0,.93)
			var casing := _hull(cover,Vector3(0,-.055,0),Vector3(.089,.113,.132),stone,Vector3(.09,0,0))
			casing.name = "SugiliteDisplayFinish"
			_hull(cover,Vector3(0,-.111,.003),Vector3(.105,.023,.138),_edge)
			_hull(cover,Vector3(-.047,-.048,-.008),Vector3(.008,.080,.107),_recess)
			for i in 4:
				_hull(cover,Vector3(-.053,-.073+.016*i,-.010),Vector3(.008,.010,.085),stripe)
				_hull(cover,Vector3(-.053,-.073+.016*i,-.049),Vector3(.008,.007,.023),_edge,Vector3(.18,0,0))
			_hull(mag,Vector3(0,.005,0),Vector3(.035,.015,.094),stripe)
			return {"sleek_mag":mag}

## Original cracked inspection loupe and display-only live round.
func _shotgun_inspection_props(model: Node3D) -> Dictionary:
	var loupe := _pivot(model,Vector3.ZERO,"CrackedInspectionLoupe")
	for i in range(10):
		if i in [2,3]:
			continue
		var a := TAU*(float(i)+.5)/10.0
		_hull(loupe,Vector3(cos(a)*.068,sin(a)*.068,0),Vector3(.019,.046,.015),_edge,Vector3(0,0,a))
	_hull(loupe,Vector3(0,-.11,0),Vector3(.029,.094,.018),_black)
	var shard := _material(Color("#729ca3"),.25,.24,null,.16)
	_hull(loupe,Vector3(-.022,.019,-.005),Vector3(.009,.102,.006),shard,Vector3(0,0,-.47))
	_hull(loupe,Vector3(.008,-.023,-.005),Vector3(.008,.062,.006),shard,Vector3(0,0,.84))
	var round := _pivot(model,Vector3.ZERO,"InspectDisplayLiveRound")
	var finish := _material(INSPECT_SHELL_CASES[0],.09,.56,_grain)
	_cylinder(round,Vector3.ZERO,.025,.025,.114,finish)
	_cylinder(round,Vector3(0,0,.043),.028,.028,.032,_cartridge)
	_cylinder(round,Vector3(0,0,.062),.012,.012,.007,_bolt)
	_hull(round,Vector3(0,.026,-.014),Vector3(.022,.005,.040),_cartridge)
	loupe.hide()
	round.hide()
	return {"inspect_lens":loupe,"inspect_round":round,"inspect_case":finish}

func apply_shotgun_inspection(rig: Dictionary, phase: float, mark: int, camera_eye: Vector3) -> void:
	var present := smoothstep(.06,.24,phase)*(1.0-smoothstep(.74,.94,phase))
	if present<.01:
		return
	var chassis: Node3D = rig.chassis
	var loupe: Node3D = rig.inspect_lens
	var round: Node3D = rig.inspect_round
	var left: Node3D = rig.offhand
	var finish: StandardMaterial3D = rig.inspect_case
	var case_index := clampi(mark,0,INSPECT_SHELL_CASES.size()-1)
	finish.albedo_color = INSPECT_SHELL_CASES[case_index]
	round.set_meta(&"inspect_shell_kind",&"blank" if case_index>=INSPECT_BLANK_FIRST else &"live")
	chassis.position = Vector3(.065,.086,.018)*present
	# During the late view sweep, turn the display just enough to keep its
	# original cavity in view after the width-only held-art framing.
	chassis.rotation = Vector3(.18,-.27+.105*smoothstep(.53,.70,phase),-.40)*present
	var examine := smoothstep(.25,.64,phase)
	var opened := smoothstep(.08,.27,phase)*(1.0-smoothstep(.74,.94,phase))
	var cover: Node3D = rig.inspect_cover
	cover.position.z = -.156*opened

	# The shell sits inside the visible receiver. Use the same cosmetic
	# view offset the caller is about to apply to align the open lens with
	# the player's eye and that receiver, not with a floating display prop.
	round.position = chassis.transform*INSPECT_CHAMBER
	round.basis = (chassis.basis*Basis(Vector3.FORWARD,-.30+examine*.60)).scaled_local(Vector3.ONE*.82)
	var model: Node3D = rig.model
	# The full rendered hierarchy includes the nonuniform held-art frame.
	# Convert the real eye through that settled transform, not a predicted
	# pose assuming a particular parent or shape.
	var eye := model.to_local(camera_eye)
	var to_eye := (eye-round.position).normalized()
	var aligned := round.position+to_eye*(.185+.022*(1.0-examine))
	loupe.position = Vector3(-.23,-.27,-.39).lerp(aligned,present)
	loupe.basis = Basis.looking_at(round.position-loupe.position,Vector3.UP).rotated(to_eye,-.10+examine*.18)
	left.position = left.position.lerp(loupe.transform*Vector3(0,-.113,.042),present)
	left.rotation = left.rotation.lerp(loupe.rotation+Vector3(.14,-.05,-.12),present)
	left.get_node("PaddedGlove").show()
	rig.fitted_support.hide()
	rig.firing.transform = chassis.transform*rig.shotgun_firing_seat

	loupe.show()
	round.show()

func _shotgun(gun: Node3D) -> Dictionary:
	var walnut := _material(Color("#865638"), 0.05, 0.67, _wood)
	var wood_edge := _material(Color("#a57452"), 0.06, 0.58, _wood)
	var blue := _material(Color("#414e54"), 0.42, 0.50, _grain)
	var brass := _material(Color("#9d794b"), 0.43, 0.50, _grain)
	# Split the decorative receiver shell around a real side opening so
	# the lens looks into the chamber rather than through a solid mesh.
	_hull(gun,Vector3(.022,.008,-.102),Vector3(.102,.135,.275),blue)
	_hull(gun,Vector3(-.051,-.039,-.102),Vector3(.043,.041,.275),blue)
	_hull(gun,Vector3(-.051,.059,-.102),Vector3(.043,.032,.275),blue)
	_hull(gun,Vector3(-.051,.015,-.215),Vector3(.043,.078,.053),blue)
	_hull(gun,Vector3(-.051,.015,.001),Vector3(.043,.078,.076),blue)
	_hull(gun,Vector3(.022,.030,-.137),Vector3(.091,.045,.280),_black)
	var stock := _pivot(gun, Vector3(0, 0, 0.03), "FoldingStock")
	_hull(stock, Vector3(0, -0.063, 0.09), Vector3(0.103, 0.133, 0.222), walnut, Vector3(0.16, 0, 0))
	_hull(stock, Vector3(0, -0.063, 0.232), Vector3(0.127, 0.165, 0.133), wood_edge, Vector3(0.15, 0, 0))
	_hull(stock, Vector3(0, -0.058, 0.296), Vector3(0.128, 0.176, 0.028), _recess)
	# Visual contact block, tucked under the existing stock, anchors the
	# visible firing hand while the original model stays a rigid prop.
	_soft(gun,"breakbeam_counter_grip",Vector3(0,-.068,.037),[
		[Vector3(0,0,-.006),.040,.036],[Vector3(0,-.017,.004),.044,.038],
		[Vector3(0,-.056,.014),.040,.035],[Vector3(0,-.098,.027),.030,.029],
		[Vector3(0,-.109,.030),.023,.022]],walnut)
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
	_hull(gun,Vector3(-.030,.015,-.116),Vector3(.005,.072,.155),_recess)
	var inspection_cover := _pivot(gun,Vector3.ZERO,"InspectionChamberCover")
	_hull(inspection_cover,Vector3(INSPECT_PORT_X,.015,-.116),Vector3(.010,.070,.159),blue)
	_hull(inspection_cover,Vector3(-.081,-.008,-.143),Vector3(.007,.021,.069),_edge)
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
	var rig := _rig(Vector3(0, 0.057, -0.752), pump, action_home, shell, feed_home,
		Vector3(-0.079, -0.108, -0.420), Vector3.ZERO, true, true, 0.015, 0.125)
	rig["inspect_cover"] = inspection_cover
	return rig

## Only the automatic's exposed factory parts own these materials. The
## base texture, black trim, hands, and earned replacement stay untouched.
func apply_automatic_heat(rig: Dictionary, heat: float) -> void:
	if not rig.has("heat_materials"):
		return
	var value := clampf(heat,0.0,1.0)
	if is_equal_approx(value,float(rig.get("drawn_heat",-1.0))):
		return
	rig["drawn_heat"] = value
	var materials: Array = rig["heat_materials"]
	var cold: Array = rig["heat_cold"]
	var warmth := smoothstep(.06,1.0,value)
	var bloom := smoothstep(.43,1.0,value)
	for i in materials.size():
		var material: StandardMaterial3D = materials[i]
		material.albedo_color = Color(cold[i]).lerp(Color("#dd3826") if i==0 else Color("#bd2017"),warmth)
		material.emission_enabled = bloom>.001
		material.emission = Color("#f44920")
		material.emission_energy_multiplier = bloom*(.56 if i==0 else .82)

## Cartoon hot-potato flourish: check the handguard, recoil the hands,
## and make two small catches without touching aim, timers, or the real gun.
func apply_automatic_fumble(rig: Dictionary, phase: float) -> void:
	var chassis: Node3D = rig.chassis
	var left: Node3D = rig.offhand
	var right: Node3D = rig.firing
	var near := smoothstep(.05,.19,phase)*(1.0-smoothstep(.26,.32,phase))
	var recoil := smoothstep(.25,.32,phase)*(1.0-smoothstep(.62,.91,phase))
	var one := sin(PI*clampf((phase-.32)/.29,0.0,1.0))
	var two := sin(PI*clampf((phase-.62)/.25,0.0,1.0))
	var hang := one+two
	left.position += Vector3(.03,.119,-.032)*near+Vector3(-.13,-.07,.074)*recoil
	left.rotation += Vector3(-.22,.15,.42)*near+Vector3(.20,-.27,-.58)*recoil
	right.position += Vector3(.095,-.075,.030)*hang
	right.rotation += Vector3(.29,.12,.41)*hang
	chassis.position = Vector3(-.120*one+.082*two,.223*one+.135*two,-.075*hang)
	chassis.rotation = Vector3(-.32*one+.24*two,.15*one-.28*two,-.69*one+.57*two)

func _automatic(gun: Node3D) -> Dictionary:
	var tan := _material(Color("#82776a"), 0.34, 0.49, _grain)
	var grey := _material(Color("#526066"), 0.32, 0.45, _grain)
	var shroud := _material(tan.albedo_color,0.34,0.49,_grain)
	var crown := _material(grey.albedo_color,0.32,0.45,_grain)
	var olive_dark := _material(Color("#353d35"), 0.13, 0.71, _grip)
	_hull(gun, Vector3(0, 0.022, -0.144), Vector3(0.131, 0.125, 0.336), tan)
	_hull(gun, Vector3(0, -0.035, -0.147), Vector3(0.130, 0.060, 0.326), grey)
	_hull(gun, Vector3(0, -0.085, 0.017), Vector3(0.083, 0.162, 0.105), olive_dark, Vector3(-0.28, 0, 0))
	_guard(gun, Vector3(0, -0.067, -0.041), 0.121)
	_cylinder(gun, Vector3(0, 0.045, 0.155), 0.043, 0.041, 0.22, _black)
	_hull(gun, Vector3(0, 0.010, 0.239), Vector3(0.127, 0.099, 0.137), olive_dark)
	_hull(gun, Vector3(0, -0.030, 0.291), Vector3(0.096, 0.172, 0.027), olive_dark)
	_hull(gun, Vector3(0, 0.021, -0.392), Vector3(0.133, 0.107, 0.261), shroud)
	for side: float in [-1.0, 1.0]:
		for i: int in range(6):
			_hull(gun, Vector3(side * 0.067, 0.011, -0.300 - i * 0.032), Vector3(0.011, 0.020, 0.025), _recess)
	_hull(gun, Vector3(0, 0.091, -0.252), Vector3(0.071, 0.025, 0.485), _black)
	_sight(gun, -0.112, 0.121, 0.069)
	_sight(gun, -0.466, 0.118, 0.047)
	_cylinder(gun, Vector3(0, 0.040, -0.579), 0.024, 0.024, 0.165, _black)
	_cylinder(gun, Vector3(0, 0.040, -0.653), 0.034, 0.035, 0.073, crown, BARREL_ROT, 8)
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
	var rig := _rig(Vector3(0, 0.040, -0.714), charging, action_home, mag, feed_home,
		Vector3(-0.078, -0.058, -0.356), Vector3(-0.135, 0.020, -0.080), false, true, 0.012, 0.105)
	rig["heat_materials"] = [shroud,crown]
	rig["heat_cold"] = [shroud.albedo_color,crown.albedo_color]
	return rig

func _pistol(gun: Node3D) -> Dictionary:
	return ColtNavy.build(gun)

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

func _build_reward_shell(mount: Node3D,index: int) -> Node3D:
	# Independent scenery meshes, with no collision or combat settings.
	var fixture := _pivot(mount,Vector3.ZERO,"SiegeBore" if index==0 else "WardenRotor")
	if index==0:
		var ivory := _material(Color("#c9bd9a"),.33,.39,_grain)
		var oxide := _material(Color("#b55029"),.47,.43,_grain)
		var pilot := _material(Color("#f2a447"),.15,.42,null,.68)
		var axis := Vector3(0,.052,0)
		_hull(fixture,Vector3(0,.015,-.057),Vector3(.174,.155,.275),ivory)
		_cylinder(fixture,axis+Vector3(0,0,-.295),.087,.068,.347,_black,BARREL_ROT,8)
		_cylinder(fixture,axis+Vector3(0,0,-.460),.091,.108,.128,ivory,BARREL_ROT,8)
		_cylinder(fixture,axis+Vector3(0,0,-.528),.105,.105,.010,oxide,BARREL_ROT,8)
		_cylinder(fixture,axis+Vector3(0,0,-.533),.068,.068,.002,_recess,BARREL_ROT,24)
		_hull(fixture,Vector3(0,.115,-.079),Vector3(.088,.080,.170),oxide)
		_hull(fixture,Vector3(0,.159,-.104),Vector3(.053,.011,.077),pilot)
		_hull(fixture,Vector3(0,-.069,-.325),Vector3(.142,.054,.115),_gasket)
		_hull(fixture,Vector3(0,-.071,.021),Vector3(.087,.139,.116),_black,Vector3(-.20,0,0))
		_hull(fixture,Vector3(0,.012,.130),Vector3(.129,.133,.125),_gauntlet)
		for side: float in [-1.0,1.0]:
			_hull(fixture,Vector3(side*.079,.060,-.273),Vector3(.018,.081,.192),oxide)
			for line: int in 3:
				_hull(fixture,Vector3(side*.086,.067,-.213-.040*line),Vector3(.005,.040,.013),ivory,Vector3(.25,0,0))
	else:
		var graphite := _material(Color("#303947"),.65,.39,_grain)
		var silver := _material(Color("#9db3bb"),.65,.32,_grain)
		var cyan := _material(Color("#46d6e7"),.3,.36,null,.68)
		# This stationary angular motor and belly housing stay clear of the
		# spinning prop. Its shape and palette are not the standard auto skin.
		var body := _pivot(mount,Vector3.ZERO,"WardenMotorHousing")
		_hull(body,Vector3(0,.029,-.193),Vector3(.208,.151,.440),graphite)
		_hull(body,Vector3(0,-.068,-.239),Vector3(.252,.122,.210),_black)
		_hull(body,Vector3(0,-.068,-.389),Vector3(.127,.070,.145),_gasket)
		_hull(body,Vector3(0,-.070,.024),Vector3(.082,.150,.112),_black,Vector3(-.20,0,0))
		_hull(body,Vector3(0,.033,.110),Vector3(.203,.129,.137),silver)
		_cylinder(body,Vector3(0,.043,-.453),.105,.105,.106,silver,BARREL_ROT,12)
		_cylinder(body,Vector3(0,.043,-.509),.072,.072,.015,_black,BARREL_ROT,12)
		for side: float in [-1.0,1.0]:
			_hull(body,Vector3(side*.104,.072,-.197),Vector3(.027,.056,.303),silver)
			for vent: int in 4:
				_hull(body,Vector3(side*.119,.072,-.130-.044*vent),Vector3(.005,.027,.020),cyan,Vector3(.4,0,0))
		# Oversized sci-fi carry loop. The separate animated trim below
		# is a closed decorative band, not connected to the rotor.
		var carry := _pivot(body,Vector3(0,.103,-.19),"WardenCarryLoop")
		_hull(carry,Vector3(-.054,.031,0),Vector3(.028,.074,.046),graphite,Vector3(0,0,-.18))
		_hull(carry,Vector3(.054,.031,0),Vector3(.028,.074,.046),graphite,Vector3(0,0,.18))
		_hull(carry,Vector3(0,.071,0),Vector3(.115,.027,.052),silver)
		_hull(carry,Vector3(0,.068,-.001),Vector3(.082,.029,.055),_gasket)
		# Silhouette reads as linked plates at first-person distance. The
		# graphite tabs and cyan insets are one colored mesh, not extra draws.
		var trim := StandardMaterial3D.new()
		trim.vertex_color_use_as_albedo = true
		trim.roughness = .46
		trim.metallic = .25
		var loop := MultiMesh.new()
		loop.transform_format = MultiMesh.TRANSFORM_3D
		loop.mesh = _warden_decorative_link()
		loop.instance_count = 12
		var cells := MultiMeshInstance3D.new()
		cells.name = "WardenHolographicPowerChain"
		cells.multimesh = loop
		cells.custom_aabb = AABB(Vector3(-.167,-.036,-.331),Vector3(.024,.130,.266))
		cells.material_override = trim
		cells.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(cells)
		cells.set_meta(&"decorative_arc",_warden_decorative_arc())
		_pose_warden_power_chain(cells,0.0)
		fixture.position = Vector3(0,.043,-.505)
		for n: int in 3:
			var angle := TAU*float(n)/3.0
			var point := Vector3(cos(angle),sin(angle),0)*.047
			_cylinder(fixture,point+Vector3(0,0,-.122),.018,.023,.262,silver,BARREL_ROT,12)
			_cylinder(fixture,point+Vector3(0,0,-.249),.022,.022,.025,graphite,BARREL_ROT,12)
			_cylinder(fixture,point+Vector3(0,0,-.262),.013,.013,.002,_recess,BARREL_ROT,12)
		_cylinder(fixture,Vector3(0,0,-.173),.081,.081,.028,graphite,BARREL_ROT,12)
		_cylinder(fixture,Vector3(0,0,-.191),.028,.028,.024,cyan,BARREL_ROT,12)
	return fixture

func update_reward_shell(rig: Dictionary,enabled: bool,spin: float=0.0) -> void:
	var shell := rig.get("reward_shell") as Node3D
	if not is_instance_valid(shell):
		return
	var mount: Node3D = rig.reward_mount
	var chassis: Node3D = rig.chassis
	chassis.visible = not enabled
	mount.visible = enabled
	mount.transform = chassis.transform
	if shell.name==&"WardenRotor":
		shell.rotation.z = spin
		if enabled:
			var cells := mount.get_node("WardenMotorHousing/WardenHolographicPowerChain") as MultiMeshInstance3D
			_pose_warden_power_chain(cells,spin)

func _warden_decorative_link() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Dark centered bridges overlap adjacent plates, while exposed corners
	# and the inset color keep every repeating plate legible.
	_warden_trim_tile(surface,.001,.008,.005,.024,.003,Color("#25343e"))
	_warden_trim_tile(surface,-.006,.003,.012,.014,.004,Color("#526570"))
	_warden_trim_tile(surface,-.008,-.0058,.007,.009,.003,Color("#45cdd9"))
	return surface.commit()

func _warden_trim_tile(surface: SurfaceTool,near_x: float,far_x: float,
	half_y: float,half_z: float,clip: float,tint: Color) -> void:
	var contour := PackedVector2Array([
		Vector2(-half_y,-half_z+clip),Vector2(-half_y+clip,-half_z),
		Vector2(half_y-clip,-half_z),Vector2(half_y,-half_z+clip),
		Vector2(half_y,half_z-clip),Vector2(half_y-clip,half_z),
		Vector2(-half_y+clip,half_z),Vector2(-half_y,half_z-clip)])
	for i in contour.size():
		var a := contour[i]
		var b := contour[(i+1)%contour.size()]
		var near_a := Vector3(near_x,a.x,a.y)
		var near_b := Vector3(near_x,b.x,b.y)
		var far_a := Vector3(far_x,a.x,a.y)
		var far_b := Vector3(far_x,b.x,b.y)
		var edge := b-a
		var side := Vector3(0,edge.y,-edge.x).normalized()
		for point: Vector3 in [Vector3(near_x,0,0),near_a,near_b]:
			surface.set_normal(Vector3.LEFT)
			surface.set_color(tint)
			surface.add_vertex(point)
		for point: Vector3 in [Vector3(far_x,0,0),far_b,far_a]:
			surface.set_normal(Vector3.RIGHT)
			surface.set_color(tint)
			surface.add_vertex(point)
		for point: Vector3 in [near_a,far_a,near_b,near_b,far_a,far_b]:
			surface.set_normal(side)
			surface.set_color(tint)
			surface.add_vertex(point)

func _warden_decorative_path(t: float) -> Vector3:
	return Vector3(-.155,.029+cos(t)*.042,-.198+sin(t)*.109)

func _warden_decorative_arc() -> PackedFloat32Array:
	const STEPS := 96
	var samples := PackedFloat32Array([0.0])
	var last := _warden_decorative_path(0.0)
	var distance := 0.0
	for i in range(1,STEPS+1):
		var next := _warden_decorative_path(TAU*float(i)/STEPS)
		distance += last.distance_to(next)
		samples.append(distance)
		last = next
	return samples

func _pose_warden_power_chain(cells: MultiMeshInstance3D,spin: float) -> void:
	var loop := cells.multimesh
	var samples := cells.get_meta(&"decorative_arc") as PackedFloat32Array
	var steps := samples.size()-1
	var phase := fposmod(spin*.63/TAU,1.0)
	for cell in loop.instance_count:
		# Trace equal distance rather than equal angle, so the same plate
		# size and spacing stay visible all the way through each curve.
		var distance := fposmod(phase+float(cell)/loop.instance_count,1.0)*samples[steps]
		var high := clampi(samples.bsearch(distance),1,steps)
		var t := TAU*(float(high-1)+inverse_lerp(samples[high-1],samples[high],distance))/steps
		var at := _warden_decorative_path(t)
		var direction := atan2(.042*sin(t),.109*cos(t))
		loop.set_instance_transform(cell,Transform3D(Basis(Vector3.RIGHT,direction),at))
		if cell==0:
			cells.set_meta(&"animated_first_cell",at)

func _add_suit_cuff(hand: Node3D,left: bool,ink: Material) -> void:
	# The fitted stretch cuff carries no stacking or hard luminous tabs. It
	# overlaps the tracked forearm exactly at the neutral adult wrist.
	var arm := _pivot(hand,Vector3(0,-.011,.026),"SegmentedFlightSleeve")
	_soft(arm,"cuff",Vector3.ZERO,[
		[Vector3(0,0,-.001),.028,.021],[Vector3(0,0,.015),.031,.024],
		[Vector3(0,-.003,.044),.034,.025],[Vector3(0,-.005,.061),.032,.025],
		[Vector3(0,-.005,.068),.028,.022]],_sleeve)
	var strap := _soft(arm,"strap",Vector3(0,0,.040),[
		[Vector3(0,0,-.008),.031,.024],[Vector3(0,-.001,0),.034,.027],
		[Vector3(0,-.001,.012),.035,.027],[Vector3(0,-.002,.020),.033,.025]],_gasket)
	strap.name = "CeramicWristGuard" # Legacy rig node; now a flush woven retention strap.
	_soft(arm,"tab",Vector3(.009 if left else -.009,.024,.049),[
		[Vector3(0,0,-.010),.009,.0015],[Vector3(0,0,-.007),.012,.002],
		[Vector3(0,0,.009),.012,.002],[Vector3(0,0,.011),.008,.001]],ink)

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
			pass # Colt Navy keeps its original sights and clean historical silhouette.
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
	var fingers := _tailored_hand(glove,left,"open" if open else "fist")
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
	var width := .064 if leg else .040
	var start := width*(1.0 if lower else 1.28)
	var end := width*(.80 if lower else 1.04)
	_soft(link,"link_%s_%s"%[lower,leg],Vector3.ZERO,[
		[Vector3(0,-.535,0),start*.93,start*.89],
		[Vector3(0,-.45,0),start,start*.92],
		[Vector3(0,-.19,0),lerpf(start,end,.21)*1.06,lerpf(start,end,.21)*.86],
		[Vector3(0,.14,0),lerpf(start,end,.62),lerpf(start,end,.62)*.92],
		[Vector3(0,.47,0),end,end*.91],[Vector3(0,.535,0),end*.96,end*.88]],_weave)
	link.hide()
	return link

func _soft(parent: Node3D,key: String,at: Vector3,rows: Array,paint: Material,spokes: int=12) -> MeshInstance3D:
	if not _soft_meshes.has(key):
		_soft_meshes[key] = SoftLimb.sweep(rows,spokes)
	return _mesh(parent,at,_soft_meshes[key],paint,Vector3.ZERO)

func _fit_grip(hand: Node3D,role: int,side: float,front: bool,frame: Transform3D=Transform3D.IDENTITY,profile: Vector4=Vector4.ZERO) -> Node3D:
	var holder := _pivot(hand,Vector3.ZERO,"ContactGrip")
	var at := frame if front else hand.transform
	var to_hand := at.affine_inverse()
	var mode := "front" if front else "rear"
	var key := "%s_%d_%d"%[mode,role,int(side)]
	if profile!=Vector4.ZERO:
		key += "_approved"
	var palm: Array[Vector3] = FittedGrips.front_palm(role,profile) if front else FittedGrips.rear_palm(role,side)
	var palm_rows := []
	for i in palm.size():
		var width: float = [.027,.038,.042,.041,.031][i]
		var thickness: float = [.020,.025,.029,.027,.021][i]
		palm_rows.append([to_hand*palm[i],width,thickness])
	_soft(holder,key+"_padded_palm",Vector3.ZERO,palm_rows,_glove).name = "ClosedPalm"
	for digit in 4:
		var path: Array[Vector3] = FittedGrips.long_gun_front(role,digit,profile) if front else FittedGrips.rear_finger(role,digit,side)
		var radius: float = [.0103,.011,.010,.009][digit]
		_fitted_digit(holder,key+"_digit_%d"%digit,path,to_hand,radius).name = "ContactFinger%d"%digit
	var opposed: Array[Vector3] = FittedGrips.front_thumb(role,profile) if front else FittedGrips.rear_thumb(role,side)
	_fitted_digit(holder,key+"_thumb",opposed,to_hand,.014).name = "OpposedThumb"
	return holder

func _fitted_digit(parent: Node3D,key: String,path: Array[Vector3],local: Transform3D,radius: float) -> MeshInstance3D:
	var rows := []
	for i in path.size():
		var amount := float(i)/float(path.size()-1)
		var taper := (1.0-amount*.23) if amount<1.0 else .17
		if i==0:
			taper = .92
		rows.append([local*path[i],radius*taper,radius*taper*.86])
	return _soft(parent,key,Vector3.ZERO,rows,_glove,12)

func _tailored_hand(hand: Node3D,left: bool,style: String) -> Array[Node3D]:
	var side := -1.0 if left else 1.0
	var fitted := _pivot(hand,Vector3.ZERO,"PaddedGlove")
	var broadside := style=="support" or style=="pistol_cup"
	if broadside:
		# Foregrip palms are cupped around the rail rather than pointing a
		# spread fan down the barrel. Separate finger lengths stay readable.
		fitted.rotation.z = -.76 if style=="support" else -.73
		fitted.rotation.y = -.36 if style=="support" else -.16
		fitted.position = Vector3(.002,.012,.001)
	elif style=="trigger":
		fitted.rotation = Vector3(.12,side*.32,-side*.36)
	var palm := _soft(fitted,"grip_palm",Vector3.ZERO,[
		[Vector3(0,-.010,.056),.029,.019],[Vector3(0,-.009,.045),.034,.023],
		[Vector3(-side*.003,-.012,.021),.042,.029],[Vector3(-side*.004,-.012,-.002),.047,.031],
		[Vector3(-side*.003,-.010,-.033),.044,.025],[Vector3(0,-.006,-.048),.035,.018]],_glove)
	palm.name = "PaddedPalm"
	var panel := _soft(fitted,"back_pad",Vector3(0,.022,0),[
		[Vector3(0,0,.026),.025,.003],[Vector3(0,.002,.012),.032,.006],
		[Vector3(0,.003,-.012),.036,.006],[Vector3(0,.000,-.037),.031,.004],
		[Vector3(0,-.001,-.042),.024,.002]],_gauntlet)
	panel.name = "SoftKnucklePad"
	var thumb_dir := -side
	var fingers: Array[Node3D] = []
	for i in 4:
		var x := thumb_dir*(.030-.0195*i)
		var z: float = [-.038,-.047,-.046,-.039][i]
		var finger := _pivot(fitted,Vector3(x,-.001,z),"Finger%d"%i)
		var length: float = [.069,.080,.075,.058][i]
		var reach := 1.0 if style=="open" else (.74 if style=="trigger" and i==0 else .48)
		var curl := .063 if style=="fist" else (.017 if style=="open" else (.031 if style=="trigger" and i==0 else .061))
		var fold_x := thumb_dir*(.034 if broadside else .029)
		var radius: float = [.0106,.0110,.0101,.0087][i]
		var spread: float = thumb_dir*[.006,.002,-.001,-.007][i] if style=="open" else 0.0
		_soft(finger,"finger_%s_%s_%d"%[left,style,i],Vector3.ZERO,[
			[Vector3(0,0,.008),radius*.88,radius*.93],
			[Vector3(0,0,-length*.18),radius,radius*.98],
			[Vector3(spread*.25,-curl*.17,-length*.40*reach),radius*.96,radius*.99],
			[Vector3(spread*.63+fold_x*.32,-curl*.52,-length*.68*reach),radius*.86,radius*.95],
			[Vector3(spread+fold_x*.80,-curl*.89,-length*.93*reach),radius*.82,radius*.89],
			[Vector3(spread+fold_x,-curl*.95,-length*reach),radius*.64,radius*.69],
			[Vector3(spread+fold_x*1.12,-curl*.98,-length*reach+.003),.0014,.0016]],_glove,10)
		# Bronze joint hardware follows the same animated digit rather than
		# changing the established grip/contact silhouette.
		var knuckle := SphereMesh.new()
		knuckle.radius = radius*.72
		knuckle.height = radius*1.44
		knuckle.radial_segments = 8
		knuckle.rings = 4
		_mesh(finger,Vector3(0,.006,-length*.18),knuckle,_gauntlet,Vector3.ZERO).name = "MarshalKnuckle"
		fingers.append(finger)
	var thumb := _pivot(fitted,Vector3(thumb_dir*.028,-.005,.018),"OpposedThumb")
	var pressed := style!="open"
	_soft(thumb,"thumb_%s_%s"%[left,pressed],Vector3.ZERO,[
		[Vector3(0,0,.015),.015,.013],[Vector3(thumb_dir*.013,-.001,0),.0156,.0150],
		[Vector3(thumb_dir*.024,-.013,-.019),.0136,.0135],
		[Vector3(thumb_dir*(.019 if pressed else .039),-.028,-.035),.0115,.0110],
		[Vector3(thumb_dir*(.005 if pressed else .046),-.035,-.047),.009,.0084],
		[Vector3(thumb_dir*(.000 if pressed else .048),-.036,-.052),.0017,.0014]],_glove,11)
	return fingers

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
