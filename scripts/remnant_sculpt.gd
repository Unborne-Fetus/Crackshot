extends RefCounted
## Reusable low-poly lofts follow the combat rig. Every solid part is batched
## in its owning joint. Per-enemy materials remain independent for damage cues.
const HIDE := Color("#3b3034")
const BONE := Color("#ad9381")
const EDGE := Color("#716052")
const RIM := Color("#c89470")
const SHAFT := Color("#181d27")
const CREST := Color("#b8ada0")
const ROLES := [Color("#85aeb0"), Color("#bd7854"), Color("#9586a4")]
static var _cache: Dictionary = {}

static func part(parent: Node3D, key: String, shape: int, side: float, paint: Material, coarse := false) -> MeshInstance3D:
	var stamp := "%s_%d_%d_%d" % [key,shape,int(side),int(coarse)]
	if not _cache.has(stamp):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_draw(surface,key,shape,side,coarse)
		surface.generate_normals()
		surface.index()
		_cache[stamp] = surface.commit()
	var piece := MeshInstance3D.new()
	piece.name = key
	piece.mesh = _cache[stamp]
	piece.material_override = paint
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece

static func _draw(s: SurfaceTool, key: String, shape: int, side: float, coarse: bool) -> void:
	var dye: Color = ROLES[shape]
	match key:
		"ThoraxCarapace":
			# Narrow waist, leather flank, shield-shaped mineral slab and dorsal sockets.
			var breadth: float = [0.88,1.06,1.15][shape]
			_loft(s,[Vector4(-.16,.19,.097,.028),Vector4(-.06,.136,.101,.015),Vector4(.09,.188,.129,.001),Vector4(.27,.247,.15,.002),Vector4(.39,.215,.134,.017),Vector4(.46,.095,.082,.031)],Vector3.ZERO,Vector3(breadth,1,1),Vector3.ZERO,HIDE,12,11)
			_loft(s,[Vector4(-.11,.035,.033,.0),Vector4(-.04,.116,.073,.025),Vector4(.085,.171,.096,.018),Vector4(.209,.210,.083,.035),Vector4(.269,.117,.050,.047),Vector4(.319,.042,.029,.06)],Vector3(0,.075,-.095),Vector3(breadth,1,1.03),Vector3(-.13,0,0),dye.darkened(.32),10,32)
			for flank: float in [-1, 1]:
				for i in (2 if coarse else (3 if shape==0 else 4)):
					_shell(s,Vector3(flank*(.137+i*.022),.017+i*.085,-.105),Vector3(.091,.031,.057),Vector3(.30,0,flank*(.44+i*.06)),BONE.lerp(dye,i*.11),34+i)
			_shell(s,Vector3(0,.293,.119),Vector3(.13,.163,.104),Vector3(-.20,0,0),EDGE.lerp(dye,.20),9)
			for r in (1 if coarse else 3):
				_shell(s,Vector3(0,.162+.066*r,.192+.025*r),Vector3(.058,.055,.053),Vector3(-.35,0,0),CREST.lerp(dye,.35),39+r)
		"BuriedMask":
			# Sloped occiput and jaw tucked under an angular protective brow.
			_loft(s,[Vector4(-.072,.020,.046,-.057),Vector4(-.035,.091,.096,-.029),Vector4(.036,.116,.133,.003),Vector4(.121,.145,.142,.030),Vector4(.194,.127,.107,.058),Vector4(.249,.046,.042,.101)],Vector3.ZERO,Vector3(1.0+(shape-1)*.08,1,1),Vector3(-.19,.012,0),HIDE.lerp(dye,.22),12,45)
			# The orbit is recessed under a hood with three distinct brows; the
			# scout's fork, the seer's sharp center and the bulwark's low visor.
			var arch: float = [.042,.050,.036][shape]
			_shell(s,Vector3(0,.109,-.115),Vector3(.139+.013*shape,arch,.059),
				Vector3(.11+.12*shape,0,0),BONE.lerp(dye,.16),55)
			if shape==1 and not coarse:
				_hook(s,Vector3(0,.150,-.112),Vector3(0,.202,-.132),Vector3(0,.231,-.119),
					.042,dye.lerp(CREST,.31),69)
			for flank: float in [-1,1]:
				_shell(s,Vector3(flank*.089,.013,-.115),Vector3(.042,.067,.046),Vector3(-.27,flank*.19,flank*.31),BONE.lerp(dye,.24),47+int(flank))
				_shell(s,Vector3(flank*.107,.168,.052),Vector3(.041,.091,.114),Vector3(-.40,flank*.14,flank*-.36),EDGE.lerp(dye,.35),51)
				if shape==2:
					_hook(s,Vector3(flank*.113,.166,.074),Vector3(flank*.151,.232,.129),Vector3(flank*.169,.291,.142),.044,BONE.lerp(dye,.23),77)
				elif shape==0:
					_hook(s,Vector3(flank*.09,.167,.095),Vector3(flank*.105,.203,.166),Vector3(flank*.095,.212,.204),.028,EDGE.lerp(dye,.44),88)
		"ShoulderSaddle":
			var volume := 1.0+(shape-1)*.13
			_loft(s,[Vector4(-.181,.042,.044,.009),Vector4(-.119,.058,.064,.018),Vector4(-.044,.07,.079,.004),Vector4(.038,.107,.107,.016),Vector4(.092,.069,.063,.005)],Vector3(side*.041,0,0),Vector3(volume,1,1),Vector3(-.08,0,side*.27),HIDE.lerp(dye,.20),10,15)
			_shell(s,Vector3(side*.090,.021,-.021),Vector3(.084*volume,.108*volume,.113),Vector3(.25,side*.19,side*.67),dye.darkened(.16),25)
			if shape==1:
				_hook(s,Vector3(side*.096,.053,.035),Vector3(side*.126,.127,.085),Vector3(side*.174,.142,.143),.042,RIM,76)
			elif shape==2:
				_shell(s,Vector3(side*.135,.016,.012),Vector3(.041,.137,.081),Vector3(.17,0,side*.19),BONE.lerp(dye,.48),57)
		"FoldedReach":
			_loft(s,[Vector4(-.276,.033,.035,-.037),Vector4(-.222,.035,.052,-.029),Vector4(-.129,.063,.066,-.014),Vector4(-.063,.069,.055,-.013),Vector4(.010,.040,.046,.012)],Vector3(side*.022,0,0),Vector3.ONE,Vector3(-.07,0,side*.14),HIDE.lerp(dye,.13),10,62)
			_shell(s,Vector3(side*.036,-.11,-.054),Vector3(.054,.122,.046),Vector3(.20,0,side*.15),dye.darkened(.15),71)
			for n in (1 if coarse else 3):
				var x := (n-1)*.036
				_hook(s,Vector3(x,-.244,-.040),Vector3(x,-.292,-.053),Vector3(x*.90,-.308-absf(x)*.19,-.087),.018,CREST.darkened(.27),66+n)
		"SplitMantle":
			# Low, folded lower half; closer silhouette suggests biological tendon
			# but never reads as the training mannequin's upright walking legs.
			_loft(s,[Vector4(-.502,.018,.032,.105),Vector4(-.405,.058,.058,.098),Vector4(-.291,.101,.092,.025),Vector4(-.171,.089,.102,-.034),Vector4(-.067,.094,.079,.010),Vector4(.013,.061,.067,.051)],Vector3(side*.023,0,0),Vector3(1.0+shape*.08,1,1),Vector3(-.20,0,side*.13),HIDE.lerp(dye,.10),10,81)
			for i in (1 if coarse else 3):
				_shell(s,Vector3(side*(.054+i*.011),-.111-.106*i,.012+.018*i),Vector3(.081-i*.012,.101-i*.012,.078-i*.008),Vector3(-.4,side*.20,side*.28),dye.lerp(EDGE,.35),91+i)
		"ShedMantle":
			_hook(s,Vector3.ZERO,Vector3(side*.037,-.156,.053),Vector3(side*.053,-.315,.14),.063,HIDE.lerp(dye,.28),97+shape)
		"VeiledEyes":
			for flank: float in [-1,1]:
				_shell(s,Vector3(flank*.058,.075,-.139),Vector3(.039,.010,.014),Vector3(.10,0,flank*.20),dye,108)
		"AshSeam":
			for i in (2 if shape==0 else 3):
				var y := .135+i*.045
				_shell(s,Vector3(.011-.006*i,y,-.186+(i-1)*.013),Vector3(.017,.028,.015),Vector3(-.14,0,.17),dye,115+i)
		"GlandShell":
			for flank: float in [-1,1]:
				_hook(s,Vector3(flank*.026,.042,.075),Vector3(flank*.071,.025,.017),Vector3(flank*.055,.015,-.035),.030,BONE.lerp(dye,.33),121)

