extends Node3D
## Ship skin and its static structural collision. Local coordinates are Meridian deck coordinates: +Z is the ramp.
## The gameplay decks, docking clearance, glazing, and lift pods are owned by Meridian.
## Fixed geometry is grouped by finish rather than creating an instance for every panel.

const SURFACES := preload("res://scripts/surface_catalog.gd")
const SKIN_FINISH := preload("res://shaders/carrier_skin.gdshader")
const FINISH_PROFILES := [&"meridian_enamel",&"meridian_oxide",&"meridian_steel",&"",&"galvanized"]
const PRIMARY_TINTS := [Color("#859da7"),Color("#526d79"),Color.WHITE,Color.WHITE,Color("#647f89")]
const ROUGHNESS := [.53,.73,.58,.41,.60]
const METALNESS := [.43,.34,.36,.2,.43]
# Protected interiors in carrier-local deck coordinates. Arena rotates
# Meridian 180 degrees, so its west ranges are on the carrier's +X side.
# Mirror each cut to keep the underlying external plating symmetric. The
# east tutorial's deep end also intersects the mirrored Foundry bounds.
const ROOM_CLEARANCES: Array[AABB] = [
	AABB(Vector3(102.45,9.02,-20.46),Vector3(50.50,12.84,40.92)),
	AABB(Vector3(-152.95,9.02,-20.46),Vector3(50.50,12.84,40.92)),
	AABB(Vector3(33.50,9.02,-23.13),Vector3(66.00,12.84,46.26)),
	AABB(Vector3(-99.50,9.02,-23.13),Vector3(66.00,12.84,46.26)),
]

var _batches: Array[SurfaceTool] = []
var _collision_faces := PackedVector3Array()
var _split_stern_skin := false

func build() -> void:
	name = "MeridianCarrierHull"
	for i in 5:
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batches.append(batch)
	# The bow notch follows the two sides of the docking ramp rather than covering it.
	var outline := PackedVector2Array([
		Vector2(-13, 18.3), Vector2(-18, 37), Vector2(-56, 64), Vector2(-100, 53),
		Vector2(-128, 35), Vector2(-156, 22), Vector2(-166, 2), Vector2(-153, -26),
		Vector2(-124, -46), Vector2(-78, -62), Vector2(-35, -90), Vector2(0, -96),
		Vector2(35, -90), Vector2(78, -62), Vector2(124, -46), Vector2(153, -26),
		Vector2(166, 2), Vector2(156, 22), Vector2(128, 35), Vector2(100, 53),
		Vector2(56, 64), Vector2(18, 37), Vector2(13, 18.3),
	])
	var rim: Array[Vector3] = []
	var chine: Array[Vector3] = []
	var keel: Array[Vector3] = []
	for p in outline:
		rim.append(Vector3(p.x, 8.7, p.y))
		chine.append(Vector3(p.x * 0.99, 6.8, p.y * 0.97))
		# The stepped interior drops below flight deck but remains high enough to
		# leave existing pod mouths/exhausts exposed along the two wings.
		var low := 5.9 if absf(p.x) < 56.0 else 5.65
		keel.append(Vector3(p.x * 0.905, low, p.y * 0.84))
	_split_stern_skin = true
	for i in rim.size():
		var j := (i + 1) % rim.size()
		var mirrored := posmod(rim.size() - 2 - i, rim.size())
		var finish_lane := mini(i, mirrored)
		var axis := rim[j] - rim[i]
		var out := Vector3(axis.z, 0, -axis.x).normalized()
		_quad(rim[i], rim[j], chine[j], chine[i], out, 1 if finish_lane % 3 == 0 else 0)
		_quad(chine[i], chine[j], keel[j], keel[i], out + Vector3.DOWN * 0.5, 1)
		_quad(rim[i] + Vector3.UP * 0.012, Vector3(0, 8.72, -12),
			Vector3(0, 8.72, -12), rim[j] + Vector3.UP * 0.012, Vector3.UP, 0)
		_quad(keel[i], keel[j], Vector3(0, 5.9, -12), Vector3(0, 5.9, -12), Vector3.DOWN, 1)
		if i == mirrored:
			continue # the centered docking edge stays clean and symmetric
		for lane in 3:
			var t := 0.19 + float(lane) * 0.29
			var forward := 1.0 if i <= mirrored else -1.0
			var a := chine[i].lerp(chine[j], t if forward > 0.0 else 1.0 - t) + out * 0.07
			var b := a + axis.normalized() * forward * minf(1.9, axis.length() * 0.08)
			_quad(a + Vector3.UP * 0.18, b + Vector3.UP * 0.18, b + Vector3.UP * 0.52,
				a + Vector3.UP * 0.52, out, 3 if lane == 0 else 2, false)
	_split_stern_skin = false
	_skyway_skin()
	for side: float in [-1.0, 1.0]:
		_sponson(side)
		_twin_keel(side)
	_cargo_deck()
	_commit_batches()

