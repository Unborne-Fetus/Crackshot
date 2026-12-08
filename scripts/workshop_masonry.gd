extends RefCounted
## Baked visual-only relief for the workshop masonry faces. Real bevels
## live BELOW the existing contact plane, so pads and walls keep one flat
## collider each. Polygon count is bounded independently of room population.

const CATALOG := preload("res://scripts/surface_catalog.gd")
const GRAIN_SHADER := preload("res://shaders/workshop_masonry.gdshader")

const BRICKS := {
	&"brick_fired": Color("#a65e41"), &"brick_mineral": Color("#a28a6d"), &"brick_sooted": Color("#776252"), &"cinder_block": Color("#7c8381")
}
const COBBLES := {&"cobble_dry": Color("#8f8679"), &"cobble_mossed": Color("#7b8270")}
# Three ceramic faces plus three distinct floor finishes. The fourth
# component encodes the finish class for the shared shader.
const TILES := {
	&"ceramic_tile": Color(.63,.48,.36,.125),
	&"porcelain_tile": Color(.83,.84,.80,.125),
	&"celadon_enamel_tile": Color(.37,.64,.52,.125)
}
const TIMBER := {
	&"parquet_staggered": Color(.53,.34,.20,.375),
	&"end_grain": Color(.59,.43,.28,.375),
	&"parquet_diagonal": Color(.62,.40,.25,.375),
	&"painted_wood": Color(.39,.49,.52,.375),
	&"oiled_wood": Color(.43,.27,.16,.375),
	&"knotty_timber": Color(.47,.32,.19,.375),
	&"charred_wood": Color(.24,.21,.19,.375),
	&"wet_wood": Color(.29,.20,.14,.375)
}
const PANELS := {
	&"streaked_slabs": Color(.48,.52,.53,.25),
	&"terrazzo": Color(.66,.63,.54,.25),
	&"chipped_enamel": Color(.49,.60,.63,.1875),
	&"orchid_vein_slate": Color(.42,.34,.46,.25),
	&"rose_ash_terrazite": Color(.63,.45,.43,.25),
	&"galvanized": Color(.57,.62,.65,.28125),
	&"milled_steel": Color(.42,.48,.52,.28125),
	&"meridian_steel": Color(.40,.48,.51,.28125),
	&"concrete": Color(.48,.47,.43,.25),
	&"aluminum": Color(.68,.70,.72,.28125),
	&"meridian_enamel": Color(.21,.37,.41,.1875),
	&"meridian_oxide": Color(.40,.25,.20,.25),
	&"layered_rock": Color(.39,.32,.26,.25),
	&"veined_stone": Color(.32,.35,.37,.25),
	&"verdigris_copper": Color(.35,.51,.43,.28125),
	&"patinated_bronze": Color(.45,.35,.24,.28125),
	&"hammered_nickel": Color(.64,.67,.65,.28125),
	&"fractured_rock": Color(.32,.34,.36,.25),
	&"cracked_iron_clay": Color(.52,.31,.23,.25),
	&"sheared_sandstone": Color(.63,.47,.32,.25),
	&"shale_gravel": Color(.42,.43,.39,.25),
	&"salt_pan": Color(.77,.75,.66,.25),
	&"volcanic_scoria": Color(.29,.24,.22,.25),
	&"verdigris_pumice": Color(.36,.48,.39,.25),
	&"snowy_rock": Color(.61,.67,.70,.25),
	&"tar_shale": Color(.25,.27,.29,.25),
}
const RUBBER := {&"ribbed_rubber": Color(.25,.29,.30,.45)}
const ROOFING := {
	&"slate_shingles": Color(.33,.37,.44,.25),
	&"terracotta_roof": Color(.63,.31,.20,.25),
	&"solar_cell_grid": Color(.18,.31,.47,.125),
}
# Only continuous finishes use their original atlas grain. Patterned brick,
# tile, parquet and shingle specimens keep neutral grain so their physical
# joints do not acquire a second, painted-on set of seams.
const AUTHORED_GRAIN := [&"aluminum",&"galvanized",&"milled_steel",&"meridian_steel",&"meridian_oxide",&"layered_rock",&"veined_stone",&"verdigris_copper",&"patinated_bronze",&"hammered_nickel",&"fractured_rock",&"cracked_iron_clay",&"sheared_sandstone",&"shale_gravel",&"salt_pan",&"volcanic_scoria",&"verdigris_pumice",&"snowy_rock",&"tar_shale"]
const WALL_DEPTH := .035
# Pad tops sit 35 mm over the neutral deck. Keep every visible grout
# face above that deck so the two horizontal surfaces cannot z-fight.
const FLOOR_DEPTH := .025

