extends RefCounted
## Cosmetic held-assembly and rig poses. Inspection never owns the camera,
## gameplay ammo, action timers, or hit logic.

const TIMES := [1.48,1.62,1.58,1.96]
const FINGER_PIVOT := Vector3(.021,-.075,-.051)
const ZERO := Transform3D.IDENTITY
const HELD_VIEW_LAYER := preload("res://scripts/atrium_wall_mirrors.gd").HELD_VIEW_LAYER
# Inspection-only cutaway of the Farline's fictional stored charge.
# The glowing cells are theatrical game art, not operating assembly parts.
const CELL_COUNT := 12
const CELL_SIZE := .0033
const CELL_RACK_SIZE := Vector2(.102,.039)

static func _display_material(color: Color, priority: int) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Always readable in the brief close-up, like the adjacent condition label.
	material.no_depth_test = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.render_priority = priority
	return material

static func _crystal_material(main_color: Color) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_back;
uniform vec4 color : source_color;
void fragment() {
	float facet = .64 + .36 * abs(NORMAL.y * .84 + NORMAL.x * .54);
	ALBEDO = color.rgb * facet;
	ALPHA = color.a;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.render_priority = 3
	material.set_shader_parameter(&"color",main_color)
	return material

static func _rack_surface(parent: Node3D, key: String, shape: Mesh, material: Material,
		origin := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = key
	part.mesh = shape
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.layers = 1 << (HELD_VIEW_LAYER-1)
	parent.add_child(part)
	part.position = origin
	return part

static func _build_charge_rack(model: Node3D, rig: Dictionary) -> Node3D:
	var rack := Node3D.new()
	rack.name = "InspectChargeCellRack"
	model.add_child(rack)
	var cover := QuadMesh.new()
	cover.size = CELL_RACK_SIZE
	_rack_surface(rack,"CutawayBack",cover,_display_material(Color("#142135f2"),1))
	var recess := BoxMesh.new()
	recess.size = Vector3(.011,.014,.001)
	var crystal := PrismMesh.new()
	crystal.size = Vector3(CELL_SIZE*2.0,CELL_SIZE*3.50,CELL_SIZE*1.80)
	crystal.left_to_right = .5
	var empty := _display_material(Color("#314358"),2)
	var normal := _crystal_material(Color("#72ebce"))
	var charged := _crystal_material(Color("#d5a7fc"))
	var slots: Array[MeshInstance3D] = []
	var cores: Array[MeshInstance3D] = []
	for i in CELL_COUNT:
		var socket := _rack_surface(rack,"Recess%02d"%i,recess,empty,
			Vector3(((i%6)-2.5)*.015,(.5-floorf(i/6.0))*.017,.001))
		var core := _rack_surface(socket,"ChargeCrystal",crystal,normal,Vector3(0,0,.004))
		core.rotation.y = deg_to_rad(25.0)
		slots.append(socket)
		cores.append(core)
	rig["inspect_fill_slots"] = slots
	rig["inspect_fill_cores"] = cores
	rig["inspect_fill_palette"] = [normal,charged]
	rig["inspect_fill_window"] = rack
	return rack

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
	var window := rig.get("inspect_fill_window") as Node3D
	if is_instance_valid(window):
		window.hide()

static func _update_fill(rig: Dictionary, enhanced: bool,
		rounds: int, capacity: int, displayed: bool) -> void:
	var window := rig.get("inspect_fill_window") as Node3D
	if not is_instance_valid(window):
		if not displayed:
			return
		window = _build_charge_rack(rig.model,rig)
	var slots := clampi(capacity,0,CELL_COUNT)
	var occupied := clampi(rounds,0,slots)
	var state := Vector3i(occupied,slots,int(enhanced))
	if displayed and window.get_meta(&"fill_state",Vector3i(-1,-1,-1))!=state:
		window.set_meta(&"fill_state",state)
		for i in CELL_COUNT:
			rig.inspect_fill_slots[i].visible = i<slots
			var crystal: MeshInstance3D = rig.inspect_fill_cores[i]
			crystal.visible = i<occupied
			crystal.material_override = rig.inspect_fill_palette[int(enhanced)]
	# Do not let a previous frame's preview affect world clearance probes.
	window.hide()

static func fit_farline_window(rig: Dictionary,enhanced: bool,camera: Camera3D) -> void:
	var window := rig.get("inspect_fill_window") as Node3D
	var label := rig.get("inspect_readout") as Label3D
	if not is_instance_valid(window) or not is_instance_valid(label) or not label.visible:
		return
	var magazine: Node3D = rig.sleek_mag if enhanced else rig.feed
	_place_fill_on_magazine(rig.model,magazine,window,camera)

static func _magazine_art_rect(magazine: Node3D,camera: Camera3D) -> Rect2:
	# Project only the visible stored-charge casing art. The portable
	# translucency preview is not part of the mag, weapon or collision.
	var rect := Rect2()
	var initialized := false
	for part: MeshInstance3D in magazine.find_children("*","MeshInstance3D",true,false):
		if part.mesh==null or not part.is_visible_in_tree():
			continue
		var box := part.get_aabb()
		for i: int in 8:
			var p := part.to_global(box.get_endpoint(i))
			if camera.is_position_behind(p):
				continue
			var pixel := camera.unproject_position(p)
			if initialized:
				rect = rect.expand(pixel)
			else:
				rect = Rect2(pixel,Vector2.ZERO)
				initialized = true
	return rect

static func _place_fill_on_magazine(model: Node3D,magazine: Node3D,
		window: Node3D,camera: Camera3D) -> void:
	var silhouette := _magazine_art_rect(magazine,camera)
	if not silhouette.has_area():
		window.hide()
		return
	# Seat the charged-cell window inside the projected casing instead of
	# holding a detached floating diagram above the mag. Face the actual
	# view so all sockets remain legible at narrow sight and large framing.
	var depth := maxf(camera.near+.04,-camera.to_local(magazine.global_position).z)
	var facing := camera.global_basis.orthonormalized()
	var center := camera.project_position(silhouette.get_center(),depth)
	var half_span := Vector2(
		camera.unproject_position(center + facing.x*CELL_RACK_SIZE.x*.5).distance_to(silhouette.get_center()),
		camera.unproject_position(center + facing.y*CELL_RACK_SIZE.y*.5).distance_to(silhouette.get_center()))
	half_span = half_span.max(Vector2.ONE)
	var fit := (silhouette.size*.83)/(half_span*2.0)
	var panel_scale := Vector3(minf(fit.x,1.10),minf(fit.y,1.10),minf(minf(fit.x,fit.y),1.10))
	window.position = model.to_local(center)
	window.basis = model.global_basis.inverse()*facing.scaled_local(panel_scale)
	window.show()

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
	_update_fill(rig,enhanced,rounds,capacity,label.visible)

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