func _twin_keel(side: float) -> void:
	# The two low, straight bodies extend fore/aft of the shared decks.
	# Their separate undersides keep the central channel visible.
	var plan := PackedVector2Array([
		Vector2(36, 54), Vector2(52, 71), Vector2(102, 70), Vector2(130, 47),
		Vector2(150, 19), Vector2(163, 1), Vector2(151, -28), Vector2(129, -59),
		Vector2(101, -85), Vector2(61, -91), Vector2(43, -79), Vector2(35, -49),
		Vector2(39, -19), Vector2(39, 31),
	])
	var cap_center := Vector3(87 * side, 8.78, -9)
	var sole_center := Vector3(87 * side, 4.0, -9)
	for i in plan.size():
		var j := (i + 1) % plan.size()
		var a := Vector3(plan[i].x * side, 8.78, plan[i].y)
		var b := Vector3(plan[j].x * side, 8.78, plan[j].y)
		var normal := Vector3(a.z - b.z, 0, b.x - a.x).normalized() * side
		var c := a.lerp(cap_center, .09)
		var d := b.lerp(cap_center, .09)
		c.y = 5.98
		d.y = 5.98
		var e := c.lerp(sole_center, .12)
		var f := d.lerp(sole_center, .12)
		e.y = 4.0
		f.y = 4.0
		_tri(a, b, cap_center, Vector3.UP, 0)
		_quad(a, b, d, c, normal, 4 if i % 3 != 1 else 0)
		_quad(c, d, f, e, normal + Vector3.DOWN * .35, 1)
		_tri(e, f, sole_center, Vector3.DOWN, 1)
		if i in [5, 6, 7, 8, 9, 10, 11, 12]:
			var offset := normal * .06
			var strip_a := a.lerp(c, .20) + offset
			var strip_b := b.lerp(d, .20) + offset
			_quad(strip_a, strip_b, strip_b.lerp(d, .08) + offset * .08,
				strip_a.lerp(c, .08) + offset * .08, normal, 2, false)

func _cargo_deck() -> void:
	# Cargo on starboard, low flight-service stack on port, outside the
	# pressurized rooms and clear of the bridge approach and lift.
	for i in 3:
		var x := 104.0 + float(i) * 15.0
		var z := -58.0 + float(i) * 10.0
		var base := Vector3(x, 8.79, z)
		_deck_block(base, Vector3(18, 2, 14), 1)
		_deck_block(base + Vector3.UP * 2.0, Vector3(16, 8.0 + i * 1.65, 12), 0)
		_deck_block(base + Vector3.UP * (10.0 + i * 1.65), Vector3(17, .8, 13), 4)
		for rib in [-.30, .30]:
			_deck_block(base + Vector3(16 * rib, 2.2, 6.07), Vector3(.6, 6, .20), 2)
	for storey in 3:
		var y := 8.79 + storey * 2.25
		var xz := Vector3(-111, y, -49)
		_deck_block(xz, Vector3(30, .36, 18), 0)
		_deck_block(xz + Vector3.UP * .36, Vector3(27, 1.89, 15.5), 1)
		_deck_block(xz + Vector3(-14.04, 1.08, 0), Vector3(.16, .19, 14.1), 2)
	_deck_block(Vector3(-111, 15.54, -49), Vector3(32, .72, 20), 4)