static func _shell(s: SurfaceTool,at: Vector3,size: Vector3,angles: Vector3,ink: Color,seed_value: int) -> void:
	_loft(s,[Vector4(-.92,.23,.45,.04),Vector4(-.58,.83,.86,-.04),Vector4(.08,1.0,.95,.0),Vector4(.57,.75,.66,.0),Vector4(.92,.30,.31,.14)],at,size,angles,ink,8,seed_value)

static func _hook(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,width: float,ink: Color,seed_value: int) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in 5:
		var u := float(i)/4.0
		var p := a.lerp(b,u).lerp(b.lerp(c,u),u)
		var axis := a.lerp(b,u).direction_to(b.lerp(c,u))
		var q := Basis(Quaternion(Vector3.UP,axis))
		var ring := PackedVector3Array()
		var r := width*(1.0-u)*(.92+.12*sin(u*PI))+.002
		for j in 6:
			var t := TAU*float(j)/6.0
			ring.append(p+q*Vector3(cos(t)*r,0,sin(t)*r*.72))
		rings.append(ring)
	_faces(s,rings,ink,seed_value)

static func _loft(s: SurfaceTool,bands: Array[Vector4],at: Vector3,stretch: Vector3,angles: Vector3,
		ink: Color,sides: int,seed_value: int) -> void:
	var basis := Basis.from_euler(angles)
	var rings: Array[PackedVector3Array] = []
	for k in bands.size():
		var band := bands[k]
		var ring := PackedVector3Array()
		for j in sides:
			var t := TAU*float(j)/sides
			var r := .97+.08*sin(float(j)*53.0+float(k)*23.0+seed_value*.71)
			var local := Vector3(cos(t)*band.y*r,band.x+(r-.97)*band.y*.17,sin(t)*band.z*r+band.w)
			ring.append(at+basis*(local*stretch))
		rings.append(ring)
	_faces(s,rings,ink,seed_value)

