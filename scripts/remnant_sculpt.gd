extends RefCounted
## Reusable low-poly lofts follow the combat rig. Every solid part is batched
## in its owning joint. Per-enemy materials remain independent for damage cues.
const HIDE := Color("#514857")
const BONE := Color("#d0b897")
const EDGE := Color("#826758")
const RIM := Color("#d3a77b")
const SHAFT := Color("#181d27")
const CREST := Color("#c3b2a0")
const ROLES := [Color("#72adb4"), Color("#c4815d"), Color("#9780b6"), Color("#a7bac2"), Color("#9b8060"), Color("#aa747f")]
const ACCENTS := [Color("#8de2dd"),Color("#edab71"),Color("#c7a6ec"),Color("#b3e8fc"),Color("#e3d18c"),Color("#f49eae")]
const FORM_NAMES := ["Viridian","Amber","Violet","Frostveil","Dune Bastion","Rose Crown"]
const FORM_COUNT := 6
static var _cache: Dictionary = {}

static func part(parent: Node3D, key: String, shape: int, side: float, paint: Material, coarse := false) -> MeshInstance3D:
	var stamp := "%s_%d_%d_%d" % [key,shape,int(side),int(coarse)]
	if not _cache.has(stamp):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		_draw(surface,key,shape,side,coarse)
		var saddle := {}
		var reach := {}
		var mantle := {}
		if key=="ShoulderSaddle" and not coarse:
			saddle = _fitted_saddle_seams(surface,shape,side)
		if key=="FoldedReach" and not coarse:
			reach = _fitted_reach_scales(surface,shape,side)
		if key=="SplitMantle" and not coarse:
			mantle = _fitted_mantle_folds(surface,shape,side)
		surface.index()
		var baked := surface.commit()
		if not saddle.is_empty():
			baked.set_meta(&"fitted_seam_contact",saddle)
		if not reach.is_empty():
			baked.set_meta(&"fitted_reach_scales",reach)
		if not mantle.is_empty():
			baked.set_meta(&"fitted_mantle_folds",mantle)
		_cache[stamp] = baked
	var piece := MeshInstance3D.new()
	piece.name = key
	piece.mesh = _cache[stamp]
	piece.material_override = paint
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece

# Capped, shallow color-broken scales on the real shoulder. The route
# proportions differ by silhouette, but all sit inside the earlier extremal
# bounds. Coarse garrison shoulders never build or carry these triangles.
static func _fitted_saddle_seams(s: SurfaceTool,form: int,side: float) -> Dictionary:
	var original := s.commit()
	var faces := original.get_faces()
	var bounds := original.get_aabb()
	var crest_point := PackedVector3Array()
	var anchors := PackedVector3Array()
	var accent: Color = ROLES[form].lerp(CREST,.59)
	for row in 2:
		var x := side*(.060+.009*(form%3)+row*.026)
		var z := -.064+row*.080
		var seam := PackedVector3Array()
		for corner: Vector2 in [Vector2(x-.017,z+.012),Vector2(x+.013,z+.012),
				Vector2(x+.019,z-.017),Vector2(x-.009,z-.022)]:
			var projected := _saddle_contact(faces,corner)
			if not projected.is_finite():
				break
			seam.append(projected)
		if seam.size()!=4:
			continue
		var on_skin := _saddle_contact(faces,Vector2(x,z))
		if not on_skin.is_finite():
			continue
		var crest := on_skin+Vector3.UP*.013+Vector3(0,0,-.002)
		if not bounds.has_point(crest):
			continue
		var buried := PackedVector3Array()
		for point in seam:
			buried.append(point-Vector3.UP*.007)
		for k in 4:
			var next := (k+1)%4
			_saddle_face(s,crest,buried[next],buried[k],accent.darkened(.34) if k<2 else accent)
		for tri: Vector3i in [Vector3i(0,1,2),Vector3i(0,2,3)]:
			_saddle_face(s,buried[tri.x],buried[tri.y],buried[tri.z],accent.darkened(.48))
		crest_point.append(crest)
		anchors.append_array(seam)
	return {"crest":crest_point,"anchors":anchors,"prior_bounds":bounds,"prior_triangles":faces.size()/3}