func _deck_block(base: Vector3, size: Vector3, finish: int) -> void:
	var x := Vector3.RIGHT * size.x * .5
	var z := Vector3.BACK * size.z * .5
	var h := Vector3.UP * size.y
	var corners: Array[Vector3] = [base - x - z, base + x - z, base + x + z, base - x + z]
	for i in 4:
		var a := corners[i]
		var b := corners[(i + 1) % 4]
		_quad(a, b, b + h, a + h, (a + b) * .5 - base, finish, false)
	_quad(corners[0] + h, corners[1] + h, corners[2] + h, corners[3] + h, Vector3.UP, finish, false)

func _skyway_skin() -> void:
	# Extended lips around the existing racetrack give the enclosed track a
	# wedge-shaped prow and split stern, without crossing the glass viewing band.
	# The Skyway already has its own closed, physical hangar. Its cosmetic
	# skins and braces must not add a second roof or steal pillar footing rays.
	var plan := PackedVector2Array([
		Vector2(0, 105), Vector2(-31, 100), Vector2(-83, 89), Vector2(-123, 79),
		Vector2(-132, 52), Vector2(-130, -42), Vector2(-124, -78), Vector2(-104, -91),
		Vector2(-67, -101), Vector2(-45, -88), Vector2(0, -82),
		Vector2(45, -88), Vector2(67, -101), Vector2(104, -91), Vector2(124, -78),
		Vector2(130, -42), Vector2(132, 52), Vector2(123, 79),
		Vector2(83, 89), Vector2(31, 100),
	])
	var upper: Array[Vector3] = []
	var lower: Array[Vector3] = []
	var coping: Array[Vector3] = []
	var crown: Array[Vector3] = []
	for p in plan:
		upper.append(Vector3(p.x, 32.6, p.y))
		lower.append(Vector3(p.x * 0.91, 27.1 if absf(p.x) < 83.0 else 27.9, p.y * 0.89))
		coping.append(Vector3(p.x * 1.047, 53.9, p.y * 1.05))
		crown.append(Vector3(p.x * 1.015, 57.62, p.y * 1.02))
	for i in plan.size():
		var j := (i + 1) % plan.size()
		var mirrored := plan.size() - 1 - i
		var finish_lane := mini(i, mirrored)
		var center := Vector3(0, 26.4, -2)
		var axis := upper[j] - upper[i]
		var out := Vector3(axis.z, 0, -axis.x).normalized()
		_quad(upper[i], upper[j], lower[j], lower[i], out + Vector3.DOWN * 0.45, 4 if finish_lane % 3 == 0 else 0, false)
		_lift_clear_tri(upper[i], upper[j], Vector3(0, 32.6, -2), Vector3.UP, 0)
		_lift_clear_tri(lower[i], lower[j], center, Vector3.DOWN, 1 if finish_lane % 3 != 0 else 4)
		_quad(coping[i], coping[j], crown[j], crown[i], out + Vector3.UP * 0.5, 0, false)
		_tri(crown[i], crown[j], Vector3(0, 59.1, -2), Vector3.UP, 0, false)
		var t := Vector3.DOWN * 0.14 + out * 0.08
		var low_a := lower[i].lerp(center, 0.18) + t
		var low_b := lower[j].lerp(center, 0.18) + t
		_quad(low_a, low_b, low_b.lerp(center, 0.021) + Vector3.DOWN * 0.019,
			low_a.lerp(center, 0.021) + Vector3.DOWN * 0.019, Vector3.DOWN, 2, false)
		for fraction: float in [0.16, 0.47, 0.78]:
			var forward := 1.0 if i <= mirrored else -1.0
			var a := lower[i].lerp(lower[j], fraction if forward > 0.0 else 1.0 - fraction) + out * 0.055 + Vector3.UP * 0.3
			var b := a + axis.normalized() * forward * minf(2.9, axis.length() * 0.11)
			_quad(a, b, b + Vector3.UP * 0.29 + out * .052,
				a + Vector3.UP * 0.29 + out * .052, out + Vector3.DOWN, 3, false)
	# Broader tapering ties merge into the upper skirt, not the glass.
	for side: float in [-1.0, 1.0]:
		var root_a := Vector3(19 * side, 19.57, 18)
		var root_b := Vector3(32 * side, 19.57, -18)
		var roof_a := Vector3(59 * side, 28.4, 58)
		var roof_b := Vector3(85 * side, 28.1, -32)
		var rise := Vector3.UP * 2.5
		_quad(root_a, root_b, roof_b, roof_a, Vector3.DOWN, 1, false)
		_quad(root_a, roof_a, roof_a + rise, root_a + rise, Vector3(0, 0, 1), 0, false)
		_quad(root_b, roof_b, roof_b + rise, root_b + rise, Vector3(0, 0, -1), 0, false)
		_quad(root_a, root_b, root_b + rise, root_a + rise, Vector3(-side, 0, 0), 1, false)
		_quad(roof_a, roof_b, roof_b + rise, roof_a + rise, Vector3(side, 0, 0), 0, false)
		_quad(root_a + rise, root_b + rise, roof_b + rise, roof_a + rise, Vector3.UP, 4, false)

