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
	surface.generate_normals()
	surface.index()
	return surface.commit()

static func _tri(surface: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	surface.set_color(tint)
	for p: Vector3 in [a,b,c]:
		surface.add_vertex(p)

## Capped, closed taper along a bent spine. Broad and tall profiles can
## differ at each rib. A controlled offset lets the plates look eroded,
## rather than a row of identical cones.
static func _loft(surface: SurfaceTool,points: Array, widths: Array, heights: Array,
		top: Color, underside: Color,sides: int=10,distort: float=.10,seed: int=0) -> void:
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
	for i in rings.size()-1:
		for j in sides:
			var nxt := (j+1)%sides
			var shade := (.5+.5*sin(TAU*float(j+1)/float(sides)))*(.90+.10*sin(float(i)*3.31))
			var tint := underside.lerp(top,shade)
			_tri(surface,rings[i][j],rings[i+1][j],rings[i+1][nxt],tint)
			_tri(surface,rings[i][j],rings[i+1][nxt],rings[i][nxt],tint)
	for j in sides:
		var nxt := (j+1)%sides
		_tri(surface,points[0],rings[0][j],rings[0][nxt],underside)
		_tri(surface,points[-1],rings[-1][nxt],rings[-1][j],top)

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
	var shell := Color("#4a3935")
	var underside := Color("#261e19")
	var tissue := Color("#825044")
	var copper := Color("#a68265")
	var hot := Color("#f9b25d")
	_loft(body,[Vector3(0,.76,1.02),Vector3(0,.88,.68),Vector3(0,.92,.27),Vector3(0,.77,-.16),Vector3(0,.63,-.45)],
		[.06,.43,.46,.32,.22],[.04,.30,.41,.26,.19],shell,underside,14,.08,19)
	_loft(body,[Vector3(0,.73,-.10),Vector3(0,.66,-.40),Vector3(0,.55,-.69),Vector3(0,.48,-.82)],
		[.16,.33,.25,.08],[.14,.28,.20,.08],tissue,underside,13,.13,22)
	# Wet radial jaw, longer segmented pincers under an armored brow.
	for side: float in [-1.0,1.0]:
		_loft(body,[Vector3(side*.25,.51,-.56),Vector3(side*.32,.44,-.78),Vector3(side*.28,.32,-.94),Vector3(side*.13,.31,-1.02)],
			[.12,.08,.052,.004],[.12,.074,.035,.004],copper,tissue,8,.13,5)
		for n in 3:
			_ellipsoid(lum,Vector3(side*(.20+.034*n),.679-.045*n,-.734+.074*n),Vector3(.036-.004*n,.025,.047-.005*n),hot,Color("#b14725"),n)
		for n in 5:
			var z := .82-.195*float(n)
			_loft(body,[Vector3(side*.16,.94,z+.10),Vector3(side*.26,1.16+.05*n,z),
				Vector3(side*.08,1.25+.043*n,z-.06),Vector3(side*.018,1.34+.035*n,z-.02)],
				[.13,.22,.12,.008],[.065,.12,.08,.009],shell.lerp(copper,.16+.05*n),underside,8,.16,n)
	var limbs := []
	for row in 2:
		for side: float in [-1.0,1.0]:
			var pivot := Vector3(side*.25,.70,.44-.70*row)
			var limb := _surface()
			for pair in 2:
				var z := .22-.44*pair
				var front := row==1
				var reach := (.62+.095*pair)*side
				var knee := Vector3(reach,.60+.11*float(front),z*(1.2 if front else 1.4))
				var ankle := Vector3(reach*1.30,-.40,z*2.1 + (.10 if not front else -.10))
				var origin := Vector3(-side*.06,.02,z)
				var tip := ankle+Vector3(side*.064,-.278,-.08)
				_loft(limb,[origin,origin.lerp(knee,.31),knee,ankle,tip],
					[.14,.12,.082,.041,.007],[.13,.097,.095,.048,.008],shell,underside,9,.11,row*7+pair)
				_loft(limb,[knee+Vector3(side*.015,-.092,0),knee+Vector3(side*.018,.028,0),knee+Vector3(side*.02,.14,z*.38)],
					[.051,.105,.007],[.045,.093,.008],copper,tissue,7,.10,pair)
			limbs.append([_finish(limb),pivot])
	return {"body":_finish(body),"light":_finish(lum),"limbs":limbs}

static func _glasshorn() -> Dictionary:
	var body := _surface()
	var lum := _surface()
	var moss := Color("#667159")
	var slate := Color("#586866")
	var limestone := Color("#9b9d79")
	var throat := Color("#303431")
	var horn := Color("#9a8f74")
	var jade := Color("#465b53")
	_loft(body,[Vector3(0,.59,1.24),Vector3(0,.79,.93),Vector3(0,.81,.42),Vector3(0,.82,-.26),Vector3(0,.73,-.59)],
		[.06,.39,.62,.58,.34],[.05,.27,.50,.43,.31],moss,throat,14,.08,32)
	_loft(body,[Vector3(0,.76,-.24),Vector3(0,.78,-.62),Vector3(0,.63,-.92),Vector3(0,.50,-1.26),Vector3(0,.53,-1.36)],
		[.22,.42,.37,.26,.16],[.23,.34,.26,.17,.12],slate,throat,13,.08,2)
	_loft(body,[Vector3(0,.61,-.85),Vector3(0,.47,-1.06),Vector3(0,.43,-1.32)],
		[.24,.29,.16],[.075,.112,.036],jade,throat,11,.13,32)
	# Very broad rock scutes, sloped toward the coat like eroded shale.
	for index in 6:
		var z := .92-.235*float(index)
		var peak := .98 + .46*sin(float(index+1)*PI/8.0)
		_loft(body,[Vector3(-.13,peak-.29,z+.21),Vector3(0,peak-.15,z+.03),Vector3(.03,peak,z-.09),
			Vector3(-.025,peak-.16,z-.24)],[.20,.42,.32,.13],[.15,.24,.17,.08],
			limestone.lerp(slate,float(index%3)*.18),throat,8,.17,index*24)
		for side: float in [-1.0,1.0]:
			_loft(body,[Vector3(side*.30,peak-.23,z+.1),Vector3(side*.51,peak-.36,z),
				Vector3(side*.59,peak-.48,z-.14)],[.12,.19,.047],[.12,.17,.061],
				slate.lerp(limestone,.28),jade,9,.11,index+2)
	_loft(body,[Vector3(0,.71,-.96),Vector3(0,.89,-1.14),Vector3(0,1.17,-1.33),Vector3(.035,1.42,-1.37)],
		[.21,.16,.086,.009],[.22,.14,.072,.009],horn,slate,10,.19,31)
	for side: float in [-1.0,1.0]:
		_loft(body,[Vector3(side*.32,.77,-.74),Vector3(side*.46,.76,-.85),Vector3(side*.45,.54,-1.03)],
			[.15,.11,.013],[.19,.105,.017],horn,slate,9,.13,69)
		_ellipsoid(body,Vector3(side*.331,.776,-.942),Vector3(.08,.082,.108),throat,throat,8)
		_ellipsoid(lum,Vector3(side*.374,.790,-.981),Vector3(.022,.023,.034),Color("#baddb0"),Color("#86ab9a"),8)
		for j in 3:
			_ellipsoid(body,Vector3(side*(.16+.032*j),.532+.021*j,-1.327+.022*j),Vector3(.05,.030,.032),throat,throat,j)
	var limbs := []
	for row in 2:
		for side: float in [-1.0,1.0]:
			var limb := _surface()
			var crouch := .05*float(row)
			var hip := Vector3(side*.38,.60+crouch,.59-.99*row)
			var knee := Vector3(side*.085,-.27,.08*(1.0-2.0*row))
			var toe := Vector3(side*.103,-.54-crouch,-.13)
			_loft(limb,[Vector3(0,.22,0),Vector3(side*.034,.005,.013),knee,toe],
				[.17,.21,.143,.129],[.19,.26,.16,.091],moss,throat,11,.10,row)
			for dig in 3:
				var x := (float(dig)-1.0)*.10
				_loft(limb,[toe+Vector3(x,.035,.096),toe+Vector3(x,0,-.07),toe+Vector3(x,-.017,-.15)],
					[.047,.051,.017],[.048,.052,.015],horn,slate,7,.08,dig)
			limbs.append([_finish(limb),hip])
	return {"body":_finish(body),"light":_finish(lum),"limbs":limbs}

static func _lumawing() -> Dictionary:
	var body := _surface()
	var lum := _surface()
	var blue := Color("#37576b")
	var oxide := Color("#775473")
	var pale := Color("#dba885")
	var fog := Color("#668e94")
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
			var a := Vector3(0,0,0)
			var b := Vector3(side*(.70-.15*row),.117,-.15+.26*row)
			var c := Vector3(side*(1.02-.20*row),.045,.31+.27*row)
			var d := Vector3(side*(.78-.16*row),-.011,.30+.22*row)
			var e := Vector3(side*(.68-.16*row),-.063,.53+.23*row)
			var shank := Vector3(side*.33,.058,.15+.10*row)
			for panel in [[a,b,shank],[b,c,shank],[c,d,shank],[d,e,shank],[e,a,shank]]:
				_tri(wing,panel[0],panel[1],panel[2],(fog if panel[0]==a else oxide).lerp(pale,.31 if row==0 else .17))
			for end: Vector3 in [b,c,d,e]:
				_loft(wing,[a,shank,end],[.033,.024,.004],[.031,.019,.003],pale,dark,6,.05,row)
			limbs.append([_finish(wing),Vector3(side*.10,.65,-.14+.35*row)])
	return {"body":_finish(body),"light":_finish(lum),"limbs":limbs}
