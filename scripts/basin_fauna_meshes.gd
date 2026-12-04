extends RefCounted
## Art is cached per species. Sculpted lofts and veins fuse into one surface
## per articulated part so ornament does not translate into per-piece draws.
const SKIN = preload("res://shaders/fauna_surface.gdshader")

static func palette() -> Array[Material]:
	var skin := ShaderMaterial.new()
	skin.shader = SKIN
	var eye := StandardMaterial3D.new()
	eye.vertex_color_use_as_albedo = true
	eye.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return [skin,eye]

static func build(kind: int) -> Dictionary:
	match kind:
		0: return _emberback()
		1: return _glasshorn()
		_: return _lumawing()

static func _surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface

static func _finish(surface: SurfaceTool) -> ArrayMesh:
	surface.index()
	return surface.commit()

static func _tri(surface: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tint: Color,bind: Array=[],mix_weight: float=0.0) -> void:
	var normal := (c-a).cross(b-a).normalized()
	for p: Vector3 in [a,b,c]:
		_vertex(surface,p,normal,tint,bind,mix_weight)

static func _vertex(surface: SurfaceTool,point: Vector3,normal: Vector3,tint: Color,bind: Array=[],mix_weight: float=0.0) -> void:
	if not bind.is_empty():
		var bone: int = bind[0]
		surface.set_bones(PackedInt32Array([bone,bone+1,0,0]))
		surface.set_weights(PackedFloat32Array([1.0-mix_weight,mix_weight,0.0,0.0]))
	surface.set_color(tint)
	surface.set_normal(normal)
	surface.add_vertex(point if bind.is_empty() else point+Vector3(bind[2]))

## Capped, closed taper along a bent spine. Broad and tall profiles can
## differ at each rib. A controlled offset lets the plates look eroded,
## rather than a row of identical cones.
static func _loft(surface: SurfaceTool,points: Array, widths: Array, heights: Array,
		top: Color, underside: Color,sides: int=10,distort: float=.10,seed: int=0,bind: Array=[],
		rib_pigments: Array[Color]=[]) -> void:
	var rings: Array[PackedVector3Array] = []
	for i in points.size():
		var a: Vector3 = points[maxi(0,i-1)]
		var b: Vector3 = points[mini(points.size()-1,i+1)]
		var axis := (b-a).normalized()
		var up := Vector3.UP if absf(axis.y)<.93 else Vector3.FORWARD
		var right := up.cross(axis).normalized()
		up = axis.cross(right).normalized()
		var vertices := PackedVector3Array()
		for j in sides:
			var t := TAU * (float(j)+.5) / float(sides)
			var wear := 1.0 + distort * (cos(float(i*79 + j*139 + seed*83))*.74 + sin(float(j*270+i*43))*.26)
			vertices.append(Vector3(points[i]) + right*cos(t)*float(widths[i])*wear + up*sin(t)*float(heights[i])*wear)
		rings.append(vertices)
	# Author smooth attributes once per profile vertex. Varying the color on
	# each triangle before SurfaceTool generated normals split the vertices
	# into stripes. Reuse the same color and normal even on the wrap seam.
	var normals: Array[PackedVector3Array] = []
	var pigments: Array[PackedColorArray] = []
	for i in rings.size():
		var nn := PackedVector3Array()
		var cc := PackedColorArray()
		for j in sides:
			var around := rings[i][(j+1)%sides]-rings[i][posmod(j-1,sides)]
			var along := rings[mini(i+1,rings.size()-1)][j]-rings[maxi(0,i-1)][j]
			var radial := rings[i][j]-Vector3(points[i])
			var normal := around.cross(along).normalized()
			if normal.dot(radial)<0:
				normal = -normal
			nn.append(normal)
			var shade := .47 + .34*normal.y + .048*sin(float(i)*1.14+float(j)*.62+float(seed))
			var rib_top := rib_pigments[i] if i<rib_pigments.size() else top
			cc.append(underside.lerp(rib_top,clampf(shade,.05,.95)))
		normals.append(nn)
		pigments.append(cc)
	for i in rings.size()-1:
		for j in sides:
			var nxt := (j+1)%sides
			for id: Vector2i in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i+1,nxt),
				Vector2i(i,j),Vector2i(i+1,nxt),Vector2i(i,nxt)]:
				_vertex(surface,rings[id.x][id.y],normals[id.x][id.y],pigments[id.x][id.y],bind,0.0 if bind.is_empty() else float(bind[1][id.x]))
	for j in sides:
		var nxt := (j+1)%sides
		_tri(surface,points[0],rings[0][j],rings[0][nxt],underside,bind,0.0 if bind.is_empty() else float(bind[1][0]))
		_tri(surface,points[-1],rings[-1][nxt],rings[-1][j],top,bind,0.0 if bind.is_empty() else float(bind[1][-1]))