func _sponson(side: float) -> void:
	# Raked shoulders sit outboard of the Skyway glass. The bright thin liner
	# follows structural edges instead of painting over the panoramic windows.
	var outer := PackedVector3Array([
		Vector3(134 * side, 8.72, 27), Vector3(156 * side, 8.72, -12),
		Vector3(140 * side, 18.8, -53), Vector3(119 * side, 34.0, -72),
		Vector3(121 * side, 48.3, -67), Vector3(127 * side, 60.1, -54),
		Vector3(135 * side, 42.8, -31), Vector3(146 * side, 22.0, 0),
	])
	var inner := PackedVector3Array()
	for p in outer:
		inner.append(Vector3(p.x - side * (8.0 if p.y < 26.0 else 3.1), p.y - 0.6, p.z - 1.0))
	var outer_center := Vector3(138 * side, 23.2, -29)
	var inner_center := outer_center - Vector3(side * 9.4, 0.7, 1.1)
	for i in outer.size():
		var j := (i + 1) % outer.size()
		_tri(outer[i], outer[j], outer_center, Vector3(side, 0.14, 0.04), 4 if i in [2, 5, 6] else 0)
		_tri(inner[i], inner[j], inner_center, Vector3(-side, -0.1, 0), 1)
		_quad(outer[i], outer[j], inner[j], inner[i], outer[i].lerp(outer[j], 0.5) - outer_center, 2)
		var a := outer[i].lerp(outer_center, 0.059) + Vector3(side * 0.09, 0, 0)
		var b := outer[j].lerp(outer_center, 0.059) + Vector3(side * 0.09, 0, 0)
		_quad(a, b, b.lerp(outer_center, 0.033) + Vector3(side * 0.018, 0, 0),
			a.lerp(outer_center, 0.033) + Vector3(side * 0.018, 0, 0), Vector3(side, 0, 0), 3, false)
	for t: float in [0.2, 0.40, 0.60, 0.80]:
		var a := outer[1].lerp(outer[2], t) + Vector3(side * 0.10, 0, 0)
		var b := outer_center.lerp(a, 0.39) + Vector3(side * 0.08, 0, 0)
		_quad(a, b, b.lerp(outer[2], 0.019) + Vector3(side * 0.015, 0, 0),
			a.lerp(outer[2], 0.019) + Vector3(side * 0.015, 0, 0), Vector3(side, 0.14, 0), 2, false)