static func has_floor(key: StringName) -> bool:
	return BRICKS.has(key) or COBBLES.has(key) or TILES.has(key) or TIMBER.has(key) or RUBBER.has(key) or PANELS.has(key) or ROOFING.has(key)

static func has_wall(key: StringName) -> bool:
	return BRICKS.has(key) or COBBLES.has(key) or TILES.has(key) or ROOFING.has(key) or TIMBER.has(key) or RUBBER.has(key) or key in [&"streaked_slabs",&"chipped_enamel",&"orchid_vein_slate",&"rose_ash_terrazite",&"galvanized",&"milled_steel",&"meridian_steel",&"concrete",&"aluminum",&"meridian_enamel",&"meridian_oxide",&"layered_rock",&"veined_stone",&"verdigris_copper",&"patinated_bronze",&"hammered_nickel",&"fractured_rock",&"cracked_iron_clay",&"sheared_sandstone",&"shale_gravel",&"salt_pan",&"volcanic_scoria",&"verdigris_pumice",&"snowy_rock",&"tar_shale",&"terrazzo"]

static func grain_id(key: StringName) -> int:
	return CATALOG.id(key) if key in AUTHORED_GRAIN else CATALOG.id(&"concrete")

static func timber_profile(key: StringName) -> int:
	# Stable IDs for the shared shader, independent of catalogue ordering.
	return [&"parquet_staggered",&"end_grain",&"parquet_diagonal",&"painted_wood",&"oiled_wood",&"knotty_timber",&"charred_wood",&"wet_wood"].find(key)+1

static func build(floors: Array[Dictionary], walls: Array[Dictionary], pad_size: Vector3, wall_size: Vector3) -> MeshInstance3D:
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for item: Dictionary in floors:
		out.set_uv(Vector2(float(grain_id(item.key)+1),float(timber_profile(item.key))))
		var at: Vector3 = item.at
		# X and -Z give the floor the same front-face orientation as the wall.
		var plane := Transform3D(Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP),
			at+Vector3.UP*pad_size.y*.5)
		var span := Vector2(pad_size.x,pad_size.z)
		var bed := _cobble_bed(item.key)
		if BRICKS.has(item.key):
			# The floor uses the same physical brick dimensions and finish
			# as the climb board, in alternating, staggered running courses.
			_bricks(out,plane,span,item.key,FLOOR_DEPTH,true)
			bed = Color("#766d5f")
		elif COBBLES.has(item.key):
			_cobbles(out,plane,span,item.key,FLOOR_DEPTH)
		else:
			bed = _panel_finish(out,plane,span,item.key,FLOOR_DEPTH)
		out.set_uv(Vector2(float(CATALOG.id(&"concrete")+1),0.0))
		_base(out,plane,span,pad_size.y,bed,FLOOR_DEPTH)
	for item: Dictionary in walls:
		out.set_uv(Vector2(float(grain_id(item.key)+1),float(timber_profile(item.key))))
		var at: Vector3 = item.at
		var plane := Transform3D(Basis.IDENTITY,at+Vector3.BACK*wall_size.z*.5)
		var span := Vector2(wall_size.x,wall_size.y)
		var bed := Color("#766d5f")
		if BRICKS.has(item.key):
			_bricks(out,plane,span,item.key,WALL_DEPTH)
		elif COBBLES.has(item.key):
			_cobbles(out,plane,span,item.key,WALL_DEPTH)
			bed = _cobble_bed(item.key)
		else:
			bed = _panel_finish(out,plane,span,item.key,WALL_DEPTH)
		out.set_uv(Vector2(float(CATALOG.id(&"concrete")+1),0.0))
		_base(out,plane,span,wall_size.z,bed,WALL_DEPTH)
	var finish := ShaderMaterial.new()
	finish.shader = GRAIN_SHADER
	finish.set_shader_parameter(&"grain_slot",CATALOG.id(&"concrete"))
	out.set_material(finish)
	var detail := MeshInstance3D.new()
	detail.name = "MasonryDetail"
	# One static, non-shadow-casting surface. Baked normals preserve corner
	# silhouettes and sidewalls in Compatibility without parallax shaders.
	out.index()
	detail.mesh = out.commit()
	detail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return detail