static func _ellipsoid(surface: SurfaceTool,center: Vector3,dim: Vector3,top: Color,bottom: Color,seed: int=0) -> void:
	var rings: Array = []
	var widths: Array = []
	var heights: Array = []
	for i in 7:
		var theta := PI * float(i)/6.0
		var r := maxf(.012,sin(theta))
		rings.append(center + Vector3.FORWARD*cos(theta)*dim.z)
		widths.append(dim.x*r)
		heights.append(dim.y*r)
	_loft(surface,rings,widths,heights,top,bottom,12,.065,seed)

static func _emberback() -> Dictionary:
	var body := _surface()
	var lum := _surface()
	var shell := Color("#63584b")
	var underside := Color("#2b2b29")
	var tissue := Color("#653e35")
	var copper := Color("#c28a64")
	var hot := Color("#f9b25d")
	_loft(body,[Vector3(0,.76,1.02),Vector3(0,.88,.68),Vector3(0,.92,.27),Vector3(0,.77,-.16),Vector3(0,.63,-.45)],
		[.06,.43,.46,.32,.22],[.04,.30,.41,.26,.19],shell,underside,14,.08,19)
	_loft(body,[Vector3(0,.73,-.10),Vector3(0,.66,-.40),Vector3(0,.55,-.69),Vector3(0,.48,-.82)],
		[.16,.33,.25,.08],[.14,.28,.20,.08],tissue,underside,13,.13,22)
	# Meridian field name is Emberback: a transverse heat vent and broad
	# heat shield crown, not a spider with a literal row of conventional eyes.
	_loft(body,[Vector3(0,.67,-.37),Vector3(0,.75,-.58),Vector3(0,.71,-.76),Vector3(0,.62,-.87)],
		[.21,.42,.35,.12],[.12,.13,.10,.026],shell.lerp(copper,.38),underside,12,.062,92)
	for side: float in [-1.0,1.0]:
		_loft(body,[Vector3(side*.25,.51,-.56),Vector3(side*.35,.48,-.72),Vector3(side*.34,.38,-.89),Vector3(side*.19,.34,-1.02)],
			[.12,.106,.077,.006],[.106,.09,.05,.005],copper,tissue,9,.08,5)
		for n in 3:
			var at := Vector3(side*(.13+.071*n),.626+.012*n,-.825+.047*n)
			_loft(lum,[at,at+Vector3(side*.043,.005,.009)],[.012,.009],[.014,.008],hot,Color("#be6334"),6,.04,n)
		for n in 3:
			var z: float = [.72,.37,.03][n]
			var bank := 1.06+float(n)*.05
			var fragment := .035*side*(float(n)-1.0)
			_loft(body,[Vector3(side*.29,.76,z+.22),Vector3(side*.31,bank,z+.055),
				Vector3(side*.22,bank+.16+fragment,z-.033),Vector3(side*.03,bank+.20+fragment,z-.16)],
				[.094,.19,.14,.012],[.065,.13,.08,.010],shell.lerp(copper,.16+.07*n),underside,11,.10,n)
			# Irregular chipped lip over the heat pocket. It follows the plates
			# instead of adding a second row of identical dorsal spikes.
			_loft(body,[Vector3(side*.31,bank+.035,z+.16),Vector3(side*.42,bank+.039,z+.054),
				Vector3(side*.39,bank-.063,z-.062),Vector3(side*.27,bank-.097,z-.157)],
				[.059,.058,.046,.010],[.048,.054,.031,.008],copper.lerp(shell,.30+.12*n),tissue,8,.065,n+84)
			var vent := Vector3(side*.30,bank-.092,z-.13)
			_loft(lum,[vent,vent+Vector3(side*.087,-.026,-.038)],[.009,.005],[.016,.004],hot,Color("#b75d3d"),6,.04,n)
	var chains := []
	var limb := _surface()
	for row in 2:
		for side: float in [-1.0,1.0]:
			var pivot := Vector3(side*.25,.70,.44-.70*row)
			for pair in 2:
				var z := .22-.44*pair
				var front := row==1
				var reach := (.62+.095*pair)*side
				var knee := Vector3(reach,.49+.085*float(front),z*(1.30 if front else 1.46))
				var heel := Vector3(reach*1.20,-.29,z*2.05 + (.11 if not front else -.11))
				var origin := Vector3(-side*.06,.02,z)
				var front_tip := heel+Vector3(side*.108,-.395,-.13)
				var bone := chains.size()*2
				chains.append([pivot+origin,pivot+knee,pivot+front_tip,side,row*2+pair])
				_loft(limb,[origin,origin.lerp(knee,.34),knee,heel.lerp(knee,.4),heel,front_tip],
					[.137,.156,.111,.109,.067,.017],[.12,.118,.105,.073,.047,.019],shell,underside,10,.066,row*7+pair,[bone,[0.0,0.0,.46,1.0,1.0,1.0],pivot])
				_loft(limb,[origin.lerp(knee,.30),knee+Vector3(-side*.033,.075,0),
					knee+Vector3(side*.042,-.02,z*.29),heel.lerp(knee,.53)],
					[.086,.112,.089,.015],[.050,.067,.053,.017],copper.lerp(shell,.35),tissue,8,.06,pair,[bone,[0.0,.33,.60,1.0],pivot])
				_loft(limb,[heel,front_tip+Vector3(-side*.031,.01,.028),front_tip+Vector3(-side*.10,-.008,-.015)],
					[.040,.032,.008],[.032,.021,.008],shell,underside,7,.08,pair,[bone,[1.0,1.0,1.0],pivot])

	return {"body":_finish(body),"light":_finish(lum),"limbs":[[_finish(limb),Vector3.ZERO]],"chains":chains,"bounds":AABB(Vector3(-1.8,-.35,-1.63),Vector3(3.6,2.04,3.48))}