static func _faces(s: SurfaceTool,rings: Array[PackedVector3Array],ink: Color,seed_value: int) -> void:
	var sides := rings[0].size()
	var steps := rings.size()-1
	var pigments: Array[PackedColorArray] = []
	var shade := ink.darkened(.16).lerp(SHAFT,.22)
	for i in rings.size():
		var row := PackedColorArray()
		for j in sides:
			var theta := TAU * j / float(sides)
			var progression := float(i)/float(steps)
			var wear := .5+.5*sin(theta*2.0 + progression*2.7 + float(seed_value)*.36)
			var pigment := shade.lerp(ink,.41+.39*progression).lerp(CREST,wear*.06)
			pigment.a=1.0
			row.append(pigment)
		pigments.append(row)
	for i in steps:
		for j in sides:
			var nxt := (j+1)%sides
			for vertex: Vector2i in [Vector2i(i,j),Vector2i(i,nxt),Vector2i(i+1,nxt),
				Vector2i(i,j),Vector2i(i+1,nxt),Vector2i(i+1,j)]:
				s.set_color(pigments[vertex.x][vertex.y])
				s.set_smooth_group(0)
				s.add_vertex(rings[vertex.x][vertex.y])

	for i in [0,steps]:
		var avg := Vector3.ZERO
		for v in rings[i]:
			avg += v/float(sides)
		for j in sides:
			var nxt := (j+1)%sides
			for v: Vector3 in [avg,rings[i][nxt if i==0 else j],rings[i][j if i==0 else nxt]]:
				s.set_color(ink.darkened(.19))
				s.set_smooth_group(-1)
				s.add_vertex(v)