static func _base(out: SurfaceTool, plane: Transform3D, size: Vector2, thickness: float, color: Color, joint_depth: float) -> void:
	var shape := _rectangle(-size*.5,size*.5)
	_face(out,plane,shape,-joint_depth,color)
	for i: int in range(shape.size()):
		var a := shape[i]
		var b := shape[(i+1)%shape.size()]
		_quad(out,plane,Vector3(a.x,a.y,-joint_depth),Vector3(a.x,a.y,-thickness),
			Vector3(b.x,b.y,-thickness),Vector3(b.x,b.y,-joint_depth),color)
	# The far side is visible from behind the climb block and under the pad edge.
	shape.reverse()
	_face(out,plane,shape,-thickness,color.lightened(.07))

static func _bricks(out: SurfaceTool, plane: Transform3D, size: Vector2, key: StringName, joint_depth: float, ground: bool = false) -> void:
	var cols := 7
	var rows := 18 if ground else 15
	if key==&"cinder_block":
		cols=5
		rows=10 if ground else 9
	var unit := size/Vector2(cols,rows)
	var inset := Vector2(.007,.009)
	var base: Color = BRICKS[key]
	var half := size*.5
	var random := RandomNumberGenerator.new()
	random.seed = 866
	for row: int in range(rows):
		for col: int in range(-1,cols):
			var start := -half+unit*Vector2(float(col)+float(row%2)*.5,row)
			var lower := (start+inset).max(-half)
			var upper := (start+unit-inset).min(half)
			if upper.x-lower.x<.04:
				continue
			var light := random.randf_range(-.14,.14)
			var paint := base.lightened(light) if light>0. else base.darkened(-light)
			_piece(out,plane,_rectangle(lower,upper),.075,random.randf_range(-.009 if ground else -.011,-.001),paint,joint_depth)

static func _cobble_bed(key: StringName) -> Color:
	return Color("#625c52") if key==&"cobble_dry" else Color("#48573c")

static func _cobbles(out: SurfaceTool, plane: Transform3D, size: Vector2, key: StringName, depth: float) -> void:
	# Identical approximate stone scale and seeded stone palette on both
	# surfaces, with geometry adapted to each specimen's dimensions.
	var count := Vector2i(10,roundi(size.y/.315))
	var unit := size/Vector2(count)
	var half := size*.5
	var random := RandomNumberGenerator.new()
	random.seed = 7124
	var points := PackedVector2Array()
	for row: int in range(count.y):
		for col: int in range(count.x):
			points.append(-half+unit*Vector2(col+random.randf_range(.17,.83),row+random.randf_range(.17,.83)))
	for i: int in range(points.size()):
		var center := points[i]
		var shape := _rectangle(-half,half)
		var row := floori(float(i)/count.x)
		var col := i%count.x
		# With one point in each uniformly-sized cell and bounded jitter,
		# every bisector which could reach the central cell is within ±2.
		for r: int in range(maxi(row-2,0),mini(row+3,count.y)):
			for c: int in range(maxi(col-2,0),mini(col+3,count.x)):
				var peer := r*count.x+c
				if peer!=i:
					var vector := points[peer]-center
					shape = _clip(shape,center,vector.normalized(),vector.length()*.5-.005)
		var shade: Color = COBBLES[&"cobble_dry"]
		var tone := random.randf_range(-.19,.17)
		shade = shade.lightened(tone) if tone>0. else shade.darkened(-tone)
		var moss := random.randf()
		if key==&"cobble_mossed":
			shade = shade.lerp(Color("#667653"),smoothstep(.12,.88,moss)*.72)
		_piece(out,plane,shape,.14,random.randf_range(-.012,-.001),shade,depth)