func _lift_clear_tri(a: Vector3, b: Vector3, c: Vector3, hint: Vector3, finish: int) -> void:
	# Preserve an actual visual opening along the existing lift shaft. The
	# complement of the clearance box is four non-overlapping regions.
	const SHAFT_X := 13.0
	const SHAFT_Z := -21.95
	const CLEARANCE := 2.9
	var source: Array[Vector3] = [a, b, c]
	var left := _clip(source, 0, SHAFT_X - CLEARANCE, false)
	var right := _clip(source, 0, SHAFT_X + CLEARANCE, true)
	var middle := _clip(_clip(source, 0, SHAFT_X - CLEARANCE, true), 0, SHAFT_X + CLEARANCE, false)
	for poly: Array[Vector3] in [left,right,_clip(middle,2,SHAFT_Z-CLEARANCE,false),_clip(middle,2,SHAFT_Z+CLEARANCE,true)]:
		for i in range(1, poly.size() - 1):
			_tri(poly[0], poly[i], poly[i + 1], hint, finish, false)

func _clip(poly: Array[Vector3], axis: int, cutoff: float, keep_above: bool) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var a_in: bool = a[axis] >= cutoff if keep_above else a[axis] <= cutoff
		var b_in: bool = b[axis] >= cutoff if keep_above else b[axis] <= cutoff
		if a_in:
			result.append(a)
		if a_in != b_in:
			result.append(a.lerp(b, (cutoff - a[axis]) / (b[axis] - a[axis])))
	return result

func _tri(a: Vector3, b: Vector3, c: Vector3, hint: Vector3, finish: int, structural := true) -> void:
	_carve_room([a,b,c],0,hint,finish,structural)

func _carve_room(poly: Array[Vector3], index: int, hint: Vector3, finish: int, structural: bool) -> void:
	if poly.size()<3:
		return
	if index==ROOM_CLEARANCES.size():
		for i in range(1,poly.size()-1):
			_emit_triangle(poly[0],poly[i],poly[i+1],hint,finish,structural)
		return
	var room := ROOM_CLEARANCES[index]
	var least := poly[0]
	var most := poly[0]
	for p in poly:
		least=least.min(p)
		most=most.max(p)
	for axis in 3:
		if most[axis]<=room.position[axis] or least[axis]>=room.end[axis]:
			_carve_room(poly,index+1,hint,finish,structural)
			return
	# For each axis preserve the pieces outside the room, then keep
	# clipping the middle against the next axis. Discard only the volume
	# inside all six half-planes. No draw or camera-based hiding.
	var remaining := poly
	for axis in 3:
		_carve_room(_clip(remaining,axis,room.position[axis],false),index+1,hint,finish,structural)
		remaining = _clip(remaining,axis,room.position[axis],true)
		_carve_room(_clip(remaining,axis,room.end[axis],true),index+1,hint,finish,structural)
		remaining = _clip(remaining,axis,room.end[axis],false)
		if remaining.size()<3:
			return

func _emit_triangle(a: Vector3, b: Vector3, c: Vector3, hint: Vector3, finish: int, structural: bool) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 0.000001:
		return
	normal = normal.normalized()
	var points: Array[Vector3] = [a,b,c]
	if normal.dot(hint) < 0.0:
		normal = -normal
		points = [a,c,b]
	if _split_stern_skin:
		# Trim the center apron behind the original service rooms, including its
		# collision, so the split doesn't leave an invisible floor across the gap.
		var regions: Array = [
			_clip(points, 2, -33.0, true),
			_clip(_clip(points, 2, -33.0, false), 0, -35.0, false),
			_clip(_clip(points, 2, -33.0, false), 0, 35.0, true),
		]
		for region: Array[Vector3] in regions:
			for i in range(1, region.size() - 1):
				_render_triangle([region[0], region[i], region[i + 1]], normal, finish, structural)
		return
	_render_triangle(points, normal, finish, structural)