static func _glasshorn() -> Dictionary:
	var body := _surface()
	var lum := _surface()
	var moss := Color("#667159")
	var slate := Color("#586866")
	var limestone := Color("#afac86")
	var throat := Color("#303431")
	var horn := Color("#9a8f74")
	var jade := Color("#465b53")
	_loft(body,[Vector3(0,.59,1.24),Vector3(0,.79,.93),Vector3(0,.81,.42),Vector3(0,.82,-.26),Vector3(0,.73,-.59)],
		[.06,.39,.62,.58,.34],[.05,.27,.50,.43,.31],moss,throat,14,.08,32)
	# The muzzle narrows into the padded nose instead of meeting a
	# flat disk. Darker outer ribs tuck the nostril seams into the mask.
	var muzzle := Color("#354d49")
	_loft(body,[Vector3(0,.76,-.24),Vector3(0,.78,-.62),Vector3(0,.63,-.92),
		Vector3(0,.548,-1.19),Vector3(0,.532,-1.34),Vector3(0,.522,-1.405)],
		[.22,.42,.37,.263,.144,.037],[.23,.34,.26,.165,.089,.031],slate,throat,11,.045,2,[],
		[slate,slate,slate,slate.lerp(muzzle,.42),muzzle,muzzle])
	_loft(body,[Vector3(0,.61,-.85),Vector3(0,.45,-1.058),Vector3(0,.43,-1.25),Vector3(0,.466,-1.365)],
		[.24,.235,.159,.047],[.075,.102,.065,.022],jade,throat,8,.049,32)
	# A few overlapping armor saddles and an exposed flank. Electric-glass
	# prongs frame the snout; the silhouette is not a generic rock rhino.
	for index in 4:
		var z: float = [.81,.44,.04,-.34][index]
		var peak: float = [1.17,1.37,1.36,1.22][index]
		var shift: float = [-.037,.018,-.06,.027][index]
		_loft(body,[Vector3(shift-.12,peak-.27,z+.24),Vector3(shift,peak-.13,z+.08),
			Vector3(shift+.02,peak,z-.08),Vector3(shift-.02,peak-.17,z-.26)],
			[.24,.50-absf(shift),.34,.08],[.13,.17,.16,.04],
			limestone.lerp(slate,.36+.09*float(index%3)),jade,11,.085,21+index*24)
	for side: float in [-1.0,1.0]:
		for index in 2:
			var z: float = [.60,-.29][index]+side*.044
			_loft(body,[Vector3(side*.35,1.12,z-.11),Vector3(side*.56,.98,z),
				Vector3(side*.64,.89,z-.16),Vector3(side*.61,.77,z-.26)],
				[.085,.19,.145,.025],[.10,.105,.09,.025],slate.lerp(limestone,.29),jade,10,.079,index+4)
		# A stepped chalcedony prong grows out of a dark collar, following
		# the original reach. Use the original horn and light triangle
		# budgets, but let the glass read by its layered cross section.
		var rise := side*.06
		var collar := Color("#37605a")
		var celadon := Color("#80b19b")
		var pale_glass := Color("#d5e8c6")
		var stained := Color("#668a82")
		_loft(body,[Vector3(side*.16,.72,-1.01),Vector3(side*.248,.826,-1.123),
			Vector3(side*.326,.954+rise*.44,-1.259),Vector3(side*.378,1.099+rise*.76,-1.343),
			Vector3(side*.39,1.22+rise,-1.415)],
			[.137,.108,.076,.049,.007],[.112,.086,.080,.053,.008],
			pale_glass,Color("#304743"),8,.031,31+int(side),[],
			[collar,stained,pale_glass,celadon,pale_glass])
		var glint := Vector3(side*.405,1.057+rise*.68,-1.302)
		_loft(lum,[glint,glint+Vector3(side*.014,.087,-.065)],[.015,.006],[.013,.007],
			Color("#bbdfb6"),Color("#789f90"),6,.031,41)

	for side: float in [-1.0,1.0]:
		_loft(body,[Vector3(side*.32,.77,-.74),Vector3(side*.46,.76,-.85),Vector3(side*.45,.54,-1.03)],
			[.15,.11,.013],[.19,.105,.017],horn,slate,9,.13,69)
		_ellipsoid(body,Vector3(side*.331,.776,-.942),Vector3(.08,.082,.108),throat,throat,8)
		_ellipsoid(lum,Vector3(side*.374,.790,-.981),Vector3(.022,.023,.034),Color("#baddb0"),Color("#86ab9a"),8)
		var nostril := Vector3(side*.206,.603,-1.219)
		_loft(body,[nostril+Vector3(-side*.026,.017,.042),nostril,
			nostril+Vector3(-side*.025,-.013,-.044),nostril+Vector3(-side*.064,-.020,-.081)],
			[.010,.036,.030,.006],[.007,.018,.013,.004],Color("#283d38"),throat,9,.032,57)
		for fold in 3:
			var y := .63+.066*fold
			_loft(body,[Vector3(side*.40,y+.064,-.51-.019*fold),Vector3(side*.485,y,-.534),
				Vector3(side*.48,y-.023,-.756+fold*.037)],
				[.024,.031,.005],[.025,.019,.005],limestone.lerp(slate,.48+.081*fold),jade,7,.07,88+fold)
	var chains := []
	var limb := _surface()
	for row in 2:
		for side: float in [-1.0,1.0]:
			var crouch := .05*float(row)
			var hip := Vector3(side*.38,.60+crouch,.59-.99*row)
			var knee := Vector3(side*.085,-.27,.08*(1.0-2.0*row))
			var toe := Vector3(side*.103,-.54-crouch,-.13)
			var bone := chains.size()*2
			chains.append([hip,hip+knee,hip+toe,side,row])
			_loft(limb,[Vector3(0,.22,0),Vector3(side*.034,.005,.013),knee,toe],
				[.17,.21,.143,.129],[.19,.26,.16,.091],moss,throat,11,.10,row,[bone,[0.0,0.0,.47,1.0],hip])
			for dig in 3:
				var x := (float(dig)-1.0)*.10
				_loft(limb,[toe+Vector3(x,.035,.096),toe+Vector3(x,0,-.07),toe+Vector3(x,-.017,-.15)],
					[.047,.051,.017],[.048,.052,.015],horn,slate,7,.08,dig,[bone,[1.0,1.0,1.0],hip])
	return {"body":_finish(body),"light":_finish(lum),"limbs":[[_finish(limb),Vector3.ZERO]],"chains":chains,"bounds":AABB(Vector3(-.98,-.31,-1.55),Vector3(1.96,1.70,3.07))}

