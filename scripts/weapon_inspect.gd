extends RefCounted
## Cosmetic held-assembly and rig poses. Inspection never owns the camera,
## gameplay ammo, action timers, or hit logic.

const TIMES := [1.48,1.62,1.58,1.96]
const FINGER_PIVOT := Vector3(.021,-.075,-.051)
const ZERO := Transform3D.IDENTITY
const FILL_ANCHOR := Vector3(-.022,.102,.015)
const HELD_VIEW_LAYER := preload("res://scripts/atrium_wall_mirrors.gd").HELD_VIEW_LAYER
# A graphical overlay, not a change to the actual held asset. Generate
# only when occupancy changes, then reuse the texture on its visual anchor.
static func _fill_texture(occupied: int,capacity: int,enhanced: bool) -> ImageTexture:
	var graphic := Image.create_empty(96,36,false,Image.FORMAT_RGBA8)
	var base := Color("#081421f0")
	var ink := Color("#d1a2fb") if enhanced else Color("#65e9d3")
	graphic.fill(base)
	for slot in capacity:
		var cx := 11+(slot%6)*15
		var cy := 10+floori(slot/6.0)*15
		var live := slot<occupied
		for y in range(-5,6):
			for x in range(-4,5):
				var d := Vector2(x,maxf(absf(y)-2.0,0.0)).length()
				var glyph := 1.0-smoothstep(3.05,3.70,d)
				if not live:
					var inner := 1.0-smoothstep(1.85,2.40,d)
					glyph = maxf(glyph-inner,0.0)*.38+inner*.04
				var paint := base.lerp(ink,glyph)
				paint.a = base.a
				graphic.set_pixel(cx+x,cy+y,paint)
	return ImageTexture.create_from_image(graphic)

# Each sequence is a separate reveal, glance, and return. Values stay in
# view space so the actual hands and live conversion travel as one assembly.
const TRACKS := [
	[
		[.00,Vector3.ZERO,Vector3.ZERO],
		[.19,Vector3(-.18,.04,-.08),Vector3(.23,.64,-.29)],
		[.43,Vector3(-.20,.11,-.14),Vector3(.26,.81,-.55)],
		[.65,Vector3(-.14,.06,-.12),Vector3(.17,.58,-.32)],
		[.80,Vector3(-.12,.03,-.08),Vector3(-.13,.19,.16)],
		[1.00,Vector3.ZERO,Vector3.ZERO],
	], [
		[.00,Vector3.ZERO,Vector3.ZERO],
		[.18,Vector3(-.16,.08,-.12),Vector3(-.11,.58,.46)],
		[.40,Vector3(-.20,.093,-.16),Vector3(.02,.72,.68)],
		[.62,Vector3(-.19,.066,-.11),Vector3(.21,.57,-.25)],
		[.79,Vector3(-.10,.035,-.05),Vector3(.09,.25,-.32)],
		[1.00,Vector3.ZERO,Vector3.ZERO],
	], [
		[.00,Vector3.ZERO,Vector3.ZERO],
		[.17,Vector3(-.17,.10,-.14),Vector3(.12,.24,-.20)],
		[.38,Vector3(-.20,.135,-.23),Vector3(.07,.36,-.34)],
		[.63,Vector3(-.20,.13,-.23),Vector3(.05,.34,-.25)],
		[.83,Vector3(-.13,.062,-.11),Vector3(.18,.15,.11)],
		[1.00,Vector3.ZERO,Vector3.ZERO],
	], [
		[.00,Vector3.ZERO,Vector3.ZERO],
		[.21,Vector3(-.13,.067,-.17),Vector3(.15,.32,-.07)],
		[.42,Vector3(-.18,.123,-.24),Vector3(.18,.51,-.18)],
		[.62,Vector3(-.18,.134,-.23),Vector3(.13,.55,-.13)],
		[.82,Vector3(-.12,.077,-.12),Vector3(.10,.30,-.065)],
		[1.00,Vector3.ZERO,Vector3.ZERO],
	]
]

static func duration(role: int, enhanced: bool) -> float:
	return float(TIMES[clampi(role,0,TIMES.size()-1)]) + (.15 if enhanced else 0.0)

static func clear_parts(rig: Dictionary) -> void:
	for part: Array in rig.get("inspect_restore",[]):
		if is_instance_valid(part[0]):
			part[0].transform = part[1]
			part[0].visible = part[2]
	rig.erase("inspect_restore")
	var label := rig.get("inspect_readout") as Label3D
	if is_instance_valid(label):
		label.hide()
	var window := rig.get("inspect_fill_window") as MeshInstance3D
	if is_instance_valid(window):
		window.hide()

static func _update_fill(rig: Dictionary, magazine: Node3D, enhanced: bool,
		rounds: int, capacity: int, displayed: bool) -> void:
	var window := rig.get("inspect_fill_window") as MeshInstance3D
	if not is_instance_valid(window):
		if not displayed:
			return
		var panel := QuadMesh.new()
		panel.size = Vector2(.102,.039)
		var fill := StandardMaterial3D.new()
		fill.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fill.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		fill.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fill.no_depth_test = true
		fill.cull_mode = BaseMaterial3D.CULL_DISABLED
		fill.render_priority = 1
		window = MeshInstance3D.new()
		window.name = "InspectChargeCellWindow"
		window.mesh = panel
		window.material_override = fill
		window.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		window.layers = 1 << (HELD_VIEW_LAYER-1)
		rig.model.add_child(window)
		rig["inspect_fill_window"] = window
	var material := window.material_override as StandardMaterial3D
	var slots := clampi(capacity,0,12)
	var occupied := clampi(rounds,0,slots)
	var state := Vector3i(occupied,slots,int(enhanced))
	if displayed and window.get_meta(&"fill_state",Vector3i(-1,-1,-1))!=state:
		window.set_meta(&"fill_state",state)
		material.albedo_texture = _fill_texture(occupied,slots,enhanced)
	window.position = magazine.transform * FILL_ANCHOR
	window.visible = displayed

