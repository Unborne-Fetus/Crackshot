extends RefCounted
## Art is cached per species. Sculpted lofts and veins fuse into one surface
## per articulated part so ornament does not translate into per-piece draws.
const Species = preload("res://scripts/basin_fauna_species.gd")
const SKIN = preload("res://shaders/fauna_surface.gdshader")

static func palette() -> Array[Material]:
	var skin := ShaderMaterial.new()
	skin.shader = SKIN
	# Keep the existing finish explicit when headless exports cannot reflect defaults.
	skin.set_shader_parameter(&"micro_relief",.65)
	var eye := StandardMaterial3D.new()
	eye.vertex_color_use_as_albedo = true
	eye.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return [skin,eye]

static func build(kind: int) -> Dictionary:
	match kind:
		0: return _emberback()
		1: return _glasshorn()
		2: return _lumawing()
		_: return _new_species(kind)

static func _surface() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface

static func _finish(surface: SurfaceTool) -> ArrayMesh:
	surface.index()
	return surface.commit()

# Append fitted witness geometry as ordinary triangles. SurfaceTool.append_from
# copies source indices into a previously unindexed destination; later raw
# triangles are then left outside that index buffer. Keep the destination
# consistently unindexed until _finish() deduplicates the entire body.
static func _append_body_geometry(surface: SurfaceTool, piece: ArrayMesh) -> void:
	var data := piece.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	for i: int in indices:
		_vertex(surface,points[i],normals[i],colors[i])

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
		rib_pigments: Array[Color]=[],end_cap_pigment: Color=Color.TRANSPARENT) -> void:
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
			cc.append(end_cap_pigment if i==rings.size()-1 and end_cap_pigment.a!=0.0
				else underside.lerp(rib_top,clampf(shade,.05,.95)))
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
		_tri(surface,points[-1],rings[-1][nxt],rings[-1][j],top if end_cap_pigment.a==0.0 else end_cap_pigment,bind,0.0 if bind.is_empty() else float(bind[1][-1]))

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

# Thin overlapping cheek scales sit on the real face, not an artist's
# proxy volume. Seat their roots in skin and bake the caps into the
# existing body surface, with no per-plate instances or materials.
static func _cheek_scales(body: SurfaceTool,head: ArrayMesh,kind: int,skin: Color,dark: Color,accent: Color) -> PackedVector3Array:
	var contact := PackedVector3Array()
	var box := head.get_aabb()
	var center := box.get_center()
	var head_faces := head.get_faces()
	var length := box.size.z
	var height := box.size.y
	var seat_width := box.size.x
	var lift := clampf(seat_width*.044,.009,.032)
	for side: float in [-1.,1.]:
		var axis := Vector3.RIGHT*side
		for row in 2:
			var y := center.y-height*(.115+.102*row)
			var z := center.z+length*(-.032+.105*row)
			var half_h := height*(.090+.017*(kind%3))
			var half_z := length*(.105+.019*(kind%4))
			var at := Vector2(y,z)
			var corners := [Vector2(half_h*.85,-half_z*.68),Vector2(half_h*.42,half_z),
				Vector2(-half_h*.86,half_z*.56),Vector2(-half_h*.69,-half_z*.79)]
			var crest_seat := _cheek_contact(head_faces,at,axis,box)
			var roots := PackedVector3Array()
			for step: Vector2 in corners:
				var seat := _cheek_contact(head_faces,at+step,axis,box)
				if not seat.is_finite():
					break
				roots.append(seat-axis*(lift*.52))
			if roots.size()!=4 or not crest_seat.is_finite():
				continue
			var crest := crest_seat+axis*(lift*(1.0-.18*row))
			var ink := skin.lerp(accent,.38 if row==0 else .56)
			# Match exterior winding on both sides.
			for i in 4:
				var j := (i+1)%4
				var bevel := ink.lerp(dark,.31 if i>=2 else .05)
				_tri(body,crest,roots[j] if side>0.0 else roots[i],roots[i] if side>0.0 else roots[j],bevel)
			if side>0.0:
				_tri(body,roots[0],roots[1],roots[2],dark)
				_tri(body,roots[0],roots[2],roots[3],dark)
			else:
				_tri(body,roots[0],roots[2],roots[1],dark)
				_tri(body,roots[0],roots[3],roots[2],dark)
			contact.append(crest_seat)
			contact.append(crest)
	return contact

