extends RefCounted
## Twelve shared, low-poly silhouettes: six canopy/structural species and
## six distinct understories. Each vegetation surface carries its own color.
const LARGE_NAMES := ["Amber Veilwoods","Iris Fans","Brine Chimneys","Ribbonwood Groves","Cinder Censers","Moonspindle Orchards"]
const GROUND_NAMES := ["Citrine Bladegrass","Prism Sedge","Tide Reeds","Wine Fronds","Ember Scrub","Ghost Lamps"]
const BARK := [Color("#635039"),Color("#514664"),Color("#2e5960"),Color("#4e3d45"),Color("#6c3f30"),Color("#474054")]
const STEM := [Color("#aa723a"),Color("#896b9e"),Color("#3a8789"),Color("#86616d"),Color("#bd7541"),Color("#755ea8")]
const LEAF := [Color("#c89636"),Color("#9d76a7"),Color("#51b3a7"),Color("#a75673"),Color("#d1884c"),Color("#857dc2")]
const TIP := [Color("#f4d57a"),Color("#e19ace"),Color("#a4e2bc"),Color("#ca889b"),Color("#f7bd65"),Color("#b9c4fb")]
const HEIGHTS := [Vector2(11,20),Vector2(6,13),Vector2(6.5,14),Vector2(13,23),Vector2(5,11),Vector2(8,18)]
const WIDTH_RATIO := [Vector2(.50,.80),Vector2(.56,.81),Vector2(.31,.57),Vector2(.56,.91),Vector2(.55,.90),Vector2(.41,.69)]

var trunks: Array[PackedVector3Array] = []

func canopy(kind: int, material: Material) -> Mesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var proxy := SurfaceTool.new()
	proxy.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := Vector3(0,0.52,0)
	match kind:
		0: # Wide branching silhouette with hanging combs and a clear stem.
			_trunk(mesh,proxy,Vector3(0.03,0.31,0.02),Vector3(-0.10,0.68,0),0.095,kind)
			for i in 5:
				var d := _radial(i,5,0.14)
				var socket := Vector3(-.095,0.63+float(i%2)*.06,0)
				var crown := socket+d*(.31+.06*(i%2))+Vector3.UP*(.18+float(i%3)*.044)
				_tube(mesh,socket,crown,.040,.017,BARK[kind],STEM[kind],5)
				_frond(mesh,crown-d*.12,crown+d*.27+Vector3.DOWN*.04,d.cross(Vector3.UP),.16,LEAF[kind],TIP[kind],true)
				for j in 3:
					var p := crown+d*(.02+j*.075)
					_frond(mesh,p,p+d*.08+Vector3.DOWN*(.135-.022*j),d.cross(Vector3.UP),.035,LEAF[kind],TIP[kind])
		1: # Standing fan of pleated petals, not a mushroom cap.
			_trunk(mesh,proxy,Vector3(0.07,0.24,0.02),Vector3(0.07,0.49,-0.02),0.10,kind)
			for i in 7:
				var d := _radial(i,7,0.52)
				var pivot := Vector3(.06,.37,-.02)
				var bend := pivot+d*(.24+.035*(i%3))+Vector3.UP*(.29+float(i%3)*.071)
				var out := bend+d*.20+Vector3.UP*(.12-float(i%2)*.09)
				_frond(mesh,pivot,bend,d.cross(Vector3.UP),.145,STEM[kind],TIP[kind],true)
				_frond(mesh,bend,out,d.cross(Vector3.UP),.12,LEAF[kind],TIP[kind],true)
		2: # Saltwater filter towers with branching cupped fins.
			_trunk(mesh,proxy,Vector3(-.04,.34,.04),Vector3(.01,.73,.03),.13,kind)
			for i in 5:
				var d := _radial(i,5,.08)
				var a := d*.075+Vector3.UP*(.08+float(i%2)*.08)
				var top := d*(.37+.03*(i%3))+Vector3.UP*(.61+float(i%3)*.12)
				_tube(mesh,a,top,.10,.041,BARK[kind],STEM[kind],6)
				_bell(mesh,top,top+Vector3.UP*.11+d*.08,.095,.20,kind)
			_bell(mesh,Vector3(.01,.72,.03),Vector3(.04,.97,.06),.13,.32,kind)
		3: # Ribbonwoods: layered banners on curved branchlets, with an open trunk.
			_trunk(mesh,proxy,Vector3(-.02,.35,.03),Vector3(.08,.82,.03),.075,kind)
			for i in 6:
				var d := _radial(i,6,.37+float(i%3)*.06)
				var lean := d.cross(Vector3.UP)
				var joint := trunk+Vector3.UP*(.03+float(i%3)*.105)
				var bend := joint+d*.22+Vector3.UP*(.14+float(i%3)*.033)
				var tip := bend+d*(.22+.045*float(i%2))+lean*.078+Vector3.UP*.055
				_tube(mesh,joint,bend,.036,.023,BARK[kind],STEM[kind],6)
				_tube(mesh,bend,tip,.024,.009,STEM[kind],LEAF[kind],5)
				_sail(mesh,bend-d*.02,tip+d*.13+Vector3.DOWN*.19,lean,.145,i,kind)
				var twig := bend+d*.095-lean*.12
				_tube(mesh,bend,twig,.016,.008,STEM[kind],STEM[kind],4)
				_sail(mesh,twig,twig+d*.15-lean*.085+Vector3.DOWN*.23,lean,.092,i+1,kind)

		4: # Heat-twisted wax blades and narrow brass seed spires.
			_trunk(mesh,proxy,Vector3(0,.27,0),Vector3(.04,.53,0),.090,kind)
			for i in 7:
				var d := _radial(i,7,.21)
				var bend := d*.22+Vector3.UP*(.53+float(i%3)*.07)
				_frond(mesh,d*.04+Vector3.UP*.04,bend,d.cross(Vector3.UP),.10,BARK[kind],LEAF[kind],true)
				_frond(mesh,bend,d*(.48+.035*(i%3))+Vector3.UP*(.45+float(i%3)*.08),d.cross(Vector3.UP),.073,STEM[kind],TIP[kind])
			for j in 3:
				var d := _radial(j,3,0.3)
				var end := d*.105+Vector3.UP*(.74+float(j)*.09)
				_tube(mesh,d*.04+Vector3.UP*.19,end,.021,.010,STEM[kind],TIP[kind],5)
				_tube(mesh,end-Vector3.UP*.045,end+Vector3.UP*.08,.045,.013,LEAF[kind],TIP[kind],5)
		5: # Spindle stalks with bowed branches carrying three tiers of pods.
			_trunk(mesh,proxy,Vector3(.08,.30,.04),Vector3(-.07,.77,.03),.078,kind)
			for i in 5:
				var d := _radial(i,5,.27)
				var joint := Vector3(.00,.36+float(i%3)*.12,.025)
				var elbow := joint+d*.23+Vector3.UP*.22
				var tip := elbow+d*.16-Vector3.UP*.025
				_tube(mesh,joint,elbow,.035,.018,BARK[kind],STEM[kind],5)
				_tube(mesh,elbow,tip,.018,.012,STEM[kind],TIP[kind],5)
				_pod(mesh,tip,.105+float(i%2)*.025,.15,kind)
			_pod(mesh,Vector3(-.07,.92,.03),.13,.18,kind)
	var fixture := proxy.commit()
	trunks.append(fixture.get_faces())
	return _finish(mesh,material)