# Closed beveled cells, never raised above the established contact plane.
# Materials share a single draw call but carry different roughness and grain.
static func _panel_finish(out: SurfaceTool,plane: Transform3D,size: Vector2,key: StringName,depth: float) -> Color:
	var tint: Color
	var cells := Vector2i(8,10)
	var inset := Vector2(.009,.009)
	var stagger := false
	var bevel := .09
	if TILES.has(key):
		tint=TILES[key]
		if key==&"porcelain_tile":
			cells=Vector2i(6,8)
			bevel=.045
		elif key==&"celadon_enamel_tile":
			cells=Vector2i(10,8)
			bevel=.14
	elif TIMBER.has(key):
		tint=TIMBER[key]
		cells=Vector2i(12,8) if key==&"end_grain" else Vector2i(5,14)
		if key==&"painted_wood":
			cells=Vector2i(6,10)
		elif key==&"oiled_wood":
			cells=Vector2i(10,5)
		elif key==&"parquet_diagonal":
			cells=Vector2i(7,10)
		elif key==&"knotty_timber":
			cells=Vector2i(9,6)
		elif key==&"charred_wood":
			cells=Vector2i(8,7)
		elif key==&"wet_wood":
			cells=Vector2i(6,9)
		inset=Vector2(.006,.006)
		stagger=key in [&"parquet_staggered",&"parquet_diagonal"]
		bevel=.055
	elif PANELS.has(key):
		tint=PANELS[key]
		match key:
			&"streaked_slabs":
				cells=Vector2i(5,10)
				inset=Vector2(.011,.010)
				stagger=true
				bevel=.065
			&"terrazzo":
				cells=Vector2i(7,8)
				inset=Vector2(.005,.005)
				bevel=.045
			&"chipped_enamel":
				cells=Vector2i(7,8)
				inset=Vector2(.009,.012)
				bevel=.12
			&"orchid_vein_slate":
				cells=Vector2i(5,8)
				inset=Vector2(.011,.010)
				stagger=true
				bevel=.12
			&"rose_ash_terrazite":
				cells=Vector2i(6,7)
				inset=Vector2(.006,.006)
				bevel=.06
			&"galvanized":
				cells=Vector2i(5,7)
				inset=Vector2(.010,.008)
				stagger=true
				bevel=.14
			&"milled_steel":
				cells=Vector2i(4,9)
				inset=Vector2(.009,.006)
				bevel=.055
			&"meridian_steel":
				cells=Vector2i(6,6)
				inset=Vector2(.010,.010)
				bevel=.10
			&"concrete":
				cells=Vector2i(4,5)
				inset=Vector2(.016,.012)
				bevel=.14
			&"aluminum":
				cells=Vector2i(5,5)
				inset=Vector2(.006,.008)
				bevel=.06
			&"meridian_enamel":
				cells=Vector2i(6,5)
				inset=Vector2(.009,.011)
				bevel=.10
			&"meridian_oxide":
				cells=Vector2i(5,6)
				inset=Vector2(.014,.012)
				stagger=true
				bevel=.13
			&"layered_rock":
				cells=Vector2i(3,10)
				inset=Vector2(.010,.012)
				stagger=true
				bevel=.16
			&"veined_stone":
				cells=Vector2i(5,6)
				inset=Vector2(.008,.008)
				stagger=true
				bevel=.09
			&"verdigris_copper":
				cells=Vector2i(4,6)
				inset=Vector2(.011,.006)
				bevel=.11
			&"patinated_bronze":
				cells=Vector2i(5,5)
				inset=Vector2(.009,.009)
				stagger=true
				bevel=.15
			&"hammered_nickel":
				cells=Vector2i(6,6)
				inset=Vector2(.007,.007)
				stagger=true
				bevel=.18
			&"fractured_rock":
				cells=Vector2i(4,5)
				inset=Vector2(.015,.012)
				stagger=true
				bevel=.16
			&"cracked_iron_clay":
				cells=Vector2i(5,5)
				inset=Vector2(.008,.011)
				stagger=true
				bevel=.10
			&"sheared_sandstone":
				cells=Vector2i(3,7)
				inset=Vector2(.009,.012)
				stagger=true
				bevel=.12
			&"shale_gravel":
				cells=Vector2i(5,5)
				inset=Vector2(.012,.013)
				stagger=true
				bevel=.18
			&"salt_pan":
				cells=Vector2i(5,4)
				inset=Vector2(.006,.009)
				stagger=true
				bevel=.07
			&"volcanic_scoria":
				cells=Vector2i(5,5)
				inset=Vector2(.013,.012)
				stagger=true
				bevel=.19
			&"verdigris_pumice":
				cells=Vector2i(4,5)
				inset=Vector2(.012,.011)
				stagger=true
				bevel=.16
			&"snowy_rock":
				cells=Vector2i(5,5)
				inset=Vector2(.007,.009)
				stagger=true
				bevel=.11
			&"tar_shale":
				cells=Vector2i(3,7)
				inset=Vector2(.010,.006)
				stagger=true
				bevel=.085
	elif ROOFING.has(key):
		tint=ROOFING[key]
		cells=Vector2i(8,8) if key==&"slate_shingles" else (Vector2i(10,6) if key==&"terracotta_roof" else Vector2i(6,10))
		stagger=key==&"slate_shingles"
		bevel=.18 if key==&"terracotta_roof" else .08
		inset=Vector2(.014,.010)
	else:
		tint=RUBBER[key]
		cells=Vector2i(5,18)
		inset=Vector2(.014,.023)
		bevel=.20
	var half := size*.5
	var unit := size/Vector2(cells)
	var random := RandomNumberGenerator.new()
	random.seed=11917+CATALOG.id(key)*13
	for row in cells.y:
		for col in range(-1 if stagger else 0,cells.x):
			var shift := .5*float(row%2) if stagger else 0.
			var start := -half+unit*Vector2(float(col)+shift,float(row))
			var lo := (start+inset).max(-half)
			var hi := (start+unit-inset).min(half)
			if hi.x-lo.x<.035 or hi.y-lo.y<.035:
				continue
			var tone := random.randf_range(-.09,.09)
			var paint := tint.lightened(tone) if tone>0. else tint.darkened(-tone)
			# Different metallic patinas and stone bands remain visible on
			# the beveled faces instead of all using identical grey tiles.
			if key==&"layered_rock":
				paint=paint.lerp(Color(.64,.49,.32),.12+.14*float(row%3))
			elif key==&"veined_stone":
				paint=paint.lerp(Color(.69,.71,.66),.08+.10*float(posmod(row+col,3)))
			elif key==&"verdigris_copper":
				paint=paint.lerp(Color(.66,.36,.21),random.randf_range(.06,.47))
			elif key==&"patinated_bronze":
				paint=paint.lerp(Color(.24,.42,.35),random.randf_range(.06,.35))
			elif key==&"hammered_nickel":
				paint=paint.lerp(Color(.82,.84,.79),random.randf_range(.02,.22))
			elif key==&"fractured_rock":
				paint=paint.lerp(Color(.18,.22,.26),.12+.11*float(posmod(row+col,3)))
			elif key==&"cracked_iron_clay":
				paint=paint.lerp(Color(.67,.41,.27),random.randf_range(.08,.23))
			elif key==&"sheared_sandstone":
				paint=paint.lerp(Color(.79,.63,.43),.12+.11*float(row%3))
			elif key==&"shale_gravel":
				paint=paint.lerp(Color(.27,.30,.31),random.randf_range(.05,.27))
			elif key==&"salt_pan":
				paint=paint.lerp(Color(.94,.90,.76),random.randf_range(.12,.36))
			elif key==&"volcanic_scoria":
				paint=paint.lerp(Color(.49,.29,.23),random.randf_range(.05,.28))
			elif key==&"verdigris_pumice":
				paint=paint.lerp(Color(.56,.65,.53),random.randf_range(.08,.31))
			elif key==&"snowy_rock":
				paint=paint.lerp(Color(.88,.91,.93),random.randf_range(.12,.44))
			elif key==&"tar_shale":
				paint=paint.lerp(Color(.42,.44,.45),.09+.12*float(row%3))
			paint.a=tint.a
			var poly := _rectangle(lo,hi)
			if key==&"parquet_diagonal":
				for vertex in poly.size():
					poly[vertex].x+=poly[vertex].y*.21
				poly=_clip(poly,Vector2.ZERO,Vector2.RIGHT,half.x)
				poly=_clip(poly,Vector2.ZERO,Vector2.LEFT,half.x)
			if key in [&"layered_rock",&"veined_stone",&"hammered_nickel",&"fractured_rock",&"cracked_iron_clay",&"sheared_sandstone",&"shale_gravel",&"salt_pan",&"volcanic_scoria",&"verdigris_pumice",&"snowy_rock",&"tar_shale"]:
				# Inset clipped corners give the new stones and hammered
				# panels a distinct irregular relief, within their own cells.
				var center := (lo+hi)*.5
				var diagonal := Vector2(.7,.7).normalized()
				var limit := (hi-lo).dot(diagonal)*.5
				poly=_clip(poly,center,diagonal,limit-random.randf_range(.014,.025))
				poly=_clip(poly,center,-diagonal,limit-random.randf_range(.010,.024))
			_piece(out,plane,poly,bevel,random.randf_range(-.006,-.001),paint,depth)
	var joint := tint.darkened(.36)
	joint.a=tint.a
	return joint