static func _lumawing() -> Dictionary:
	var body := _surface()
	var lum := _surface()
	var blue := Color("#37576b")
	var oxide := Color("#775473")
	var pale := Color("#e0b488")
	var fog := Color("#76b2b2")
	var dark := Color("#283a4d")
	_loft(body,[Vector3(0,.53,.61),Vector3(0,.57,.35),Vector3(0,.61,-.08),Vector3(0,.65,-.36),Vector3(0,.67,-.51)],
		[.017,.102,.168,.127,.047],[.026,.12,.165,.13,.057],fog,dark,11,.07,17)
	for side: float in [-1.0,1.0]:
		var socket := Vector3(side*.096,.709,-.390)
		_ellipsoid(body,socket,Vector3(.071,.057,.089),dark,blue,11)
		_ellipsoid(lum,socket+Vector3(side*.032,.011,-.015),Vector3(.036,.032,.049),Color("#d1edac"),Color("#7ca680"),11)
		_loft(body,[socket,Vector3(side*.15,.83,-.48),Vector3(side*.221,.93,-.615)],
			[.033,.016,.003],[.031,.014,.003],pale,oxide,6,.06,8)
		_loft(body,[Vector3(side*.05,.56,.29),Vector3(side*.075,.51,.60),Vector3(side*.22,.47,.94)],
			[.036,.035,.003],[.026,.021,.003],pale,oxide,7,.11,8)
	for j in 4:
		_ellipsoid(lum,Vector3(0,.755-.043*j,-.08+.12*j),Vector3(.037-.006*j,.021,.031),Color("#bbd5a4"),fog,j)
	var limbs := []
	for row in 2:
		for side: float in [-1.0,1.0]:
			var wing := _surface()
			var shank := Vector3(side*.33,.058,.15+.10*row)
			# Lobed living membrane: articulated like four wings, with the
			# leading edge pulled taut and the trailing edge scalloped.
			var contour := [
				Vector3.ZERO,
				Vector3(side*(.38-.05*row),.104,-.22+.19*row),
				Vector3(side*(.72-.15*row),.124,-.184+.27*row),
				Vector3(side*(.94-.18*row),.075,.055+.24*row),
				Vector3(side*(1.11-.21*row),.030,.31+.27*row),
				Vector3(side*(.86-.18*row),.010,.222+.23*row),
				Vector3(side*(.78-.16*row),-.052,.507+.22*row),
				Vector3(side*(.58-.13*row),-.051,.393+.21*row),
				Vector3(side*(.47-.11*row),-.106,.604+.23*row),
				Vector3(side*.12,-.029,.420+.15*row),
			]
			var rings: Array[PackedVector3Array] = []
			for zoom: float in [.26,.54,.77,1.0]:
				var band := PackedVector3Array()
				for index in contour.size():
					var p := shank.lerp(contour[index],zoom)
					p.y += sin(zoom*PI)*(.029+.032*sin(float(index)*.95))
					band.append(p)
				rings.append(band)
			for index in contour.size():
				var nxt := (index+1)%contour.size()
				var sea := fog.lerp(blue,.11+.15*row)
				_tri(wing,shank,rings[0][index],rings[0][nxt],sea)
				for k in range(1,rings.size()):
					var ink: Color = [sea,sea.lerp(pale,.46),oxide.lerp(blue,.14+row*.21),dark.lerp(oxide,.43)][k]
					if k>=2 and index in [3,5,7] and row==0:
						ink = ink.lerp(pale,.37)
					_tri(wing,rings[k-1][index],rings[k][index],rings[k][nxt],ink)
					_tri(wing,rings[k-1][index],rings[k][nxt],rings[k-1][nxt],ink)
			for index in [2,4,6,8]:
				var end: Vector3 = contour[index]
				_loft(wing,[Vector3.ZERO,shank,shank.lerp(end,.62)+Vector3.UP*.045,end],
					[.022,.020,.011,.002],[.024,.016,.008,.003],pale.lerp(fog,.46),dark,6,.052,row)
			limbs.append([_finish(wing),Vector3(side*.10,.65,-.14+.35*row)])
	return {"body":_finish(body),"light":_finish(lum),"limbs":limbs}