func understory(kind: int, material: Material) -> Mesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in (8 if kind==0 or kind==2 else 7):
		var d := _radial(i,8 if kind==0 or kind==2 else 7,float(kind)*.31)
		var side := d.cross(Vector3.UP)
		var root := d*(.044+.012*float(i%3))
		var h := .48 + float((i*3+kind)%7)*.071
		var fan := float([.40,.31,.24,.40,.47,.22][kind])
		var top := root+d*fan+Vector3.UP*h
		match kind:
			0:
				_frond(mesh,root,top,side,.059,STEM[kind],TIP[kind],true)
			1:
				_frond(mesh,root,top,side,.118,BARK[kind],LEAF[kind],true)
				_frond(mesh,top-d*.09-Vector3.UP*.19,top+Vector3.UP*.12,side,.055,LEAF[kind],TIP[kind])
			2:
				_tube(mesh,root,top,.026,.019,STEM[kind],LEAF[kind],5)
				_frond(mesh,root.lerp(top,.63),top+d*.22,side,.043,LEAF[kind],TIP[kind])
				if i%2==0:
					_pod(mesh,top,.040,.098,kind)
			3:
				_frond(mesh,root,top+Vector3.UP*.13,side,.115,STEM[kind],TIP[kind],true)
				_frond(mesh,top+Vector3.UP*.13,top+d*.20-Vector3.UP*.16,side,.091,LEAF[kind],TIP[kind])
			4:
				_frond(mesh,root,top,side,.14,BARK[kind],TIP[kind],true)
			5:
				_tube(mesh,root,top,.019,.012,BARK[kind],LEAF[kind],5)
				if i%2==0:
					_pod(mesh,top+d*.016-Vector3.UP*.025,.083,.099,kind)
	return _finish(mesh,material)

func _finish(surface: SurfaceTool, material: Material) -> Mesh:
	surface.generate_normals()
	var m := surface.commit()
	m.surface_set_material(0,material)
	return m

func _radial(i: int,count: int,yaw: float) -> Vector3:
	var a := TAU*float(i)/float(count)+yaw
	return Vector3(cos(a),0,sin(a))