static func _clip(poly: PackedVector2Array, center: Vector2, axis: Vector2, limit: float) -> PackedVector2Array:
	var cut := PackedVector2Array()
	if poly.is_empty():
		return cut
	var prev := poly[-1]
	var p := (prev-center).dot(axis)-limit
	for next: Vector2 in poly:
		var q := (next-center).dot(axis)-limit
		if (p<=0.)!=(q<=0.):
			cut.append(prev.lerp(next,p/(p-q)))
		if q<=0.:
			cut.append(next)
		prev = next
		p = q
	return cut

static func _rectangle(lo: Vector2, hi: Vector2) -> PackedVector2Array:
	# Clockwise front face (Godot convention).
	return PackedVector2Array([lo,Vector2(lo.x,hi.y),hi,Vector2(hi.x,lo.y)])

static func _piece(out: SurfaceTool, plane: Transform3D, poly: PackedVector2Array, bevel: float, height: float,
		color: Color, joint_depth: float) -> void:
	if poly.size()<3:
		return
	var center := Vector2.ZERO
	for p: Vector2 in poly:
		center+=p
	center/=float(poly.size())
	var tip := PackedVector2Array()
	for p: Vector2 in poly:
		tip.append(p.lerp(center,bevel))
	_face(out,plane,tip,height,color)
	var side_color := color.darkened(.21)
	for i: int in range(poly.size()):
		var j := (i+1)%poly.size()
		var a := tip[i]
		var b := tip[j]
		var c := poly[j]
		var d := poly[i]
		_quad(out,plane,Vector3(a.x,a.y,height),Vector3(d.x,d.y,-joint_depth),
			Vector3(c.x,c.y,-joint_depth),Vector3(b.x,b.y,height),side_color)