static func pose_parts(rig: Dictionary,role: int,time: float,enhanced: bool,rounds: int,capacity: int) -> void:
	if role not in [2,3]:
		return
	var t := clampf(time/duration(role,enhanced),0.0,1.0)
	var hand: Node3D = rig.offhand
	if role==2:
		var chassis: Node3D = rig.chassis
		var secondary: Node3D = rig.secondary
		rig["inspect_restore"] = [[chassis,chassis.transform,chassis.visible],
			[secondary,secondary.transform,secondary.visible],[hand,hand.transform,hand.visible]]
		var spin := clampf(inverse_lerp(.145,.87,t),0.0,1.0)
		var easing := spin*spin*spin*(spin*(spin*6.0-15.0)+10.0)
		var twist := Basis(Vector3.RIGHT,3.0*TAU*easing)
		chassis.transform = Transform3D(twist,FINGER_PIVOT-twist*FINGER_PIVOT)
		# The pivot rides the right index finger. Don't drag the deployed
		# offhand weapon along with the right-hand twirl.
		secondary.transform = chassis.transform.affine_inverse()*secondary.transform
		if not enhanced:
			var peel := smoothstep(.12,.26,t)*(1.0-smoothstep(.73,.91,t))
			hand.position += Vector3(-.17,-.11,.072)*peel
			hand.rotation += Vector3(-.31,.28,-.18)*peel
		return

	var magazine: Node3D = rig.sleek_mag if enhanced else rig.feed
	var fitted: Node3D = rig.fitted_support
	var padded: Node3D = hand.get_node("PaddedGlove")
	rig["inspect_restore"] = [[magazine,magazine.transform,magazine.visible],
		[hand,hand.transform,hand.visible],[fitted,fitted.transform,fitted.visible],
		[padded,padded.transform,padded.visible]]
	var grip := smoothstep(.10,.28,t)*(1.0-smoothstep(.81,.96,t))
	var clear := smoothstep(.28,.39,t)*(1.0-smoothstep(.72,.81,t))
	var lift := smoothstep(.39,.51,t)*(1.0-smoothstep(.62,.72,t))
	# Lower the magazine clear of its well before bringing its top up to
	# eye level. The same magazine follows this path back without a reload.
	magazine.position += Vector3(0,-.146,.014)*clear+Vector3(-.169,.080,.156)*lift
	magazine.rotation += Vector3(.42,-.26,-.24)*lift
	hand.position = hand.position.lerp(magazine.transform*Vector3(-.046,-.044,.034),grip)
	hand.rotation = hand.rotation.lerp(Vector3(.60,.15,-.87)+magazine.rotation*.53,grip)
	fitted.visible = grip<.20
	padded.visible = not fitted.visible

	var label := rig.get("inspect_readout") as Label3D
	if not is_instance_valid(label):
		label = Label3D.new()
		label.name = "InspectMagazineReadout"
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.font_size = 28
		label.outline_size = 7
		label.pixel_size = .00165
		label.modulate = Color("#c7fef1")
		label.outline_modulate = Color("#121e29")
		rig.model.add_child(label)
		rig["inspect_readout"] = label
	label.position = magazine.transform*Vector3(-.022,.067,.015)
	label.text = "%d / %d"%[rounds,capacity]
	label.visible = lift>.73
	_update_fill(rig,magazine,enhanced,rounds,capacity,label.visible)

static func sample(role: int, time: float, enhanced: bool) -> Transform3D:
	var elapsed := time/duration(role,enhanced)
	if elapsed<=0.0 or elapsed>=1.0:
		return ZERO
	if role == 2:
		# One continuous sweep, with zero velocity at both endpoints.
		# Unlike adjacent eased keys, it doesn't brake between glimpses.
		var arch := pow(sin(PI*elapsed),2.0)
		var turn := sin(TAU*elapsed)*arch
		var at := Vector3(-.205,.128,-.202)*arch+Vector3(.049,-.015,.046)*turn
		var angles := Vector3(.145,.39,-.29)*arch+Vector3(-.24,.14,-.27)*turn
		return Transform3D(Basis.from_euler(angles),at)
	var track: Array = TRACKS[clampi(role,0,TRACKS.size()-1)]
	for i in range(1,track.size()):
		var into: Array = track[i]
		if elapsed>float(into[0]):
			continue
		var from: Array = track[i-1]
		var weight := smoothstep(float(from[0]),float(into[0]),elapsed)
		var at := Vector3(from[1]).lerp(Vector3(into[1]),weight)
		var rot := Vector3(from[2]).lerp(Vector3(into[2]),weight)
		if enhanced:
			var show := smoothstep(0.0,.23,elapsed)*(1.0-smoothstep(.76,1.0,elapsed))
			var spread := .10 if role==2 else .06
			# A live transformation can be wider or taller than stock.
			# Give the deployed model clearance without folding any pieces.
			at += Vector3(.025,-.025,-spread)*show
			rot *= lerpf(1.0,.78,show)
		return Transform3D(Basis.from_euler(rot),at)
	return ZERO