func _trunk(mesh: SurfaceTool, proxy: SurfaceTool, middle: Vector3, end: Vector3, radius: float, kind: int) -> void:
	# A flared root starts below the soil and narrows into the stalk. Each
	# ring is shared by its two runs, and both ends are closed for close-ups.
	const SIDES := 12
	var rings: Array[PackedVector3Array] = []
	var centers := [Vector3(0,-.072,0),Vector3(0,.075,0),middle,end]
	var widths := [radius*1.46,radius,radius*.79,radius*.39]
	var alignment := [Vector3.UP,middle.normalized(),end.normalized(),(end-middle).normalized()]
	for j in centers.size():
		var frame := Basis(Quaternion(Vector3.UP,alignment[j]))
		var ring := PackedVector3Array()
		for i in SIDES:
			var flare := 1.0+.14*sin(float(i)*TAU/3.0) * (1.0 if j==0 else .19)
			ring.append((centers[j] as Vector3)+frame*_radial(i,SIDES,0.0)*float(widths[j])*flare)
		rings.append(ring)
	for surface: SurfaceTool in [mesh,proxy]:
		for j in rings.size()-1:
			for i in SIDES:
				var n := (i+1)%SIDES
				var low: Color = BARK[kind].lerp(STEM[kind],.17+.09*sin(float(i)*.73)+float(j)*.13)
				var high: Color = BARK[kind].lerp(STEM[kind],.30+.08*sin(float(i)*.97)+float(j)*.11)
				_triangle(surface,rings[j][i],rings[j][n],rings[j+1][i],low,low,high)
				_triangle(surface,rings[j][n],rings[j+1][n],rings[j+1][i],low,high,high)
		var top := rings.size()-1
		for i in SIDES:
			var n := (i+1)%SIDES
			_triangle(surface,centers[0],rings[0][n],rings[0][i],BARK[kind],BARK[kind],BARK[kind])
			_triangle(surface,centers[top],rings[top][i],rings[top][n],STEM[kind],STEM[kind],STEM[kind])

func _sail(s: SurfaceTool,a: Vector3,b: Vector3,across: Vector3,width: float,roll: int,kind: int) -> void:
	var rows: Array[PackedVector3Array] = []
	var spread := [0.10,.76,1.0,.82,.29,0.022]
	for j in spread.size():
		var f := float(j)/float(spread.size()-1)
		var anchor := a.lerp(b,f)+Vector3.UP*sin(f*PI)*width*.42
		var span: float = spread[j]*width
		var flare := across.rotated((b-a).normalized(),.35*sin(f*PI*.91+float(roll)*.8))
		var left := anchor+flare*span
		var right := anchor-flare*span*.89
		rows.append(PackedVector3Array([left,anchor+Vector3.UP*(span*.19),right]))
	for i in rows.size()-1:
		var f := float(i)/float(rows.size()-2)
		var contour: Color = LEAF[kind].lerp(TIP[kind],.23+f*.23+float(roll%3)*.09)
		var rib: Color = LEAF[kind].darkened(.20-f*.08)
		for j in 2:
			var a1 := rows[i][j]
			var a2 := rows[i][j+1]
			var b1 := rows[i+1][j]
			var b2 := rows[i+1][j+1]
			var tone1 := rib if j==1 else contour
			var tone2 := contour if j==1 else rib
			_triangle(s,a1,a2,b1,tone1,tone2,tone1)
			_triangle(s,a2,b2,b1,tone2,tone2,tone1)

func _triangle(s: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,ta: Color,tb: Color,tc: Color) -> void:
	s.set_color(ta)
	s.add_vertex(a)
	s.set_color(tb)
	s.add_vertex(b)
	s.set_color(tc)
	s.add_vertex(c)

func _tube(s: SurfaceTool,a: Vector3,b: Vector3,from_width: float,to_width: float,lo: Color,hi: Color,sides: int) -> void:
	var m := Basis(Quaternion(Vector3.UP,(b-a).normalized()))
	for i in sides:
		var e := m*_radial(i,sides,0)
		var f := m*_radial(i+1,sides,0)
		var a1 := a+e*from_width
		var a2 := a+f*from_width
		var b1 := b+e*to_width
		var b2 := b+f*to_width
		_triangle(s,a1,a2,b1,lo,lo,hi)
		_triangle(s,a2,b2,b1,lo,hi,hi)

func _frond(s: SurfaceTool,a: Vector3,b: Vector3,across: Vector3,width: float,lo: Color,hi: Color,pleated := false) -> void:
	var mid := a.lerp(b,.48)
	var ridge := mid+Vector3.UP*(width*(.43 if pleated else .19))
	var left := mid+across*width
	var right := mid-across*width
	_triangle(s,a,left,ridge,lo,hi,lo)
	_triangle(s,a,ridge,right,lo,lo,hi)
	_triangle(s,left,b,ridge,hi,hi,lo)
	_triangle(s,ridge,b,right,lo,hi,hi)

func _bell(s: SurfaceTool,a: Vector3,b: Vector3,small: float,big: float,kind: int) -> void:
	var ring := b-Vector3.UP*.025
	_tube(s,a,ring,small,big*.89,STEM[kind],LEAF[kind],8)
	_tube(s,ring,b,big*.89,big,TIP[kind],TIP[kind],8)
	_tube(s,b,a+Vector3.UP*.045,big,small*.72,TIP[kind],BARK[kind],8)

func _pod(s: SurfaceTool,at: Vector3,radius: float,height: float,kind: int) -> void:
	_tube(s,at-Vector3.UP*height*.55,at,radius*.20,radius,BARK[kind],LEAF[kind],6)
	_tube(s,at,at+Vector3.UP*height*.45,radius,radius*.26,LEAF[kind],TIP[kind],6)