static func _face(out: SurfaceTool, plane: Transform3D, points: PackedVector2Array, z: float, color: Color) -> void:
	for i: int in range(1,points.size()-1):
		_tri(out,plane,Vector3(points[0].x,points[0].y,z),Vector3(points[i].x,points[i].y,z),
			Vector3(points[i+1].x,points[i+1].y,z),color)

static func _quad(out: SurfaceTool, plane: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	# The bevel sides and base walls are planar. Their two independent
	# cross products can differ by float roundoff, blocking SurfaceTool's
	# exact vertex deduplication. Share one normal only when coplanar.
	var first := (c-a).cross(b-a)
	var second := (d-a).cross(c-a)
	if first.length_squared()>=.000000000001 and second.length_squared()>=.000000000001:
		var n := first.normalized()
		if n.dot(second.normalized())>.999999:
			_set_face_attributes(out,plane,color,n)
			var pa := plane*a
			var pc := plane*c
			out.add_vertex(pa)
			out.add_vertex(plane*b)
			out.add_vertex(pc)
			out.add_vertex(pa)
			out.add_vertex(pc)
			out.add_vertex(plane*d)
			return
	_tri(out,plane,a,b,c,color)
	_tri(out,plane,a,c,d,color)

static func _tri(out: SurfaceTool, plane: Transform3D, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var normal := (c-a).cross(b-a)
	if normal.length_squared()<.000000000001:
		return
	_emit_triangle(out,plane,a,b,c,color,normal.normalized())

static func _emit_triangle(out: SurfaceTool, plane: Transform3D, a: Vector3, b: Vector3, c: Vector3, color: Color, normal: Vector3) -> void:
	_set_face_attributes(out,plane,color,normal)
	out.add_vertex(plane*a)
	out.add_vertex(plane*b)
	out.add_vertex(plane*c)

static func _set_face_attributes(out: SurfaceTool, plane: Transform3D, color: Color, normal: Vector3) -> void:
	out.set_normal(plane.basis*normal)
	var pigment := color.srgb_to_linear()
	var face_class := color.a if color.a<.5 else .25
	pigment.a = face_class if plane.basis.z.y>.5 else face_class+.5
	out.set_color(pigment)