static func _saddle_contact(faces: PackedVector3Array,at: Vector2) -> Vector3:
	var best := -INF
	var above := Vector3(at.x,1.0,at.y)
	for f in range(0,faces.size(),3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(above,Vector3.DOWN,faces[f],faces[f+1],faces[f+2])
		if hit is Vector3:
			best = maxf(best,float(hit.y))
	return Vector3(at.x,best,at.y)

static func _saddle_face(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,ink: Color) -> void:
	var normal := (c-a).cross(b-a).normalized()
	for v: Vector3 in [a,b,c]:
		s.set_normal(normal)
		s.set_color(ink)
		s.add_vertex(v)

# Wear-prone front surfaces of the near-field forearms have overlapping
# mineral tiles with a dark buried lip and a brighter exposed ridge. Start
# from the baked forearm skin so the armor stays seated during every pose.
static func _fitted_reach_scales(s: SurfaceTool,form: int,side: float) -> Dictionary:
	var original := s.commit()
	var faces := original.get_faces()
	var bounds := original.get_aabb()
	var ridges := PackedVector3Array()
	var seats := PackedVector3Array()
	var pigment: Color = ROLES[form].lerp(CREST,.52)
	var height := .012 + .001*(form%3)
	for row in 3:
		var at := Vector2(side*(.024+.004*(form%3)+.003*row),-.084-.057*row)
		var w := .018+.003*(form%3)-.001*row
		var h := .029-.002*row
		var corners := [Vector2(-w,-h*.57),Vector2(w*.56,-h),Vector2(w,h*.58),Vector2(-w*.48,h)]
		var bases := PackedVector3Array()
		for offset: Vector2 in corners:
			var contact := _reach_contact(faces,at+offset)
			if not contact.is_finite():
				break
			bases.append(contact+Vector3.BACK*.008)
		var anchor := _reach_contact(faces,at)
		if bases.size()!=4 or not anchor.is_finite():
			continue
		var ridge := anchor+Vector3.FORWARD*height
		# Never change the silhouette bounds used by existing poses/tests.
		if not bounds.has_point(ridge):
			continue
		for i in 4:
			_saddle_face(s,ridge,bases[i],bases[(i+1)%4],pigment.darkened(.34) if i in [0,3] else pigment)
		_saddle_face(s,bases[0],bases[2],bases[1],pigment.darkened(.60))
		_saddle_face(s,bases[0],bases[3],bases[2],pigment.darkened(.60))
		seats.append(anchor)
		ridges.append(ridge)
	return {"seats":seats,"ridges":ridges,"prior_bounds":bounds,"prior_triangles":faces.size()/3}

# Close mantle faces have raised mineral laminae with inset, tapered edges.
# Project into the actual moving lobe and batch into that same joint surface.
static func _fitted_mantle_folds(s: SurfaceTool,form: int,side: float) -> Dictionary:
	var original := s.commit()
	var faces := original.get_faces()
	var bounds := original.get_aabb()
	var peaks := PackedVector3Array()
	var roots := PackedVector3Array()
	var mineral: Color = ROLES[form].lerp(BONE,.34)
	var breadth: float = [.012,.017,.021][form%3]
	var relief: float = [.011,.014,.016][form%3]
	for row in 3:
		var y := -.120-float(row)*.086
		var x := side*(-.025+row*.015)
		var at := Vector2(x,y)
		var corners := [Vector2(-breadth,-.027),Vector2(breadth*.62,-.043),
			Vector2(breadth,.021),Vector2(-breadth*.54,.034)]
		var bases := PackedVector3Array()
		var seams := PackedVector3Array()
		for offset: Vector2 in corners:
			var contact := _reach_contact(faces,at+offset)
			if not contact.is_finite():
				break
			seams.append(contact)
			bases.append(contact+Vector3.BACK*.009)
		var seat := _reach_contact(faces,at)
		if bases.size()!=4 or not seat.is_finite():
			continue
		var peak := seat+Vector3.FORWARD*relief
		if not bounds.has_point(peak):
			continue
		for j in 4:
			_saddle_face(s,peak,bases[j],bases[(j+1)%4],mineral.darkened(.30) if j in [0,3] else mineral.lightened(.10*row))
		_saddle_face(s,bases[0],bases[2],bases[1],mineral.darkened(.45))
		_saddle_face(s,bases[0],bases[3],bases[2],mineral.darkened(.45))
		peaks.append(peak)
		roots.append_array(seams)
	return {"peaks":peaks,"roots":roots,"prior_bounds":bounds,"prior_triangles":faces.size()/3}

static func _reach_contact(faces: PackedVector3Array,at: Vector2) -> Vector3:
	var nearest := INF
	var start := Vector3(at.x,at.y,-1.0)
	for i in range(0,faces.size(),3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(start,Vector3.BACK,faces[i],faces[i+1],faces[i+2])
		if hit is Vector3:
			nearest=minf(nearest,hit.z)
	return Vector3(at.x,at.y,nearest)

static func _draw(s: SurfaceTool, key: String, form: int, side: float, coarse: bool) -> void:
	var shape := form%3
	var dye: Color = ROLES[form]
	match key:
		"ThoraxCarapace":
			# These are predatory floaters, not armored bipeds. The upper mantle is
			# a single broad shield suspended over a tapered, flexible underbody.
			var breadth: float = [0.82,1.02,1.17][shape]
			_loft(s,[Vector4(-.23,.082,.058,.119),Vector4(-.15,.142,.098,.093),Vector4(-.045,.184,.126,.053),Vector4(.11,.235,.164,.031),Vector4(.255,.286,.179,.001),Vector4(.385,.247,.162,.008),Vector4(.448,.104,.103,.052)],Vector3.ZERO,Vector3(breadth,1,1),Vector3(-.075,0,0),HIDE,12,11)
			_loft(s,[Vector4(-.12,.038,.045,.0),Vector4(-.065,.122,.069,.026),Vector4(.055,.183,.077,.031),Vector4(.16,.228,.092,.039),Vector4(.26,.150,.056,.046),Vector4(.317,.053,.030,.049)],Vector3(0,.091,-.144),Vector3(breadth,1,1.03),Vector3(-.13,0,0),dye.darkened(.23),10,32)
			# Joined gill folds, interrupted by the colored armor rather than
			# stacked decor. The low-detail mesh retains the larger folds.
			for flank: float in [-1, 1]:
				for i in (2 if coarse else 4):
					var y := .019+i*(.101 if coarse else .060)
					_shell(s,Vector3(flank*(.136+i*.028),y,-.111),Vector3(.095,.022,.052),Vector3(.51,0,flank*(.48+i*.13)),EDGE.lerp(RIM,.51-i*.07),36+i)
				var crest_extent: float = [.065,.103,.143][shape]
				_keel(s,Vector3(flank*.064,.282,.11),Vector3(flank*.185,.350,.151),
					Vector3(flank*(.25+crest_extent),.274+crest_extent,.226),Vector3(.010,-.09,.066),.028,dye.lerp(EDGE,.31),31+int(flank))
			_shell(s,Vector3(0,.307,.161),Vector3(.148,.153,.119),Vector3(-.35,0,0),dye.lerp(SHAFT,.26),9)
			if not coarse:
				# Near-field mantle: overlapping raised mineral folds have
				# real depth and roots set into the existing shell. Reuse
				# its draw and leave silhouettes of distant crowds alone.
				for flank: float in [-1.0,1.0]:
					for row in 2:
						var x := flank*(.16+.018*shape+.009*row)
						var y := .178+.084*row
						_keel(s,Vector3(x*.69,y-.052,.083),Vector3(x*1.16,y,.186),
							Vector3(x,y+.032,.279-.016*row),
							Vector3(-flank*.034,-.056,.044),.019,dye.lerp(CREST,.52-.12*row),298+row)
			# Sternum and overlapping ribs are part of the same mesh, not
			# bolted-on trinkets. Open pockets between the ribs break the front up.
			var breast: Color = BONE.lerp(dye,.30 if shape==2 else .49)
			_loft(s,[Vector4(-.19,.023,.020,.043),Vector4(-.116,.047,.040,.022),Vector4(-.009,.070,.051,-.003),
				Vector4(.10,.078,.065,-.012),Vector4(.208,.053,.044,.009),Vector4(.276,.022,.026,.040)],
				Vector3(0,.065,-.151),Vector3.ONE,Vector3(-.06,0,0),breast,10,24)
			for flank: float in [-1.0,1.0]:
				for rank in (2 if coarse else 3):
					var y := .04+rank*.080
					_hook(s,Vector3(flank*.036,y,-.201),Vector3(flank*(.106+rank*.028)*breadth,y+.037,-.216),
						Vector3(flank*(.146+rank*.031)*breadth,y+.083,-.132),.032+rank*.007,breast.darkened(.11+rank*.038),28+rank)
				if not coarse and shape==2:
					_keel(s,Vector3(flank*.135,-.059,-.048),Vector3(flank*.165,-.139,.026),
						Vector3(flank*.121,-.222,.076),Vector3(-flank*.051,-.021,.028),.024,breast,59)
		"BuriedMask":
			# Exposed ivory prow below a recessed horizontal sensory organ.
			# The prow bridges the visible head joint all the way to the chest.
			var crown: float = [.218,.260,.298][shape]
			_loft(s,[Vector4(-.13,.060,.069,.029),Vector4(-.070,.092,.106,-.003),Vector4(.005,.128,.145,-.020),Vector4(.085,.153,.156,.016),Vector4(.164,.146,.134,.054),Vector4(crown,.043,.052,.094)],Vector3.ZERO,Vector3(1.0+(shape-1)*.07,1,1),Vector3(-.19,.012,0),dye.darkened(.23),12,45)
			_loft(s,[Vector4(-.082,.014,.023,-.035),Vector4(-.045,.077,.043,-.012),Vector4(.019,.128,.052,.014),Vector4(.067,.122,.046,.024),Vector4(.118,.062,.025,.052)],Vector3(0,-.038,-.134),Vector3(1.0,1.0,1.0),Vector3(-.58,0,0),BONE.darkened(.10),10,55)
			_shell(s,Vector3(0,.133,-.093),Vector3(.151,.043,.097),Vector3(.22,0,0),dye.lerp(CREST,.27),54)
			for flank: float in [-1,1]:
				var lift: float = [.010,.171,.068][shape]
				var spread: float = [.155,.089,.243][shape]
				_keel(s,Vector3(flank*.075,.070,.059),Vector3(flank*.144,.138,.056),
					Vector3(flank*spread,.168+lift,.226-shape*.022),Vector3(-flank*.032,-.077,.075),.036,BONE.lerp(dye,.42),55+shape)
				_shell(s,Vector3(flank*.11,.015,-.09),Vector3(.028,.066,.047),Vector3(.10,flank*.21,flank*.46),EDGE,39)
				# Split feeding plates sweep back under the bright upper snout.
				# Seen in silhouette from the side, this is a predatory mouth,
				# not a helmet with a human jaw strapped into it.
				_hook(s, Vector3(flank*.079,-.015,-.107),Vector3(flank*.115,-.078,-.176),
					Vector3(flank*.032,-.112,-.220+shape*.016),.040,RIM.lerp(dye,.20),63+int(flank))
				if not coarse:
					_hook(s, Vector3(flank*.092,-.027,-.099),Vector3(flank*.145,-.044,-.13),
						Vector3(flank*.129,-.078,-.190),.021,BONE.lerp(dye,.23),67+int(flank))
				if not coarse:
					# Shallow nested sensory ridges on the outer cheeks.
					# Different crest slopes keep these part of each mask rather
					# than the same bolt-on shape. Coarse crowd buffers unchanged.
					for chamber in 2:
						var tip := Vector3(flank*(.157+.013*shape-.014*chamber),
							.117+shape*.016-.044*chamber,-.062-.016*chamber)
						_keel(s,Vector3(flank*.101,tip.y-.018,-.082),
							Vector3(flank*.129,tip.y+.012,-.101),tip,
							Vector3(-flank*.027,-.025,.024),.014,
							BONE.lerp(dye,.48+.19*chamber),241+chamber)
				match shape:
					0: # Flat racing brow and splayed, rearward swept feelers.
						_hook(s,Vector3(flank*.098,.135,.046),Vector3(flank*.197,.185,.110),
							Vector3(flank*.222,.177,.248),.037,dye.lerp(CREST,.38),104)
					1: # High opposing crescent horns form an open crown.
						_hook(s,Vector3(flank*.092,.132,.040),Vector3(flank*.175,.222,.010),
							Vector3(flank*.087,.313,-.014),.047,dye.lerp(BONE,.51),105)
					2: # Hornless front shield wrapped by a pair of cheek blades.
						_keel(s,Vector3(flank*.101,.107,-.084),Vector3(flank*.188,.126,-.093),
							Vector3(flank*.143,-.119,-.184),Vector3(-flank*.060,-.017,.100),.039,dye.lerp(BONE,.52),106)
		"ShoulderSaddle":
			# The scout is shaped like one swept wing. The heavy fan has a
			# visibly different tall/blunt shield, even when using the crowd LOD.
			var volume: float = [1.0,1.04,1.17][shape]
			_loft(s,[Vector4(-.205,.040,.047,.018),Vector4(-.146,.065,.075,.036),Vector4(-.056,.089,.098,.020),Vector4(.032,.119,.126,.018),Vector4(.105,.067,.067,.021)],Vector3(-side*.016,0,0),Vector3(volume,1,1),Vector3(-.22,0,side*.24),HIDE.lerp(dye,.13),10,15)
			if shape==0:
				_keel(s,Vector3(-side*.056,.029,-.103),Vector3(side*.102,.086,.015),Vector3(side*.290,.034,.242),
					Vector3(-side*.04,-.125,.076),.034,dye.lerp(CREST,.05),72)
			else:
				_keel(s,Vector3(-side*.071,.039,-.110),Vector3(side*.108,.105,.005),Vector3(side*(.105+shape*.070),.165+shape*.012,.137),
					Vector3(-side*.029,-.117-shape*.044,.098),.036+shape*.017,dye.lerp(CREST,.15),72+shape)
				if shape==2:
					_keel(s,Vector3(side*.022,.039,-.101),Vector3(side*.168,.067,-.071),Vector3(side*.215,-.024,.110),
						Vector3(-side*.052,-.121,.060),.034,BONE.lerp(dye,.33),84)
			if not coarse:
				_keel(s,Vector3(side*.023,.057,-.105),Vector3(side*.127,.071,-.009),Vector3(side*.164,.055,.089),
					Vector3(-side*.019,-.047,.008),.020,BONE.lerp(dye,.20),75)
		"FoldedReach":
			_loft(s,[Vector4(-.291,.034,.035,-.049),Vector4(-.237,.059,.059,-.037),Vector4(-.147,.076,.068,-.019),Vector4(-.066,.069,.066,-.014),Vector4(.023,.041,.040,.012)],Vector3(side*.013,0,0),Vector3.ONE,Vector3(-.15,0,side*.11),HIDE.lerp(dye,.16),10,62)
			_keel(s,Vector3(-side*.017,-.061,-.082),Vector3(side*.066,-.081,-.049),Vector3(side*.059,-.273,-.097),
				Vector3(-side*.047,-.098,-.017),.046,dye.darkened(.14),71)
			for n in (2 if coarse else 3):
				var x := (float(n)-.86)*.040
				_hook(s,Vector3(x,-.247,-.046),Vector3(x*1.16,-.298,-.092),Vector3(x*.74,-.321-absf(x)*.23,-.130),.021,BONE.darkened(.12),66+n)
		"SplitMantle":
			# Thick upper lobe mates with the body. The broader membrane has
			# real folded volume and tapers backward, rather than dangling sticks.
			_loft(s,[Vector4(-.55,.010,.022,.162),Vector4(-.43,.048,.057,.145),Vector4(-.291,.088,.106,.082),Vector4(-.182,.108,.113,.024),Vector4(-.049,.104,.096,-.029),Vector4(.075,.071,.074,-.036)], Vector3(-side*.020,0,-.028),Vector3(1.0+shape*.07,1,1),Vector3(-.075,0,side*.04),HIDE.lerp(dye,.29),10,81)
			_keel(s,Vector3(-side*.059,-.02,-.048),Vector3(side*.094,-.201,.040),Vector3(side*.069,-.467,.200),
				Vector3(-side*.102,-.239,.110),.049,dye.lerp(EDGE,.28),89)
			var fork: float = [.115,.087,.065][shape]
			_hook(s,Vector3(side*.019,-.220,.110),Vector3(side*.093,-.414,.241),
				Vector3(side*(.103+fork),-.533+shape*.049,.316-shape*.038),
				.036+shape*.005,dye.lerp(BONE,.23),190)
			for i in (1 if coarse else 2):
				_shell(s,Vector3(side*(.066+i*.007),-.106-.131*i,.037+.073*i),Vector3(.062-i*.009,.097-i*.013,.058-i*.006),Vector3(-.43,side*.25,side*.12),dye.darkened(.17),91+i)
		"ShedMantle":
			_keel(s,Vector3.ZERO,Vector3(side*.056,-.094,.067),Vector3(side*.079,-.230,.249),Vector3(-side*.065,-.106,.114),.026,HIDE.lerp(dye,.30),97+shape)
		"VeiledEyes":
			# Amber or ice breaks through a dark recessed seam. Readable at
			# range but deliberately much smaller than the actual skull.
			for flank: float in [-1,1]:
				_keel(s,Vector3(flank*.023,.073,-.157),Vector3(flank*.080,.095,-.157),Vector3(flank*.129,.094,-.122),
					Vector3(flank*.004,-.020,-.006),.008,dye.lerp(CREST,.66),108)
		"AshSeam":
			for i in (2 if shape==0 else 3):
				_shell(s,Vector3(.005-i*.003,.118+i*.046,-.197+(i-1)*.012),Vector3(.013,.023,.017),Vector3(-.14,0,.12),dye.lerp(RIM,.30),115+i)
		"GlandShell":
			for flank: float in [-1,1]:
				_hook(s,Vector3(flank*.031,.058,.090),Vector3(flank*.074,.031,.017),Vector3(flank*.047,.009,-.060),.036,BONE.lerp(dye,.33),121)

	if form>=3:
		_variant_details(s,key,form,side,coarse,dye)

# The three additional forms use the established articulation and contacts
# but are sculpted independently at their head, shoulder and mantle pivots.
# Larger peripheral crests are decorative, as with the original forms.
static func _variant_details(s: SurfaceTool,key: String,form: int,side: float,coarse: bool,dye: Color) -> void:
	var pearl := BONE.lerp(dye,.46)
	match form:
		3: # Frostveil: a narrow swept silhouette with a split rearward crown.
			match key:
				"BuriedMask":
					for flank: float in [-1.,1.]:
						_hook(s,Vector3(flank*.09,.14,.03),Vector3(flank*.13,.20,.16),Vector3(flank*.08,.27,.31),.032,pearl,241)
						_keel(s,Vector3(flank*.06,.08,-.12),Vector3(flank*.13,.11,-.11),Vector3(flank*.16,-.02,-.17),Vector3(-flank*.02,-.03,.075),.021,dye,242)
				"ShoulderSaddle":
					_keel(s,Vector3(side*.04,.045,-.08),Vector3(side*.12,.09,.09),Vector3(side*.22,.10,.34),Vector3(-side*.045,-.095,.09),.036,pearl,243)
				"SplitMantle":
					_keel(s,Vector3(side*.025,-.04,.015),Vector3(side*.067,-.26,.12),Vector3(side*.11,-.48,.35),Vector3(-side*.075,-.17,.10),.034,dye.lightened(.12),244)
				"ThoraxCarapace":
					if not coarse:
						for flank: float in [-1.,1.]:
							_hook(s,Vector3(flank*.17,.22,.065),Vector3(flank*.20,.19,.18),Vector3(flank*.15,.10,.27),.027,pearl,245)
		4: # Dune Bastion: interlocking broad rounded lobes with squat horns.
			match key:
				"BuriedMask":
					for flank: float in [-1.,1.]:
						_shell(s,Vector3(flank*.108,.135,.067),Vector3(.077,.076,.104),Vector3(-.17,0,flank*.24),pearl,252)
						_hook(s,Vector3(flank*.09,.10,.02),Vector3(flank*.16,.17,-.035),Vector3(flank*.18,.105,-.12),.043,dye,253)
				"ThoraxCarapace":
					for flank: float in [-1.,1.]:
						for i in (1 if coarse else 3):
							_shell(s,Vector3(flank*.18,.07+i*.088,.06),Vector3(.095,.064,.082),Vector3(-.13,0,flank*.3),pearl.darkened(.05*i),254+i)
				"ShoulderSaddle":
					_shell(s,Vector3(side*.075,.045,.025),Vector3(.115,.12,.135),Vector3(-.24,0,side*.20),pearl,259)
				"SplitMantle":
					_shell(s,Vector3(side*.06,-.19,.075),Vector3(.09,.125,.11),Vector3(-.3,0,side*.21),dye,260)
		5: # Rose Crown: layered petal-like crests and a forked trailing mantle.
			match key:
				"BuriedMask":
					for flank: float in [-1.,1.]:
						for i in (1 if coarse else 2):
							var root := Vector3(flank*(.085+.025*i),.14+.018*i,.04)
							_keel(s,root,root+Vector3(flank*.045,.072,.025),Vector3(flank*(.21-.04*i),.25+.043*i,.13+.039*i),Vector3(-flank*.03,-.04,.078),.025,pearl.lerp(dye,float(i)*.32),271+i)
				"ShoulderSaddle":
					for i in (1 if coarse else 2):
						_keel(s,Vector3(side*.04,.04,-.06),Vector3(side*.14,.08+.023*i,.02),Vector3(side*(.20-.025*i),.12+.06*i,.18+.06*i),Vector3(-side*.047,-.09,.09),.030,dye,274+i)
				"SplitMantle":
					_hook(s,Vector3(side*.04,-.10,.04),Vector3(side*.16,-.27,.12),Vector3(side*.16,-.43,.28),.034,pearl,278)
				"ThoraxCarapace":
					if not coarse:
						for flank: float in [-1.,1.]:
							_keel(s,Vector3(flank*.12,.19,.02),Vector3(flank*.22,.26,.05),Vector3(flank*.26,.30,.17),Vector3(-flank*.06,-.08,.05),.031,dye,279)

# The bones have explicitly shaped faces and rounded bevels rather than edge-thin
# billboards. This creates a calm large shape plus a bright directional edge.
static func _keel(s: SurfaceTool,a: Vector3,b: Vector3,tip: Vector3,span: Vector3,
		thick: float,ink: Color,seed_value: int) -> void:
	var axis := (tip-a).normalized()
	var out := axis.cross(span).normalized()
	var across := span.normalized()
	var rings: Array[PackedVector3Array] = []
	for i in 5:
		var u := float(i)/4.0
		var p := a.lerp(b,u).lerp(b.lerp(tip,u),u)
		var sheet := sin(PI*u)*.38+.62*(1.0-u)
		var width := span.length()*sheet+.003
		var roundness := thick*(sin(PI*u)*.75 + (1.0-u)*.55)+.002
		var ring := PackedVector3Array()
		for j in 8:
			var t := TAU*float(j)/8.0
			ring.append(p+across*(cos(t)*width)+out*(sin(t)*roundness))
		# _faces expects the same ring orientation as the upright loft.
		if across.cross(out).dot(axis)>0.0:
			ring.reverse()
		rings.append(ring)
	_faces(s,rings,ink,seed_value)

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
			# Favor coherent growth shaping between loft rings; one noisy offset
			# per vertex used to leave striped, arbitrarily pinched normals.
			var r := .983+.041*sin(t*3.0+seed_value*.69)+.016*cos(t*5.0+float(k)*.68)
			var local := Vector3(cos(t)*band.y*r,band.x+(r-.97)*band.y*.17,sin(t)*band.z*r+band.w)
			ring.append(at+basis*(local*stretch))
		rings.append(ring)
	_faces(s,rings,ink,seed_value)

static func _faces(s: SurfaceTool,rings: Array[PackedVector3Array],ink: Color,seed_value: int) -> void:
	var sides := rings[0].size()
	var steps := rings.size()-1
	var pigments: Array[PackedColorArray] = []
	var normals: Array[PackedVector3Array] = []
	var shade := ink.darkened(.16).lerp(SHAFT,.22)
	for i in rings.size():
		var row := PackedColorArray()
		var n_row := PackedVector3Array()
		for j in sides:
			var around := rings[i][(j+1)%sides]-rings[i][posmod(j-1,sides)]
			var axial := rings[mini(i+1,steps)][j]-rings[maxi(i-1,0)][j]
			n_row.append(axial.cross(around).normalized())
			var theta := TAU * j / float(sides)
			var progression := float(i)/float(steps)
			var wear := .5+.5*sin(theta + progression*.87 + float(seed_value)*.36)
			var pigment := shade.lerp(ink,.54+.31*progression).lerp(CREST,wear*.09)
			pigment.a=1.0
			row.append(pigment)
		pigments.append(row)
		normals.append(n_row)
	for i in steps:
		for j in sides:
			var nxt := (j+1)%sides
			for vertex: Vector2i in [Vector2i(i,j),Vector2i(i,nxt),Vector2i(i+1,nxt),
				Vector2i(i,j),Vector2i(i+1,nxt),Vector2i(i+1,j)]:
				s.set_color(pigments[vertex.x][vertex.y])
				s.set_normal(normals[vertex.x][vertex.y])
				s.add_vertex(rings[vertex.x][vertex.y])

	for i in [0,steps]:
		var avg := Vector3.ZERO
		for v in rings[i]:
			avg += v/float(sides)
		for j in sides:
			var nxt := (j+1)%sides
			var a := rings[i][nxt if i==0 else j]
			var b := rings[i][j if i==0 else nxt]
			var normal := (b-avg).cross(a-avg).normalized()
			for v: Vector3 in [avg,a,b]:
				s.set_color(ink.darkened(.19))
				s.set_normal(normal)
				s.add_vertex(v)