static func _cheek_contact(faces: PackedVector3Array,yz: Vector2,axis: Vector3,box: AABB) -> Vector3:
	var best := Vector3.INF
	var start := Vector3(box.get_center().x,yz.x,yz.y)+axis*(box.size.x+.15)
	var nearest := INF
	for i in range(0,faces.size(),3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(start,-axis,faces[i],faces[i+1],faces[i+2])
		if hit is Vector3 and start.distance_squared_to(hit)<nearest:
			best=hit
			nearest=start.distance_squared_to(hit)
	return best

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
	var face := _surface()
	_loft(face,[Vector3(0,.73,-.10),Vector3(0,.66,-.40),Vector3(0,.55,-.69),Vector3(0,.48,-.82)],
		[.16,.33,.25,.08],[.14,.28,.20,.08],tissue,underside,13,.13,22)
	var jaw := _finish(face)
	_append_body_geometry(body,jaw)
	# Segmented ventral armor. Low overlapping rib plates taper along the
	# abdomen into the dark flexible waist; all are part of the body mesh.
	for rib in 5:
		var z := .76-float(rib)*.205
		var span: float = [.24,.34,.37,.33,.24][rib]
		# Sink the upper edge into the continuous abdominal loft. Keep the
		# ventral ridges, but eliminate the detached ornamental plate look.
		# The previous attachment correction hid too much of the lower
		# contour. Extend down while preserving the embedded upper edge.
		var belly_y := .592-.027*float(rib)
		_loft(body,[Vector3(0,belly_y,z+.105),Vector3(0,belly_y-.056,z+.048),
			Vector3(0,belly_y-.049,z-.048),Vector3(0,belly_y+.037,z-.105)],
			[span*.70,span,span*.93,span*.60],[.148,.156,.147,.138],
			tissue.lerp(shell,.32),Color("#785544"),10,.035,rib+120)
		for side: float in [-1.,1.]:
			_loft(body,[Vector3(side*span*.55,belly_y+.048,z+.06),Vector3(side*span*.85,belly_y+.009,z),
				Vector3(side*span*.61,belly_y+.044,z-.065)],
				[.057,.061,.038],[.081,.075,.063],copper.lerp(shell,.36),underside,7,.045,rib+130)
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
	var leg_roots:=PackedVector3Array()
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
				var embedded:=origin+Vector3(-side*.095,.045,0)
				leg_roots.append(pivot+embedded)
				_loft(limb,[embedded,origin.lerp(knee,.27),knee,heel.lerp(knee,.4),heel,front_tip],
					[.149,.165,.111,.109,.067,.017],[.142,.130,.105,.073,.047,.019],shell,underside,10,.066,row*7+pair,[bone,[0.0,0.0,.46,1.0,1.0,1.0],pivot])
				_loft(limb,[origin.lerp(knee,.30),knee+Vector3(-side*.033,.075,0),
					knee+Vector3(side*.042,-.02,z*.29),heel.lerp(knee,.53)],
					[.086,.112,.089,.015],[.050,.067,.053,.017],copper.lerp(shell,.35),tissue,8,.06,pair,[bone,[0.0,.33,.60,1.0],pivot])
				_loft(limb,[heel,front_tip+Vector3(-side*.031,.01,.028),front_tip+Vector3(-side*.10,-.008,-.015)],
					[.040,.032,.008],[.032,.021,.008],shell,underside,7,.08,pair,[bone,[1.0,1.0,1.0],pivot])

	var relief := _cheek_scales(body,jaw,0,tissue,underside,copper)
	var emberback_body:=_finish(body)
	emberback_body.set_meta(&"cheek_scales",relief)
	emberback_body.set_meta(&"leg_roots",leg_roots)
	return {"body":emberback_body,"light":_finish(lum),"limbs":[[_finish(limb),Vector3.ZERO]],"chains":chains,"bounds":AABB(Vector3(-1.8,-.35,-1.63),Vector3(3.6,2.04,3.48))}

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
	var face_surface := _surface()
	_loft(face_surface,[Vector3(0,.76,-.24),Vector3(0,.78,-.62),Vector3(0,.63,-.92),
		Vector3(0,.548,-1.19),Vector3(0,.532,-1.34),Vector3(0,.522,-1.405)],
		[.22,.42,.37,.263,.144,.037],[.23,.34,.26,.165,.089,.031],slate,throat,11,.045,2,[],
		[slate,slate,slate,slate.lerp(muzzle,.42),muzzle,muzzle])
	var muzzle_face := _finish(face_surface)
	_append_body_geometry(body,muzzle_face)
	var glasshorn_eye_seats := PackedVector3Array()
	var glasshorn_roots: Array[Vector3] = []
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
		# Anchor the two glass prongs inside the actual faceted muzzle
		# rather than relying on a hand-estimated starting coordinate.
		var prong_root := _fitted_ornament_root(muzzle_face,Vector3(0,.63,-.92),
			Vector3(side*.248,.826,-1.123),.095,glasshorn_roots)
		_loft(body,[prong_root,Vector3(side*.248,.826,-1.123),
			Vector3(side*.326,.954+rise*.44,-1.259),Vector3(side*.378,1.099+rise*.76,-1.343),
			Vector3(side*.39,1.22+rise,-1.415)],
			[.137,.108,.076,.049,.007],[.112,.086,.080,.053,.008],
			pale_glass,Color("#304743"),8,.031,31+int(side),[],
			[collar,stained,pale_glass,celadon,pale_glass])
		var glint := Vector3(side*.405,1.057+rise*.68,-1.302)
		_loft(lum,[glint,glint+Vector3(side*.014,.087,-.065)],[.015,.006],[.013,.007],
			Color("#bbdfb6"),Color("#789f90"),6,.031,41)

	for side: float in [-1.0,1.0]:
		var horn_root := _fitted_ornament_root(muzzle_face,Vector3(0,.78,-.62),
			Vector3(side*.46,.76,-.85),.10,glasshorn_roots)
		_loft(body,[horn_root,Vector3(side*.46,.76,-.85),Vector3(side*.45,.54,-1.03)],
			[.15,.11,.013],[.19,.105,.017],horn,slate,9,.13,69)
		glasshorn_eye_seats.append(_fitted_eye(lum,muzzle_face,Vector3(0,.735,-.942),side,.42,1.1,Color("#baddb0"),throat,1))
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
	var leg_roots:=PackedVector3Array()
	for row in 2:
		for side: float in [-1.0,1.0]:
			var crouch := .05*float(row)
			var hip := Vector3(side*.38,.60+crouch,.59-.99*row)
			var knee := Vector3(side*.085,-.27,.08*(1.0-2.0*row))
			var toe := Vector3(side*.103,-.54-crouch,-.13)
			var bone := chains.size()*2
			chains.append([hip,hip+knee,hip+toe,side,row])
			var embedded:=Vector3(-side*.075,.25,0)
			leg_roots.append(hip+embedded)
			_loft(limb,[embedded,Vector3(side*.022,.005,.013),knee,toe],
				[.19,.21,.143,.129],[.22,.26,.16,.091],moss,throat,11,.10,row,[bone,[0.0,0.0,.47,1.0],hip])
			for dig in 3:
				var x := (float(dig)-1.0)*.10
				_loft(limb,[toe+Vector3(x,.035,.096),toe+Vector3(x,0,-.07),toe+Vector3(x,-.017,-.15)],
					[.047,.051,.017],[.048,.052,.015],horn,slate,7,.08,dig,[bone,[1.0,1.0,1.0],hip])
	var eye_art := _finish(lum)
	eye_art.set_meta(&"eye_seats",glasshorn_eye_seats)
	eye_art.set_meta(&"eye_head_faces",muzzle_face.get_faces())
	var relief := _cheek_scales(body,muzzle_face,1,slate,throat,limestone)
	var glasshorn_body := _finish(body)
	glasshorn_body.set_meta(&"cheek_scales",relief)
	glasshorn_body.set_meta(&"facial_roots",PackedVector3Array(glasshorn_roots))
	glasshorn_body.set_meta(&"leg_roots",leg_roots)
	return {"body":glasshorn_body,"light":eye_art,"limbs":[[_finish(limb),Vector3.ZERO]],"chains":chains,"bounds":AABB(Vector3(-.98,-.31,-1.55),Vector3(1.96,1.70,3.07))}

static func _lumawing() -> Dictionary:
	var body := _surface()
	var lum := _surface()
	var blue := Color("#37576b")
	var oxide := Color("#775473")
	var pale := Color("#e0b488")
	var fog := Color("#76b2b2")
	var dark := Color("#283a4d")
	var thorax_surface := _surface()
	_loft(thorax_surface,[Vector3(0,.53,.61),Vector3(0,.57,.35),Vector3(0,.61,-.08),Vector3(0,.65,-.36),Vector3(0,.67,-.51)],
		[.017,.102,.168,.127,.047],[.026,.12,.165,.13,.057],fog,dark,11,.07,17)
	var thorax_face := _finish(thorax_surface)
	_append_body_geometry(body,thorax_face)
	var lumawing_eye_seats := PackedVector3Array()
	var antenna_roots: Array[Vector3] = []
	for side: float in [-1.0,1.0]:
		lumawing_eye_seats.append(_fitted_eye(lum,thorax_face,Vector3(0,.683,-.390),side,.18,.61,Color("#d1edac"),dark,2))
		var socket := _fitted_ornament_root(thorax_face,Vector3(0,.65,-.36),Vector3(side*.15,.83,-.48),.028,antenna_roots)
		_loft(body,[socket,Vector3(side*.15,.83,-.48),Vector3(side*.221,.93,-.615)],
			[.033,.016,.003],[.031,.014,.003],pale,oxide,6,.06,8)
		_loft(body,[Vector3(side*.05,.56,.29),Vector3(side*.075,.51,.60),Vector3(side*.22,.47,.94)],
			[.036,.035,.003],[.026,.021,.003],pale,oxide,7,.11,8)
	# The former fixed-height glow dots mostly lay inside the tapering body.
	# Use paired, pigmented scales whose bases follow the actual shell.
	var scutes := _lumawing_scutes(body,thorax_face.get_faces(),pale,fog,oxide)
	var limbs := []
	for row in 2:
		for side: float in [-1.0,1.0]:
			var wing := _surface()
			# Centers lie inside the kernel of each concave outline, so the
			# scallops do not fold back across the adjacent membrane.
			var shank := Vector3(side*(.61-.14*row),.058,-.035+.215*row)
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
			var sea := fog.lerp(blue,.11+.15*row)
			var pigments: Array[Color] = [sea,sea.lerp(pale,.46),oxide.lerp(blue,.14+row*.21),dark.lerp(oxide,.43)]
			var points := PackedVector3Array([shank])
			var colors := PackedColorArray([sea])
			for k in rings.size():
				for index in contour.size():
					points.append(rings[k][index])
					var ink := pigments[k]
					if k>=2 and index in [3,5,7] and row==0:
						ink = ink.lerp(pale,.37)
					colors.append(ink)
			var faces := PackedInt32Array()
			var width := contour.size()
			for index in width:
				var nxt := (index+1)%width
				faces.append_array([0,1+index,1+nxt])
				for k in range(1,rings.size()):
					var inner := 1+(k-1)*width
					var outer := inner+width
					faces.append_array([inner+index,outer+index,outer+nxt,inner+index,outer+nxt,inner+nxt])
			var normals := PackedVector3Array()
			normals.resize(points.size())
			for i in range(0,faces.size(),3):
				var a := faces[i]
				# Godot uses clockwise faces; mirror the winding with the wing.
				if side<0.0:
					var swap := faces[i+1]
					faces[i+1] = faces[i+2]
					faces[i+2] = swap
				var b := faces[i+1]
				var c := faces[i+2]
				var normal := (points[c]-points[a]).cross(points[b]-points[a])
				for vertex in [a,b,c]:
					normals[vertex] += normal
			for i in faces:
				_vertex(wing,points[i],normals[i].normalized(),colors[i])
			# The original straight spokes skipped an entire camber ring and
			# cut across the membrane. Branch only along real membrane edges
			# and panel diagonals; each vein is embossed into its own wing.
			var membrane := pale.lerp(fog,.34+.15*row)
			for index: int in [0,4,6,8]:
				var ridge := PackedVector3Array([shank])
				for band in rings:
					ridge.append(band[index])
				_lumawing_vein(wing,ridge,[.021,.025,.019,.013,.001],membrane,dark)
				if index in [4,6,8]:
					var next := index+1
					_lumawing_vein(wing,PackedVector3Array([rings[1][index],rings[2][next],rings[3][next]]),
						[.016,.013,.001],membrane.lerp(oxide,.21),dark)
			# The second row enters the narrow rear thorax more deeply.
			limbs.append([_finish(wing),Vector3(side*(.074-.022*row),.63,-.14+.35*row)])
	var relief := _cheek_scales(body,thorax_face,2,fog,dark,pale)
	var lumawing_body := _finish(body)
	lumawing_body.set_meta(&"dorsal_scute_vertices",scutes)
	lumawing_body.set_meta(&"cheek_scales",relief)
	lumawing_body.set_meta(&"facial_roots",PackedVector3Array(antenna_roots))
	var lumawing_eyes := _finish(lum)
	lumawing_eyes.set_meta(&"eye_seats",lumawing_eye_seats)
	lumawing_eyes.set_meta(&"eye_head_faces",thorax_face.get_faces())
	return {"body":lumawing_body,"light":lumawing_eyes,"limbs":limbs}

static func _lumawing_scutes(body: SurfaceTool,shell: PackedVector3Array,pale: Color,fog: Color,oxide: Color) -> PackedVector3Array:
	var witness := PackedVector3Array()
	for row in 4:
		var taper := 1.0-float(row)*.11
		for side: float in [-1.0,1.0]:
			var center := Vector2(side*(.043-.004*row),-.10+.12*row+side*.005)
			var crown := _dorsal_seat(shell,center)
			if not crown.is_finite():
				continue
			crown.y += .029*taper
			var rim := PackedVector3Array()
			for corner: Vector2 in [Vector2(.0,-.047),Vector2(.023,.005),Vector2(.0,.051),Vector2(-.023,.005)]:
				var foot := _dorsal_seat(shell,center+corner*taper)
				if foot.is_finite():
					rim.append(foot-Vector3.UP*.011)
			if rim.size()!=4:
				continue
			var shade := oxide.lerp(fog,.22+row*.05)
			var ridge := pale.lerp(fog,.26+float(row)*.11)
			var normals := PackedVector3Array()
			var top_normal := Vector3.ZERO
			for i in 4:
				var n := (crown-rim[i]).cross(rim[(i+1)%4]-rim[i])
				normals.append(n)
				top_normal += n
			for i in 4:
				var next := (i+1)%4
				_vertex(body,rim[i],(normals[(i+3)%4]+normals[i]).normalized(),shade)
				_vertex(body,rim[next],(normals[i]+normals[next]).normalized(),shade)
				_vertex(body,crown,top_normal.normalized(),ridge)
			witness.append_array(rim)
			witness.append(crown)
	return witness


# A triangular rib with both feet buried into the membrane and the
# crest above it. Four asymmetric colored faces per span, not round rods.
static func _lumawing_vein(wing: SurfaceTool,path: PackedVector3Array,widths: Array,crest: Color,shadow: Color) -> void:
	var rib: Array[PackedVector3Array] = []
	for i in path.size():
		var bearing := path[mini(path.size()-1,i+1)]-path[maxi(0,i-1)]
		var side := Vector3.UP.cross(bearing).normalized()*float(widths[i])
		var center := path[i]
		rib.append(PackedVector3Array([center+side-Vector3.UP*.009,
			center+Vector3.UP*(float(widths[i])*.67),center-side-Vector3.UP*.009]))
	for i in range(1,rib.size()):
		var a := rib[i-1]
		var b := rib[i]
		_relief_face(wing,a[0],a[1],b[0],shadow,crest,shadow)
		_relief_face(wing,b[0],a[1],b[1],shadow,crest,crest)
		_relief_face(wing,a[1],a[2],b[1],crest,shadow,crest)
		_relief_face(wing,b[1],a[2],b[2],crest,shadow,shadow)

static func _new_species(kind: int) -> Dictionary:
	var data := Species.info(kind)
	var gait: int = data[2]
	var w: float = data[3]
	var h: float = data[4]
	var l: float = data[5]
	var span: float = data[6]
	var skin := Color(data[9])
	var dark := Color(data[10])
	var flash := Color(data[11])
	var body := _surface()
	var light := _surface()
	var mat_center: float = h*(.72 if gait==Species.Gait.STALK else .57)
	var profile := Vector3(w,h,l)
	var ribs := [.07,.74,1.0,.82,.36,.06]
	var rise := [.0,.09,.21,.13,.07,-.05]
	match kind:
		4,16: ribs = [.025,.38,.77,.98,.70,.028]; rise = [-.11,-.07,.04,.06,.04,-.08]
		7,17: ribs = [.045,.82,1.0,.67,.39,.06]; rise = [-.06,.03,.08,.07,.13,.1]
		9,15: ribs = [.11,.85,1.0,.99,.84,.17]; rise = [-.12,-.01,.16,.11,-.09,-.10]
		10,14: ribs = [.42,.93,1.0,.80,.52,.05]; rise = [-.05,.11,.14,.04,-.03,-.11]
		11: ribs = [.09,.61,.94,.89,.63,.08]; rise = [-.16,-.08,-.04,.01,.09,.04]
		12: ribs = [.009,.22,.52,.93,1.0,.28]; rise = [-.13,-.1,-.09,-.03,.02,.01]
		13: ribs = [.025,.35,.62,.91,.77,.010]; rise = [-.21,-.16,-.09,.01,.09,.08]
	var points: Array = []
	var widths: Array = []
	var heights: Array = []
	for i in ribs.size():
		points.append(Vector3(0,mat_center+float(rise[i])*h,l*(.54-.20*i)))
		widths.append(w*float(ribs[i]))
		heights.append(maxf(.018,h*float(ribs[i])*(.27 if kind==12 else .38)))
	# Preserve the authored torso and head topology. The face mesh is
	# temporarily retained only to locate each real eye/skin intersection.
	var height_scale := h*.29
	var head_point := Vector3(0,mat_center+(height_scale*.21 if gait==Species.Gait.STALK else 0.0),-.40*l)
	var face_mesh: ArrayMesh
	var dorsal:=Species.dorsal_colors(kind)
	var eye_center := head_point
	var torso_surface := _surface()
	_loft(torso_surface,points,widths,heights,skin,dark,10,.07,kind,[],dorsal)
	var authored_torso := _finish(torso_surface)
	var torso_faces := authored_torso.get_faces()
	_append_body_geometry(body,authored_torso)
	if kind in [12,14,19]:
		face_mesh = authored_torso
		eye_center = Vector3(points[3])
	else:
		var throat: Vector3 = head_point+Vector3(0,-.04*h,.22*l)
		var snout: Vector3 = head_point+Vector3(0,-.07*h,-.18*l)
		var head_surface := _surface()
		_loft(head_surface,[throat,head_point,snout],[w*.35,w*.52,w*.14],[height_scale*.5,height_scale*.68,height_scale*.25],skin.lerp(flash,.22),dark,8,.09,kind)
		face_mesh = _finish(head_surface)
		_append_body_geometry(body,face_mesh)
	var eye_seats := PackedVector3Array()
	for side: float in [-1.0,1.0]:
		eye_seats.append(_fitted_eye(light,face_mesh,eye_center,side,w,h,flash,dark,kind))
	var limbs: Array = []
	var chains: Array = []
	var facial_roots: Array[Vector3] = []
	var leg_roots:=PackedVector3Array()
	var dorsal_contacts := _fit_dorsal_shell(body,kind,profile,skin,dark,flash,torso_faces) if kind in [5,9,15] else PackedVector3Array()
	var shard_fit: Array[Vector3] = []
	var crest_fit: Array[Vector3] = []
	var mantle_fit := _new_species_ornament(body,kind,profile,mat_center,skin,dark,flash,face_mesh,eye_center,facial_roots,torso_faces,shard_fit,crest_fit)
	var flank_torso := torso_faces.duplicate()
	if face_mesh!=authored_torso:
		flank_torso.append_array(face_mesh.get_faces())
	if kind==7:
		# Mire Skipper's front legs retract across a very thin chest.
		# Fit shared pectoral tissue under it, in the torso surface, so
		# the rolling upper-leg cap stays hidden throughout the bound.
		for side:float in [-1.,1.]:
			var pigment := skin.lerp(flash,.15)
			_loft(body,[Vector3(side*w*.12,mat_center+h*.23,-.18*l),
				Vector3(side*w*.17,mat_center+h*.17,-.29*l),
				Vector3(side*w*.18,mat_center+h*.16,-.36*l),
				Vector3(side*w*.15,mat_center+h*.12,-.45*l)],
				[w*.10,w*.28,w*.29,w*.14],[h*.06,h*.12,h*.11,h*.065],
				pigment,dark,8,.055,kind)
	var skin_relief := PackedVector3Array()
	var skin_solids: Array[PackedVector3Array] = []
	if kind in [7,12,14,17]:
		skin_relief = _surface_detail(body,kind,profile,torso_faces,skin,dark,flash,skin_solids)
	# Preserve the original torso prefix and terminal flank triangle slices.
	# Other articulated parts are authored into separate surfaces.
	var relief := _cheek_scales(body,face_mesh,kind,skin,dark,flash)
	var flank_seats := _species_detail(body,kind,profile,mat_center,skin,dark,flash,flank_torso,points)
	if Species.flight(gait):
		_new_species_wings(limbs,kind,profile,points,span,skin,dark,flash)
	elif gait==Species.Gait.UNDULATE:
		for i in 3:
			var fin := _surface()
			# Sample the exact authored spine rather than using a single
			# guessed height along the taper. Each rotating fin has a
			# volume around its pivot, including the narrower tail root.
			var station:float=l*(.19+i*.14)
			var pivot:=Vector3(0,_spine_height(points,station),station)
			# Thick Roller lobes and narrow swept Wyrm fins share the original hinge.
			var needle := w<.40
			_loft(fin,[Vector3(0,0,-.115*l),Vector3.ZERO,Vector3(0,0,.075*l)],
				[w*.065,w*.12,w*.055],[h*.045,h*.085,h*.038],skin,dark,6,.025,kind+i)
			for side in [-1.0,1.0]:
				var reach := w*(1.07 if needle else .79)*(1.0-.085*i)
				var chord := l*(.052 if needle else .082)*(1.0-.10*i)
				var loft := h*(.019 if needle else .040)
				_loft(fin,[Vector3(side*w*.032,-h*.018,-.030*l),
					Vector3(side*reach*.29,h*.017,.015*l),
					Vector3(side*reach*.67,h*(.086 if needle else .044),.109*l),
					Vector3(side*reach,h*(.13 if needle else -.11),l*(.254 if needle else .188))],
					[chord*.35,chord,chord*.61,.0025],[loft,loft,loft*.58,.0015],
					skin.lerp(flash,.43),dark,8,.062,kind*5+i)
			limbs.append([_finish(fin),pivot])
	else:
		var leg_mesh := _surface()
		var pairs := 3 if gait==Species.Gait.SCUTTLE else (1 if kind in [3,17] else 2)
		for row in pairs:
			for side: float in [-1.0,1.0]:
				var z: float = (float(row)/float(maxi(1,pairs-1))-.48)*l*.69 if pairs>1 else .05*l
				var hip := Vector3(side*w*.47,mat_center,z)
				var knee := Vector3(side*span*.73,h*(.52 if gait==Species.Gait.STALK else .35),z+.15*l*(1.0 if row%2 else -1.0))
				var toe := Vector3(side*span,.036,z+(.12 if row==0 else -.12)*l)
				var link := chains.size()*2
				var thickness := minf(.14,w*(.28 if gait==Species.Gait.GRAZE else .20))
				chains.append([hip,knee,toe,side,row])
				# Seat the skinned root deep inside the actual sculpted
				# spine. Bone rest positions, knee and foot targets stay
				# exactly as authored, so the gait timing is unchanged.
				var embedded:=Vector3(side*w*.16,_spine_height(points,z),z)
				leg_roots.append(embedded)
				# The first cap never needs visible bulk. Narrow it for the
				# four thin-bodied rigs whose inner ring rolled out through
				# the skin, while retaining every exposed segment and bone.
				var cap_width := .145 if kind==7 else (.31 if kind in [6,8,18] else 1.24)
				var cap_height := .135 if kind==7 else (.29 if kind in [6,8,18] else 1.18)
				_loft(leg_mesh,[embedded,hip.lerp(knee,.35),knee,knee.lerp(toe,.52),toe],
					[thickness*cap_width,thickness*.88,thickness*.67,thickness*.56,thickness*.26],
					[thickness*cap_height,thickness*.88,thickness*.67,thickness*.56,thickness*.22],skin,dark,7,.05,kind+row,
					[link,[0.,.08,.49,.99,1.],Vector3.ZERO])
				if gait==Species.Gait.GRAZE:
					_ground_foot(leg_mesh,kind,toe,thickness,l,skin,dark,flash,link,row)
				else:
					_loft(leg_mesh,[toe+Vector3(0,.03,.05),toe,toe+Vector3(0,.008,-.12*l)],[thickness*.60,thickness*.78,.014],[.034,.033,.014],
						flash.lerp(skin,.55),dark,6,.035,row,[link,[1.,1.,1.],Vector3.ZERO])
		limbs.append([_finish(leg_mesh),Vector3.ZERO])
	var art := {"body":_finish(body),"light":_finish(light),"limbs":limbs}
	art.body.set_meta(&"cheek_scales",relief)
	art.light.set_meta(&"eye_seats",eye_seats)
	art.light.set_meta(&"eye_head_faces",face_mesh.get_faces())
	if not skin_relief.is_empty():
		art.body.set_meta(&"dorsal_surface_relief",skin_relief)
	if not skin_solids.is_empty():
		art.body.set_meta(&"dorsal_surface_solids",skin_solids)
	art.body.set_meta(&"flank_seats",flank_seats)
	art.body.set_meta(&"flank_skin_triangles",flank_torso.size()/3)
	art.body.set_meta(&"facial_roots",PackedVector3Array(facial_roots))
	if not crest_fit.is_empty():
		art.body.set_meta(&"fitted_crest_contacts",PackedVector3Array(crest_fit))
	if not shard_fit.is_empty():
		art.body.set_meta(&"dorsal_crystal_contacts",PackedVector3Array(shard_fit))
	if not mantle_fit.is_empty():
		art.body.set_meta(&"dorsal_mantle_fit",mantle_fit)
	if not dorsal_contacts.is_empty():
		art.body.set_meta(&"dorsal_shell_contacts",dorsal_contacts)
		art.body.set_meta(&"dorsal_shell_skin",torso_faces)
	if not chains.is_empty():
		art.chains = chains
		art.body.set_meta(&"leg_roots",leg_roots)
		art.bounds = AABB(Vector3(-span-.38,-.31,-l-.44),Vector3((span+.38)*2,h+1.02,(l+.44)*2))
	return art

# Light Glintweaver ridges, chunky Rust Dredger overlap, and Shard
# Tortoise ridged plates. Roots are fit to the real loft and share the
# existing moving torso draw, with no additional runtime meshes or joints.
static func _fit_dorsal_shell(body: SurfaceTool,kind: int,profile: Vector3,skin: Color,dark: Color,flash: Color,
		faces: PackedVector3Array) -> PackedVector3Array:
	var contacts := PackedVector3Array()
	if faces.is_empty():
		return contacts
	var rows := 4 if kind==15 else 3
	var span := profile.x*(.16 if kind==5 else (.29 if kind==9 else .24))
	var length := profile.z
	for row in rows:
		var station := length*(.30-float(row)*(.167 if rows==4 else .235))
		for flank in [-1.0,1.0]:
			var x := float(flank)*span*(.56+float(row)*.12)
			var axis := Vector3(x,4.0,station)
			var high := -INF
			for i in range(0,faces.size(),3):
				var hit: Variant = Geometry3D.ray_intersects_triangle(axis,Vector3.DOWN,faces[i],faces[i+1],faces[i+2])
				if hit is Vector3:
					high=maxf(high,float(hit.y))
			if not is_finite(high):
				continue
			var seat := Vector3(x,high,station)
			var height := profile.y*(.054 if kind==5 else (.095 if kind==9 else .144))
			var lean := Vector3(float(flank)*span*.26,height,length*.031)
			var top := skin.lerp(flash,.33 if kind==9 else (.47 if kind==15 else .71))
			var root := seat-Vector3.UP*(height*.45)
			var tip := seat+lean
			_loft(body,[root,seat-Vector3.BACK*length*.027,tip,tip+Vector3.BACK*length*.066],
				[span*.22,span*.47,span*.39,span*.07],[height*.46,height*.54,height*.31,height*.05],
				top,dark,6,.055,kind+row)
			contacts.append(seat)
			contacts.append(tip)
	return contacts

# Grounded grazers have worn soles rather than a generic pointed foot.
# Keep the original gait contact and full distal weight for all added detail.
static func _ground_foot(surface: SurfaceTool,kind: int,toe: Vector3,width: float,length_: float,
		skin: Color,dark: Color,flash: Color,link: int,row: int) -> void:
	var ankle := [link,[1.,1.,1.],Vector3.ZERO]
	var shale := kind==15
	var boot := dark.lerp(skin,.36 if shale else .56)
	_loft(surface,[toe+Vector3(0,.029,.035),toe,toe+Vector3(0,0,-.043*length_)],
		[width*.47,width*.66,width*.25],[.029,.031,.016],boot,dark,8,.025,row,ankle)
	var tracks: Array = [-1.,0.,1.] if shale else [-1.,1.]
	for lane: float in tracks:
		var pad := toe+Vector3(lane*width*(.42 if shale else .36),0,0)
		var span := width*(.19 if shale else .24)
		var reach := (.097 if shale else (.118 if kind==18 else .103))*length_
		var splay := lane*width*(.22 if shale else .075)
		var cap := flash.lerp(boot,.64 if shale else .74)
		_loft(surface,[pad+Vector3(0,.010,-.024*length_),pad+Vector3(splay*.45,-.001,-.070*length_),
			pad+Vector3(splay,-.005,-reach)],
			[span*.76,span,span*.54],[.020,.022,.012],cap,boot,6,.032,kind+row,ankle)

# Fit the eye to the actual sculpted head surface, not a guessed offset.
# Dark orbital rim, iris and dark pupil are one closed mesh with no new draw.
static func _fitted_eye(light: SurfaceTool,head: ArrayMesh,center: Vector3,side: float,w: float,h: float,flash: Color,dark: Color,kind: int) -> Vector3:
	var axis := Vector3(side,0,0)
	var origin := center+axis*w*2.0+Vector3.UP*h*.035
	var seat := center+axis*w*.43+Vector3.UP*h*.035
	var nearest := INF
	var faces := head.get_faces()
	for i in range(0,faces.size(),3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(origin,-axis,faces[i],faces[i+1],faces[i+2])
		if hit is Vector3 and origin.distance_squared_to(hit)<nearest:
			nearest=origin.distance_squared_to(hit)
			seat=hit
	var r := clampf(w*.092,.025,.052) if kind==18 else clampf(w*.080,.020,.045)
	var rim := dark.darkened(.36)
	var iris := flash.lerp(Color("#927347"),.53) if kind==18 else flash.lerp(dark,.27)
	var pupil := Color("#15171a")
	var aperture := Vector2(.29,.27) # Round on the small and aerial fauna.
	match kind:
		3,6,15,18: aperture = Vector2(.45,.19) # Panoramic grazing and wading eyes.
		8,9,16: aperture = Vector2(.18,.43) # Narrow vertical pupils on the low stalkers.
	# The generic loft closed its front face in iris pigment, putting a
	# bright dot back in the middle of the dark ring. Color the terminal
	# ring and cap consistently, while keeping the same closed topology.
	_loft(light,[seat-axis*r*.70,seat,seat+axis*r*.40,seat+axis*r*.68],
		[r*.82,r,r*.67,r*aperture.x],[r*.74,r*.86,r*.59,r*aperture.y],
		iris,rim,8 if kind==18 else 6,.0,kind,[],[rim,rim,iris,pupil],pupil)
	return seat

# Integrated surface relief adds detail without new materials or draw calls.
# The original broad Mire back and the crest between the Vesper petals
# were unbroken smooth loft faces at close range. Seat shallow dermal
# nodules / membranes on their real shell rather than laying on a decal.
static func _dorsal_seat(shell: PackedVector3Array, xz: Vector2, underside: bool=false) -> Vector3:
	var start := Vector3(xz.x,3.0,xz.y)
	var height := INF if underside else -INF
	for i in range(0,shell.size(),3):
		var contact: Variant = Geometry3D.ray_intersects_triangle(start,Vector3.DOWN,shell[i],shell[i+1],shell[i+2])
		if contact is Vector3:
			height = minf(height,contact.y) if underside else maxf(height,contact.y)
	return Vector3(xz.x,height,xz.y)

static func _surface_detail(body: SurfaceTool,kind: int,p: Vector3,shell: PackedVector3Array,skin: Color,dark: Color,
		flash: Color,solids: Array[PackedVector3Array]) -> PackedVector3Array:
	var witness := PackedVector3Array()
	if kind==7:
		# Offset the two sides and vary each size so this reads as skin,
		# not a uniform array of studs. Every rim sinks into the shell.
		var stations := [Vector2(.33,.22),Vector2(.53,.10),Vector2(.27,.04),
			Vector2(.39,-.08),Vector2(.18,-.15),Vector2(.24,-.20)]
		for side: float in [-1.0,1.0]:
			for i in stations.size():
				var coordinate: Vector2 = stations[i]
				var at := Vector2(p.x*coordinate.x*side,p.z*(coordinate.y+side*.018*cos(float(i)*2.4)))
				var seat := _dorsal_seat(shell,at)
				if not seat.is_finite(): continue
				var height := .012+.008*(.5+.5*sin(float(i)*2.63+side*.45))
				var radius := .013+height*.63
				var cap := seat+Vector3.UP*height
				var rim := PackedVector3Array()
				for j in 6:
					var angle := float(j)*TAU/6.0
					var offset := Vector2(cos(angle),sin(angle)*1.28)*radius
					var point := _dorsal_seat(shell,at+offset.rotated(float(i)*.59))
					if point.is_finite(): rim.append(point-Vector3.UP*.0015)
				if rim.size()!=6: continue
				var crest := skin.lerp(flash,.35+.06*float(i%3))
				var edge := skin.lerp(dark,.21)
				for j in 6:
					_relief_face(body,cap,rim[j],rim[(j+1)%6],crest,edge,edge)
				_finish_outward_relief(body,cap,rim,edge,solids)
				witness.append_array(PackedVector3Array([seat,cap,rim[0]]))
	elif kind==12:
		# Tide Manta: pairs of broad, swept-back shoulder scutes interrupt
		# the otherwise smooth dorsal skin. Only their thin edges rise above
		# the original hull, so the swimming silhouette and wing roots stay put.
		for side: float in [-1.0,1.0]:
			for row in 3:
				var at := Vector2(side*p.x*(.28+.055*row),p.z*(-.16+.093*row))
				var seat := _dorsal_seat(shell,at)
				var edge := PackedVector3Array()
				for corner: Vector2 in [Vector2(-.052,-.044),Vector2(.085,-.017),
						Vector2(.066,.069),Vector2(-.041,.041)]:
					var root := _dorsal_seat(shell,at+Vector2(side*corner.x*p.x,corner.y*p.z))
					if root.is_finite():
						edge.append(root-Vector3.UP*.0018)
				if not seat.is_finite() or edge.size()!=4:
					continue
				var crest := seat+Vector3.UP*(.017+.002*row)
				var high := skin.lerp(flash,.34+.055*row)
				var shade := skin.lerp(dark,.31)
				for j in 4:
					var next := (j+1)%4
					_relief_face(body,crest,edge[j],edge[next],high,shade,shade)
				_finish_outward_relief(body,crest,edge,shade,solids)
				witness.append_array(PackedVector3Array([seat,crest,edge[0]]))
	elif kind==17:
		# Veil Runner: six narrow swept scales carry the bright dorsal
		# stripe into relief without widening its slim running profile.
		for side: float in [-1.0,1.0]:
			for row in 3:
				var locus := Vector2(.29+.045*row,-.16+.117*row)
				var at := Vector2(side*p.x*locus.x,p.z*locus.y)
				var seat := _dorsal_seat(shell,at)
				var rim := PackedVector3Array()
				for offset: Vector2 in [Vector2(-.055,-.012),Vector2(.005,-.045),
						Vector2(.094,.023),Vector2(.019,.061)]:
					var root := _dorsal_seat(shell,at+Vector2(side*p.x*offset.x,p.z*offset.y))
					if root.is_finite(): rim.append(root-Vector3.UP*.0017)
				if not seat.is_finite() or rim.size()!=4:
					continue
				var peak := seat+Vector3.UP*(.014-.0015*row)
				var ridge := skin.lerp(flash,.56-.063*row)
				var shade := skin.lerp(dark,.24)
				for j in 4:
					_relief_face(body,peak,rim[j],rim[(j+1)%4],ridge,shade,shade)
				_finish_outward_relief(body,peak,rim,shade,solids)
				witness.append_array(PackedVector3Array([seat,peak,rim[0]]))
	else:
		# Vesper's branching crown sees grazing views during its hover.
		# Build complete triangular cross-sections inside the existing bell,
		# so no open ribbon edges show between the luminous ribs and skin.
		for side: float in [-1.0,1.0]:
			for i in 4:
				var branch := side*float(i)
				var rings := PackedVector3Array()
				var colors := PackedColorArray()
				var middle := PackedVector3Array()
				for j in 5:
					var t := float(j)/4.0
					var bend := t*(.22+.115*float(i))
					var xz := Vector2(side*p.x*(.045+bend),p.z*(.24-.105*float(i)-t*.16+sin(t*PI)*branch*.011))
					var seat := _dorsal_seat(shell,xz)
					var breadth := lerpf(.009,.0035,t)
					var tangent := Vector2(side*p.x*(.22+.115*float(i)),
						p.z*(-.16+PI*cos(t*PI)*branch*.011))
					var perpendicular := Vector2(-tangent.y,tangent.x).normalized()*breadth
					var rim_a := _dorsal_seat(shell,xz+perpendicular)-Vector3.UP*.0018
					var rim_b := _dorsal_seat(shell,xz-perpendicular)-Vector3.UP*.0018
					# The two longest tips meet the changing outline of the bell.
					# Try a slightly more inward station rather than cap in open air.
					if not (seat.is_finite() and rim_a.is_finite() and rim_b.is_finite()):
						for amount: float in [.96,.92,.88,.84,.80]:
							var inner := xz*Vector2(amount,1.0)
							seat = _dorsal_seat(shell,inner)
							rim_a = _dorsal_seat(shell,inner+perpendicular)-Vector3.UP*.0018
							rim_b = _dorsal_seat(shell,inner-perpendicular)-Vector3.UP*.0018
							if seat.is_finite() and rim_a.is_finite() and rim_b.is_finite():
								break
					if not (seat.is_finite() and rim_a.is_finite() and rim_b.is_finite()):
						break
					var peak := seat+Vector3.UP*((.009+.005*sin(.5*PI*t))*(1.0-t*.68))
					rings.append_array(PackedVector3Array([rim_a,peak,rim_b]))
					colors.append_array(PackedColorArray([skin.lerp(dark,.19),skin.lerp(flash,.61-t*.28),skin.lerp(dark,.23)]))
					if j==2:
						middle = PackedVector3Array([seat,peak,rim_a])
				if rings.size()!=15:
					continue
				_emit_bell_fiber(body,rings,colors)
				witness.append_array(middle)
				solids.append(rings)
	return witness

static func _emit_bell_fiber(body: SurfaceTool,points: PackedVector3Array,colors: PackedColorArray) -> void:
	var start_normal := (points[2]-points[0]).cross(points[1]-points[0])
	var tangent := (points[3]+points[4]+points[5])-(points[0]+points[1]+points[2])
	var flipped := start_normal.dot(tangent)>0.
	_bell_fiber_face(body,points,colors,0,1,2,flipped)
	for ring in 4:
		for side in 3:
			var a := ring*3+side
			var b := ring*3+(side+1)%3
			_bell_fiber_face(body,points,colors,b,a,a+3,flipped)
			_bell_fiber_face(body,points,colors,b,a+3,b+3,flipped)
	_bell_fiber_face(body,points,colors,12,14,13,flipped)

static func _bell_fiber_face(body: SurfaceTool,points: PackedVector3Array,colors: PackedColorArray,
		a: int,b: int,c: int,flipped: bool) -> void:
	var first := c if flipped else b
	var second := b if flipped else c
	var normal := (points[second]-points[a]).cross(points[first]-points[a]).normalized()
	if normal.y>0.:
		normal = normal.lerp(Vector3.UP,.22).normalized()
	for corner: int in [a,first,second]:
		_vertex(body,points[corner],normal,colors[corner])

# The rim is sampled slightly inside the real body. Cap it with the
# opposite winding so detachable tools and grazing views see a solid.
static func _finish_outward_relief(body: SurfaceTool,peak: Vector3,rim: PackedVector3Array,
		shade: Color,solids: Array[PackedVector3Array]) -> void:
	for k in range(1,rim.size()-1):
		var a := rim[0]
		var b := rim[k]
		var c := rim[k+1]
		# The manta's right and left footprints are mirrored.
		if (c-a).cross(b-a).y>0.0:
			_tri(body,a,c,b,shade)
		else:
			_tri(body,a,b,c,shade)
	var shape := PackedVector3Array([peak])
	shape.append_array(rim)
	solids.append(shape)

# Soften normals at the low jelly ridges; preserve actual highlight
# movement without sharp facets that read like machined metal.
static func _relief_face(body: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,ca: Color,cb: Color,cc: Color) -> void:
	# Godot treats clockwise triangles as front-facing. Biased vertex
	# normals alone cannot correct back-facing panels on the crown.
	var normal := (c-a).cross(b-a).normalized()
	var flip := normal.y<0.0
	if flip: normal = -normal
	normal = normal.lerp(Vector3.UP,.28).normalized()
	_vertex(body,a,normal,ca)
	_vertex(body,c if flip else b,normal,cc if flip else cb)
	_vertex(body,b if flip else c,normal,cb if flip else cc)

# Fit every exposed flank ridge to the actual body. Longitudinal taper
# varies considerably by species, so nominal percentage-of-width positions
# can leave entire ornaments hovering a quarter metre outside the torso.
static func _flank_seat(shell: PackedVector3Array, point: Vector3, side: float, spine: Array) -> Vector3:
	var axis := Vector3.RIGHT*side
	for probe in 2:
		var edge := -INF
		for vi in range(0,shell.size(),3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(point+axis*2.0,-axis,shell[vi],shell[vi+1],shell[vi+2])
			if hit is Vector3:
				edge = maxf(edge,Vector3(hit).dot(axis))
		if is_finite(edge):
			return Vector3(edge*side,point.y,point.z)
		point.y = _spine_height(spine,point.z)
	return Vector3(INF,INF,INF)

static func _species_detail(body: SurfaceTool,kind: int,p: Vector3,base: float,skin: Color,dark: Color,flash: Color,
		flank_shell: PackedVector3Array,spine: Array) -> PackedVector3Array:
	var w := p.x
	var h := p.y
	var l := p.z
	var gait: int = Species.info(kind)[2]
	var count := 3+kind%3
	var seats := PackedVector3Array()
	for side: float in [-1.,1.]:
		for i in count:
			var t := float(i)/maxf(1.,float(count-1))
			var nominal := Vector3(side*w*(.76+.10*sin(t*PI)),base+h*(.02+.055*sin(t*PI)),l*(.25-.49*t))
			var seat := _flank_seat(flank_shell,nominal,side,spine)
			if not seat.is_finite(): continue
			seats.append(seat)
			var rib := seat-Vector3.RIGHT*side*w*.021
			match gait:
				Species.Gait.GRAZE, Species.Gait.SCUTTLE:
					_loft(body,[rib+Vector3(-side*w*.06,0,.065*l),rib+Vector3(side*w*.065,h*.045,0),rib+Vector3(-side*w*.06,-h*.025,-.054*l)],
						[w*.085,w*.14,.008],[h*.045,h*.065,.008],skin.lerp(flash,.25),dark,6,.05,kind+i)
				Species.Gait.STALK, Species.Gait.BOUND:
					_loft(body,[rib+Vector3(-side*w*.03,h*.05,.06*l),rib,rib+Vector3(-side*w*.08,-h*.07,-.05*l)],
						[w*.045,w*.067,.006],[h*.034,h*.04,.006],skin.lightened(.11),dark,5,.04,kind+i)
				Species.Gait.GLIDE, Species.Gait.HOVER:
					_loft(body,[rib+Vector3(-side*w*.07,0,.05*l),rib,rib+Vector3(-side*w*.06,-h*.02,-.04*l)],
						[w*.10,w*.13,.008],[h*.035,h*.042,.006],skin.lerp(flash,.37),dark,6,.04,kind+i)
				_:
					_loft(body,[rib+Vector3(-side*w*.09,0,.065*l),rib,rib+Vector3(-side*w*.07,-h*.04,-.052*l)],
						[w*.09,w*.14,.009],[h*.05,h*.055,.007],skin.lerp(flash,.18),dark,6,.05,kind+i)
	return seats

# Seat the ornament's original root axis against the true closed face.
# Keep an inward cap, so the surface intersects the skin rather than
# merely touching it. The recorded pairs are checked against actual mesh
# vertices by the roster regression.
static func _fitted_ornament_root(face: ArrayMesh,center: Vector3,target: Vector3,embed: float,roots: Array[Vector3]) -> Vector3:
	var axis := center.direction_to(target)
	var origin := center+axis*(face.get_aabb().size.length()+center.distance_to(target)+1.0)
	var seat := center
	var distance := INF
	var faces := face.get_faces()
	for i in range(0,faces.size(),3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(origin,-axis,faces[i],faces[i+1],faces[i+2])
		if hit is Vector3 and origin.distance_squared_to(hit)<distance:
			distance=origin.distance_squared_to(hit)
			seat=hit
	var anchor := seat-axis*minf(embed,seat.distance_to(center)*.7)
	roots.append(seat)
	roots.append(anchor)
	return anchor


# Replace the four blade-shaped flat faces with faceted mineral growths.
# Each base crosses the real roof surface; tops remain within the old
# height envelope. Bake the solids into the same single torso draw.
static func _shard_tortoise_crystals(body: SurfaceTool,dome: PackedVector3Array,p: Vector3,base: float,
		skin: Color,dark: Color,flash: Color,contacts: Array[Vector3]) -> void:
	for side: float in [-1.0,1.0]:
		for row in 2:
			var xz := Vector2(side*p.x*(.44+.15*row),p.z*(.26-.20*row))
			var seat := _dorsal_seat(dome,xz)
			if not seat.is_finite():
				continue
			var root := seat-Vector3.UP*p.y*.081
			var peak := Vector3(xz.x+side*p.x*(.106-.014*row),base+p.y*(.91-.078*row),xz.y-p.z*.084)
			var shoulder := root.lerp(peak,.59)
			var axis := root.direction_to(peak)
			var side_axis := axis.cross(Vector3.BACK).normalized()
			var fore_axis := side_axis.cross(axis).normalized()
			var bottom := PackedVector3Array()
			var top := PackedVector3Array()
			var radius := p.x*(.089+.014*row)
			# Unequal facets expose alternating glassy and dark mineral faces.
			var tint: Array[Color] = [
				skin.lerp(flash,.88),skin.lerp(flash,.47),skin.lerp(dark,.24),skin.lerp(flash,.65)]
			for index in 4:
				var turn := float(index)*TAU/4.0 + .27*side - .21*float(row)
				var off := side_axis*cos(turn)*radius + fore_axis*sin(turn)*radius*1.36
				bottom.append(root+off*.80)
				top.append(shoulder+off)
			for index in 4:
				var next := (index+1)%4
				_tri(body,bottom[index],top[next],top[index],tint[index])
				_tri(body,bottom[index],bottom[next],top[next],tint[index])
				_tri(body,top[index],top[next],peak,tint[index].lerp(flash,.18))
			_tri(body,bottom[0],bottom[2],bottom[1],dark)
			_tri(body,bottom[0],bottom[3],bottom[2],dark)
			contacts.append(seat)
			contacts.append(peak)
			for ring in [bottom,top]:
				contacts.append_array(Array(ring))

## A closed ridge with all four corners individually sunk into the host.
## Seated corners close the seam even where a thin crest straddles model ribs.
static func _fitted_crest_ridge(body: SurfaceTool,skin_faces: PackedVector3Array,centre: Vector2,
		radius: Vector2,height: float,accent: Color,shadow: Color,witness: Array[Vector3]) -> void:
	var seat := _dorsal_seat(skin_faces,centre)
	if not seat.is_finite():
		return
	var corners: Array[Vector3] = []
	for local: Vector2 in [Vector2(-1,-.55),Vector2(-.57,1),Vector2(.89,.62),Vector2(.65,-.77)]:
		var contact := _dorsal_seat(skin_faces,centre+local*radius)
		if not contact.is_finite():
			return
		corners.append(contact-Vector3.UP*.017)
	var peak := seat+Vector3(radius.x*.20,height,radius.y*.23)
	var shoulder := seat+Vector3(-radius.x*.11,height*.61,-radius.y*.53)
	_tri(body,corners[0],peak,corners[1],accent.lerp(shadow,.31))
	_tri(body,corners[0],shoulder,peak,accent.lerp(shadow,.19))
	_tri(body,corners[1],peak,corners[2],accent)
	_tri(body,corners[2],shoulder,corners[3],accent.lerp(shadow,.33))
	_tri(body,corners[2],peak,shoulder,accent.lerp(shadow,.15))
	_tri(body,corners[3],shoulder,corners[0],accent.lerp(shadow,.45))
	_tri(body,corners[0],corners[1],corners[2],shadow)
	_tri(body,corners[0],corners[2],corners[3],shadow)
	witness.append(seat)
	witness.append(peak)
	witness.append_array(corners)
	witness.append(shoulder)

static func _new_species_ornament(body: SurfaceTool,kind: int,p: Vector3,base: float,skin: Color,dark: Color,flash: Color,
		face: ArrayMesh,face_center: Vector3,roots: Array[Vector3],torso: PackedVector3Array,shards: Array[Vector3],crests: Array[Vector3]) -> PackedVector3Array:
	var mantle_fit := PackedVector3Array()
	var w := p.x
	var h := p.y
	var l := p.z
	match kind:
		3: # Needle legs plus a hooked, downward feeding bill.
			var bill_tip := Vector3(0,base-h*.08,-.65*l)
			var bill_root := _fitted_ornament_root(face,face_center,bill_tip,h*.10,roots)
			_loft(body,[bill_root,bill_tip,Vector3(0,base-h*.31,-.72*l)],
				[w*.20,w*.12,.009],[h*.075,h*.045,.01],flash,dark,7,.05,kind)
			_loft(body,[Vector3(0,base,.38*l),Vector3(0,base+h*.26,.60*l),Vector3(0,base+h*.14,.92*l)],
				[w*.24,w*.12,.014],[h*.12,h*.075,.008],skin.lerp(flash,.45),dark,8,.08,kind)
		4,15: # Broad dorsal shield or high crystalline dome.
			var cap := _surface()
			_loft(cap,[Vector3(0,base+.05,.60*l),Vector3(0,base+h*.45,.28*l),Vector3(0,base+h*.54,-.07*l),Vector3(0,base+.02,-.51*l)],
				[w*.13,w*.90,w*.90,w*.18],[h*.13,h*.28,h*.27,h*.062],skin.lerp(flash,.42),dark,10,.14,kind)
			var shell := _finish(cap)
			_append_body_geometry(body,shell)
			if kind==4:
				mantle_fit = _fit_ash_mantle(body,torso,shell.get_faces(),p,skin,dark,flash)
				for side: float in [-1.0,1.0]:
					for i in 3:
						# Fold the accent around the curved mantle, not a flat decal.
						var xz := Vector2(side*w*(.30+.088*i),(.25-i*.185)*l)
						_fitted_crest_ridge(body,shell.get_faces(),xz,Vector2(w*.125,l*.060),
							h*(.096-.013*i),flash.lerp(skin,.34+.07*i),dark,crests)
			else:
				_shard_tortoise_crystals(body,shell.get_faces(),p,base,skin,dark,flash,shards)
		5,8,9: # Orb-weaver mandibles, mantis hooks, or stone-shovel claws.
			for side: float in [-1.0,1.0]:
				var jaw := Vector3(side*w*.37,base-h*.03,-l*.38)
				var point := Vector3(side*w*(1.14 if kind==9 else .86),base+h*(.38 if kind==8 else -.11),-l*.61)
				var jaw_root := _fitted_ornament_root(face,face_center,point,minf(w,h)*.20,roots)
				_loft(body,[jaw_root,jaw.lerp(point,.52)+Vector3(side*w*.23,h*.21,.01),point,point+Vector3(-side*.22*w,-h*.19,-l*.14)],
					[w*.38,w*.52,w*.29,.008],[h*.16,h*.14,h*.12,.006],skin.lerp(flash,.46),dark,8,.06,kind)
			if kind==8:
				# Give the folded forehead crest a fitted seat and two readable sides.
				var crown_tip := Vector3(0,base+h*.61,-l*.32)
				var crown_root := _fitted_ornament_root(face,face_center,crown_tip,w*.23,roots)
				_loft(body,[crown_root,crown_root.lerp(crown_tip,.37),crown_root.lerp(crown_tip,.74),crown_tip],
					[w*.20,w*.43,w*.28,.003],[h*.035,h*.052,h*.039,.003],flash,dark,8,.04,kind)
		6,18:
			for side: float in [-1.0,1.0]:
				var start := Vector3(side*w*.31,base+h*.18,-l*.40)
				var apex := start+Vector3(side*w*(1.2 if kind==18 else .45),h*(.49 if kind==18 else .26),l*.26)
				# The horn's socket follows the actual sculpted head rather than
				# a fixed offset from the torso's height.
				var anchor := _fitted_ornament_root(face,face_center,apex,minf(w,h)*.25,roots)
				_loft(body,[anchor,start,start.lerp(apex,.50),apex,apex+Vector3(side*w*.43,h*.21,l*.11)],
					[w*.17,w*.13,w*.098,w*.065,.007],[w*.15,w*.13,w*.095,w*.062,.006],flash,dark,8,.06,kind)
				if kind==18:
					_loft(body,[start.lerp(apex,.56),apex+Vector3(-side*w*.26,h*.18,-l*.19)],[w*.08,.007],[w*.09,.006],flash,skin,6,.02,kind)
			if kind==6:
				for i in 5:
					var z := (.38-.18*i)*l
					_fitted_crest_ridge(body,torso,Vector2(0,z),Vector2(w*.075,l*.072),
						h*(.18+.12*sin(float(i)*.83)),flash.lerp(skin,.41),dark,crests)
		7,17:
			for side: float in [-1.0,1.0]:
				var start := Vector3(side*w*.65,base,.30*l)
				var end := Vector3(side*w*.85,base+h*(.45 if kind==17 else -.22),.70*l)
				_loft(body,[start,start.lerp(end,.66),end],[w*.35,w*.19,.008],[h*.21,h*.09,.009],flash.lerp(skin,.3),dark,8,.11,kind)
		10,11,13:
			for side: float in [-1.0,1.0]:
				var at := Vector3(side*w*.34,base+h*.12,-.40*l)
				var hook := at+Vector3(side*w*.77,h*.25,-l*(.48 if kind==10 else .28))
				var antenna_root := _fitted_ornament_root(face,face_center,hook,minf(w,h)*.24,roots)
				_loft(body,[antenna_root,at.lerp(hook,.50),hook],[w*.15,w*.085,.008],[h*.078,h*.035,.007],flash,dark,6,.05,kind)
				if kind==11:
					var tail := Vector3(side*w*.35,base-.02,.34*l)
					var fan := Vector3(side*w*2.10,base+h*.32,.86*l)
					_loft(body,[tail,tail.lerp(fan,.55),fan],[w*.41,w*.52,.008],[h*.11,h*.07,.007],
						flash.lerp(skin,.36),dark,8,.045,kind)
			if kind==13:
				var prow := Vector3(0,base+.015,-l*.46)
				var beak_root := _fitted_ornament_root(face,face_center,prow+Vector3(0,.012,-l*.20),minf(w,h)*.24,roots)
				_loft(body,[beak_root,prow+Vector3(0,.012,-l*.20),prow+Vector3(0,-h*.16,-l*.30)],
					[w*.34,w*.18,.007],[h*.10,h*.072,.006],flash,skin,8,.02,kind)
				for side: float in [-1.,1.]:
					# Embedded inner roots flare into a forked steering tail.
					# The gap is a silhouette feature, not a painted line.
					var tail := Vector3(side*w*.16,base-h*.08,.35*l)
					var fan := Vector3(side*w*.97,base-h*.145,.89*l)
					_loft(body,[tail,tail.lerp(fan,.53)+Vector3(0,.028,0),fan],
						[w*.24,w*.38,.011],[h*.050,h*.042,.007],
						skin.lerp(flash,.24),dark,8,.035,kind)
		12,16:
			var start := Vector3(0,base,.48*l)
			var length := (1.04 if kind==12 else .55)*l
			_loft(body,[start,start+Vector3(w*.22,.04,length*.35),start+Vector3(-w*.38,.11,length)],
				[w*.49,w*.14,.011],[h*.21,h*.066,.007],flash.lerp(skin,.45),dark,8,.06,kind)
		14,19:
			var count := (8 if kind==14 else 5)
			for i in count:
				var angle := float(i)*TAU/float(count)
				var out := Vector3(sin(angle),0,cos(angle))
				var base_at := out*(w*.53)+Vector3.UP*(base+h*.16)
				var mid := out*(w*(1.52 if kind==14 else 1.22))+Vector3.UP*(base+h*(.16 if kind==14 else .65))
				var end := out*(w*(1.79 if kind==14 else 1.67))+Vector3.UP*(base+h*(.03 if kind==14 else .72))
				_loft(body,[base_at,mid,end],[w*.43,w*.41,.014],[h*.14,h*.09,.008],flash.lerp(skin,.3),dark,7,.04,kind+i)
			for i in (7 if kind==14 else 5):
				var angle := float(i)*TAU/float(7 if kind==14 else 5)
				var arm := Vector3(sin(angle)*w*.71,base-.05,cos(angle)*l*.27)
				var end := arm+Vector3(sin(angle)*w*.66,-h*(.54 if kind==14 else .26),cos(angle)*l*.19)
				var seat := arm
				# The Orchid's two forward roots clear the tapered underside.
				# Sink only those caps into the thorax; preserve the bend and tip.
				if kind==19 and i in [2,3]:
					seat += Vector3(-arm.x*.14,.075,.045*l)
				_loft(body,[seat,arm.lerp(end,.63)+Vector3(0,-h*.08,.033),end],
					[w*.15,w*.102,.006],[h*.11,h*.071,.006],flash.lerp(skin,.36),dark,7,.070,i)
		_:
			pass
	return mantle_fit

# Ash Roller's free shell lip had a window through to sky at its rear.
# A supple mantle closes the real void without thickening the exterior
# armor, filling the existing underside into the adjacent torso surface.
static func _fit_ash_mantle(body: SurfaceTool,torso: PackedVector3Array,cover: PackedVector3Array,p: Vector3,
		skin: Color,dark: Color,flash: Color) -> PackedVector3Array:
	var proof := PackedVector3Array()
	var previous: Array[Vector3] = []
	for station: Vector2 in [Vector2(.115,.34),Vector2(.23,.40),Vector2(.29,.39),Vector2(.35,.30),
		Vector2(.41,.23),Vector2(.45,.16),Vector2(.49,.053),Vector2(.51,.034),Vector2(.53,.011)]:
		var ring: Array[Vector3] = []
		for side: float in [-1.0,1.0]:
			var at := Vector2(p.x*station.y*side,p.z*station.x)
			var lower := _dorsal_seat(torso,at)
			var upper := _dorsal_seat(cover,at,true)
			if not (upper.is_finite() and lower.is_finite()):
				continue
			var foot := lower-Vector3.UP*.013
			var rim := Vector3(at.x,maxf(upper.y+.016,lower.y+.007),at.y)
			ring.append(foot)
			ring.append(rim)
			proof.append_array(PackedVector3Array([lower,upper,foot,rim]))
		if ring.size()!=4: continue
		if previous.is_empty():
			_mantle_panel(body,ring[2],ring[0],ring[3],ring[1],skin,dark,flash)
		else:
			_mantle_panel(body,previous[0],ring[0],previous[1],ring[1],skin,dark,flash)
			_mantle_panel(body,ring[2],previous[2],ring[3],previous[3],skin,dark,flash)
		previous=ring
	if not previous.is_empty():
		_mantle_panel(body,previous[0],previous[2],previous[1],previous[3],skin,dark,flash)
	return proof

static func _mantle_panel(body: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,skin: Color,dark: Color,flash: Color) -> void:
	var shoulder: Vector3 = a.lerp(c,.53)
	var rib: Vector3 = b.lerp(d,.53)
	var shade := skin.lerp(dark,.23)
	var edge := skin.lerp(flash,.25)
	var normal := (b-a).cross(c-a).normalized()
	# One continuous floor-to-lip gradient. The middle tissue remains
	# subdued so the existing shell still leads the silhouette.
	for pair: Array in [[a,shade],[b,shade],[shoulder,skin],[shoulder,skin],[b,shade],[rib,skin],
		[shoulder,skin],[rib,skin],[c,edge],[c,edge],[rib,skin],[d,edge]]:
		_vertex(body,pair[0],normal,pair[1])


# Cinder Kestrel's tapered wing spars carry layered organic primaries,
# not one broad five-triangle fan. Everything stays on the two original
# moving wing surfaces so there are no extra meshes or per-part draw calls.
static func _kestrel_wing(side: float,p: Vector3,span: float,skin: Color,dark: Color,flash: Color) -> ArrayMesh:
	var wing := _surface()
	_loft(wing,[
		Vector3.ZERO,Vector3(side*span*.18,p.y*.08,-p.z*.17),
		Vector3(side*span*.39,p.y*.095,-p.z*.24),Vector3(side*span*.64,p.y*.06,-p.z*.14),
		Vector3(side*span*.82,p.y*.015,p.z*.12),Vector3(side*span*.93,-p.y*.075,p.z*.37)],
		[p.z*.12,p.z*.197,p.z*.217,p.z*.145,p.z*.091,.012],
		[p.y*.052,p.y*.057,p.y*.052,p.y*.047,p.y*.034,.010],skin,dark,10,.045,13)
	for j in 6:
		var t := float(j)/5.0
		var root := Vector3(side*span*lerpf(.12,.74,t),p.y*(.057-.041*t),p.z*(-.09+.12*t*t))
		var tip := Vector3(side*span*(.29+.65*t),p.y*(-.059-.095*t),p.z*(.38+.26*t))
		var bend := root.lerp(tip,.68)+Vector3(side*span*.045,.02,-.021)
		var pigment := skin.lerp(flash,.11+.24*t)
		_loft(wing,[root,root.lerp(bend,.57),bend,tip],
			[p.z*.105,p.z*.112,p.z*.067,.009],[p.y*.025,p.y*.029,p.y*.018,.005],
			pigment,dark,8,.043,37+j)
	return _finish(wing)

# A shared interpolation of the authored loft stations seats each
# appendage in the local torso, including asymmetric tapered profiles.
static func _spine_height(points:Array,station:float) -> float:
	for i in range(points.size()-1):
		var a:Vector3=points[i]
		var b:Vector3=points[i+1]
		if station<=a.z and station>=b.z:
			return lerpf(a.y,b.y,(a.z-station)/(a.z-b.z))
	return float(points[0].y) if station>float(points[0].z) else float(points[-1].y)

static func _new_species_wings(out: Array,kind: int,p: Vector3,spine: Array,span: float,skin: Color,dark: Color,flash: Color) -> void:
	if kind==13:
		for side: float in [-1.0,1.0]:
			out.append([_kestrel_wing(side,p,span,skin,dark,flash),Vector3(side*p.x*.29,_spine_height(spine,0.0),0)])
		return
	var rows := 2 if kind in [10,14,19] else 1
	for row in rows:
		for side: float in [-1.0,1.0]:
			var wing := _surface()
			# Pivot inside the thorax so animated wing roots stay embedded.
			var station:float=.15*p.z*row
			var root := Vector3(side*p.x*.29,_spine_height(spine,station),station)
			var front := Vector3(side*span*.37,p.y*.12,-p.z*(.51 if kind==11 else .25))
			var tip := Vector3(side*span*(.94-.24*row),p.y*(.20 if kind==10 else .045),p.z*(.31 if kind==12 else -.13))
			var back := Vector3(side*span*.53,-.033,p.z*(.43 if kind==12 else .30))
			var aft := Vector3(side*span*.15,-.052,p.z*.47)
			# A cambered membrane catches directional light even with
			# the same five original panels. The outline stays put.
			var rib := Vector3(side*span*.30,p.y*(.23-.05*row),p.z*.04)
			if kind==11:
				front.z *= .40
				tip.z *= .34
				back.z *= 1.42
			if kind in [14,19]:
				tip.y = -p.y*(.30 if kind==14 else .12)
				front.z *= .76
				back.y = -.20
			var outline := [Vector3.ZERO,front,tip,back,aft]
			var edge_colors: Array[Color] = [skin.lerp(dark,.50),skin.lerp(flash,.52),
				skin.lerp(flash,.33),skin.lerp(dark,.19),skin.lerp(dark,.40)]
			var crown := skin.lerp(flash,.74-.15*row)
			for i in outline.size():
				var a: Vector3 = outline[i]
				var b: Vector3 = outline[(i+1)%outline.size()]
				var normal := (rib-a).cross(b-a).normalized()
				if normal.y<0.0:
					normal = -normal
					_vertex(wing,b,normal,edge_colors[(i+1)%outline.size()])
					_vertex(wing,a,normal,edge_colors[i])
				else:
					_vertex(wing,a,normal,edge_colors[i])
					_vertex(wing,b,normal,edge_colors[(i+1)%outline.size()])
				_vertex(wing,rib,normal,crown)
			# Follow the folded membrane from the raised rib to each
			# edge. Four-sided cross-sections keep the individually
			# seated veins below the old shared-stem mesh budget.
			for end: Vector3 in [front,tip,back,aft]:
				var vein_mid := rib.lerp(end,.54)+Vector3.UP*.009
				_loft(wing,[rib-Vector3.UP*.008,vein_mid,end],
					[maxf(.029,p.x*.076),.019,.006],[maxf(.020,p.y*.032),.013,.004],
					skin.lerp(flash,.38),dark,4,.04,kind+row)
			out.append([_finish(wing),root])