func _render_triangle(points: Array[Vector3], normal: Vector3, finish: int, structural: bool) -> void:
	if (points[1] - points[0]).cross(points[2] - points[0]).length_squared() < 0.000001:
		return
	if structural:
		_collision_faces.append_array(PackedVector3Array(points))
	var batch := _batches[finish]
	for p in points:
		batch.set_normal(normal)
		batch.set_color(_plating_tint(p,normal,finish))
		batch.add_vertex(p)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, hint: Vector3, finish: int, structural := true) -> void:
	_tri(a, b, c, hint, finish, structural)
	_tri(a, c, d, hint, finish, structural)

static func _plating_tint(p: Vector3, outward: Vector3, finish: int) -> Color:
	if finish == 2:
		# Reuse the existing docking-side liner, not another mesh or light.
		# Warm near the approach and cool on the rest of the carrier.
		var approach := smoothstep(15.0, 72.0, p.z)
		return Color("#77939d").lerp(Color("#d5a36b"), approach)
	if finish == 3:
		return Color.WHITE
	var primary: Color = PRIMARY_TINTS[finish]
	var low := smoothstep(.05,.95,-outward.y)
	if finish == 1 or finish == 4:
		# Broad belly wedges used to flip between near-black and sharp
		# specular white. Cooler matte panels retain depth in shade.
		var approach := smoothstep(17.0,86.0,p.z)
		primary=primary.lerp(Color("#648691"),approach*low*.62)
	# Mark the leading lip of each plate without changing its silhouette.
	var rim_top := smoothstep(28.2,32.6,p.y) * (1.0-smoothstep(33.0,42.0,p.y))
	var bow := smoothstep(43.0,101.0,p.z)*smoothstep(-.1,.6,outward.z)
	return primary.lightened(rim_top*bow*.18)

func _commit_batches() -> void:
	var skin := ArrayMesh.new()
	for i in _batches.size():
		var mat: Material
		if i==3:
			var navigation_finish := StandardMaterial3D.new()
			navigation_finish.vertex_color_use_as_albedo = true
			navigation_finish.albedo_color = Color("#8bd8d3")
			navigation_finish.roughness = ROUGHNESS[i]
			navigation_finish.metallic = METALNESS[i]
			navigation_finish.emission_enabled = true
			navigation_finish.emission = navigation_finish.albedo_color
			navigation_finish.emission_energy_multiplier = .46
			mat=navigation_finish
		else:
			var finish := ShaderMaterial.new()
			finish.shader=SKIN_FINISH
			finish.set_shader_parameter(&"base_roughness",ROUGHNESS[i])
			finish.set_shader_parameter(&"base_metalness",METALNESS[i])
			SURFACES.finish(finish,FINISH_PROFILES[i],.48,.32)
			mat=finish
		var batch := _batches[i]
		batch.set_material(mat)
		batch.commit(skin)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "CarrierSkin"
	mesh_instance.mesh = skin
	add_child(mesh_instance)
	_batches.clear()
	_build_collision()

func _build_collision() -> void:
	# Use just the primary panels, after the shared room and shaft
	# cutouts. The original deck, ramp, hangar and glass are still
	# separate solids. A single static shape leaves open air below.
	var armour := ConcavePolygonShape3D.new()
	armour.backface_collision = true
	armour.set_faces(_collision_faces)
	var collider := CollisionShape3D.new()
	collider.shape = armour
	var body := StaticBody3D.new()
	body.name = "CarrierHullCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(collider)
	add_child(body)
	_collision_faces.clear()
