extends RefCounted
## The stations, room floors, gates and bridges keep
## their existing collision and coordinates. A compact silhouette is built
## from masonry courses, slate roofs, round towers and one dominant spire.
const STONE := 7
const QUOIN := 8
const SLATE := 9
const BASALT := 10
const DARK := 11
const LIGHT := 6
const WARM := 3
const GRIT := preload("res://art/ashfall_basalt.png")

static func materials() -> Array[StandardMaterial3D]:
	var result: Array[StandardMaterial3D] = []
	for tint: Color in [Color("#847e72"),Color("#a49a87"),Color("#35404b"),Color("#514c4a"),Color("#25262b")]:
		var m := StandardMaterial3D.new()
		m.albedo_color = tint
		m.roughness = .92
		m.albedo_texture = GRIT
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE*.11
		result.append(m)
	return result

static func shell(fort: Node3D,at: Vector3,i: int,w: float,d: float,h: float,subgrade: float) -> void:
	var eave := at+Vector3.UP*(h+1.8)
	var crown := i==6
	# Rectangular eaves step around the same seven active buildings.
	# Stone wraps the original shell and its window bands from outdoors.
	_gable(fort,eave,w+1.7,d+.8,6.8 if crown else minf(11.9,w*.29),SLATE,"AbbeyRoof%d"%i)
	for side: float in [-1.,1.]:
		var x := side*(w*.5+.57)
		# The facade is opaque and the interior panes are already solid.
		# Stop a player at the visible stone, not the recessed structure.
		fort._box(at+Vector3(x,h*.5,0),Vector3(.35,h,d-.20),STONE,true)
		for level in maxi(2,int(h/6.2)):
			var y := 4.1+float(level)*6.0
			if y>h-1.0:
				break
			fort._box(at+Vector3(x,y,0),Vector3(.7,.32,d+.16),QUOIN)
		fort._box(at+Vector3(x,h-.47,0),Vector3(.95,.66,d+.24),QUOIN)
		var slots := maxi(3,int(d/9.6))
		for j in slots:
			var z := d*(float(j)+.5)/float(slots)-d*.5
			var recess := at+Vector3(side*(w*.5+.79),h*.50,z)
			_lancet(fort,recess,side,1.55,clampf(h*.35,4.,10.))
			if j%2==0:
				fort._box(at+Vector3(side*(w*.5+.91),h*.27,z+2.3),Vector3(1.25,h*.54,1.08),QUOIN)
				fort._box(at+Vector3(side*(w*.5+1.38),.90,z+2.3),Vector3(1.27,1.8,2.0),STONE)
	for end: float in [-1.,1.]:
		var z := end*(d*.5+1.13)
		var side_panel := (w-8.)*.5
		for side: float in [-1.,1.]:
			# Match the outer stone face and corner, not just the original
			# inner wall. The decorative roofwork stays out of physics.
			fort._box(at+Vector3(side*(4.+side_panel*.5),h*.5,z),Vector3(side_panel,h,.34),STONE,true)
			fort._box(at+Vector3(side*(w*.5-.4),h*.5,z+end*.16),Vector3(1.54,h,1.1),QUOIN,true)
		# Keep the original 8 m aperture. Stone arch traces sit outside
		# the opening and align with the physical causeway and exit.
		var vertex := at+Vector3(0,5.75,z+end*.31)
		for side: float in [-1.,1.]:
			var a := vertex+Vector3(0,2.7,0)
			var b := vertex+Vector3(side*4.25,-.83,0)
			_beam(fort,a,b,.58,.52,QUOIN)
			fort._box(at+Vector3(side*4.48,2.49,z+end*.22),Vector3(.44,4.98,.66),QUOIN,true)
			fort._box(at+Vector3(side*5.16,4.91,z+end*.2),Vector3(1.3,.35,.72),QUOIN)
		fort._box(at+Vector3(0,h-1.15,z),Vector3(w,.55,.7),QUOIN)
	var below := maxf(2.,at.y-subgrade)
	if below>15.:
		# Inclined rock ribs give each upper tier a crag instead of a
		# rectangular floating base. Keep ribs below the traversable floor.
		for side: float in [-1.,1.]:
			var toe := Vector3(at.x+side*w*.66,subgrade-1.5,at.z-d*.21)
			var shoulder := at+Vector3(side*w*.34,-1.7,d*.05)
			_rock(fort,toe,shoulder,w*.25,d*.26,6, "CliffRib%d%s"%[i,"A" if side<0.0 else "B"])
	if i==0 or i==3:
		for side: float in [-1.,1.]:
			var turret_r := maxf(4.9,w*.153)
			_turret(fort,at+Vector3(side*(w*.5+turret_r*.72),0,-d*.41),turret_r,h+3.,i==0)
	if i==4:
		_turret(fort,at+Vector3(-w*.15,h-2.,d*.25),4.7,9.,true)
	if crown:
		_crown(fort,eave,d)

static func arcade(fort: Node3D,from: Vector3,to: Vector3,width: float) -> void:
	var stride := from.distance_to(to)
	if stride<74.:
		return
	var heading := (to-from).normalized()
	var lateral := Vector3.UP.cross(heading).normalized()
	var bays := clampi(int(stride/56.),2,8)
	for bay in bays:
		var a := from.lerp(to,(float(bay)+.12)/float(bays))
		var b := from.lerp(to,(float(bay)+.88)/float(bays))
		var apex := (a+b)*.5
		var plan: Vector2 = fort._world._map(fort.to_global(apex))
		var ground: float = float(fort._world.height_at(plan))-fort.entry.y
		var rise := minf((b-a).length()*.40,maxf(0.,apex.y-ground-4.5))
		if rise<4.0:
			continue
		for side: float in [-1.,1.]:
			var rim := lateral*side*(width*.5-.68)
			var last := a+rim+Vector3.DOWN*(rise+1.2)
			for j in range(1,8):
				var t := float(j)/7.
				var next := a.lerp(b,t)+rim+Vector3.UP*(sin(t*PI)*rise-rise-1.2)
				var axis := (next-last).normalized()
				var up := axis.cross(lateral).normalized()
				fort._box((next+last)*.5,Vector3(1.24,1.35,next.distance_to(last)+.17),
					QUOIN if j==4 else STONE,false,Basis(lateral,up,axis))
				last=next

static func _beam(fort: Node3D,a: Vector3,b: Vector3,w: float,d: float,mat: int) -> void:
	var forward := (b-a).normalized()
	var left := Vector3.BACK.cross(forward).normalized()
	var up := forward.cross(left)
	fort._box((a+b)*.5,Vector3(w,d,a.distance_to(b)+.09),mat,false,Basis(left,up,forward))

static func _lancet(fort: Node3D,at: Vector3,side: float,w: float,h: float) -> void:
	var face := at+Vector3.RIGHT*side*.20
	fort._box(at,Vector3(.18,h*.67,w+1.1),DARK)
	fort._box(face+Vector3.DOWN*.18,Vector3(.11,h*.63,w),LIGHT)
	fort._box(face+Vector3.DOWN*.2,Vector3(.22,h*.71,.11),SLATE)
	for z: float in [-1.,1.]:
		var pier := face+Vector3.BACK*z*(w*.5+.25)
		fort._box(pier,Vector3(.36,h*.70,.32),QUOIN)
		var tip := face+Vector3.UP*(h*.60)
		var shoulder := pier+Vector3.UP*(h*.33)
		var axis := (tip-shoulder).normalized()
		var normal := axis.cross(Vector3.RIGHT)
		var basis := Basis(Vector3.RIGHT,normal,axis)
		fort._box((tip+shoulder)*.5,Vector3(.43,.35,tip.distance_to(shoulder)),QUOIN,false,basis)
	fort._box(face+Vector3.DOWN*(h*.371),Vector3(.73,.28,w+1.25),QUOIN)

static func _turret(fort: Node3D,at: Vector3,r: float,h: float,pointed: bool) -> void:
	_radial(fort,at,r,r*.91,h,12,STONE,"RoundKeep")
	_radial(fort,at+Vector3.UP*(h-.55),r*.99,r*.99,.6,12,QUOIN,"CorbelCourse")
	if pointed:
		_radial(fort,at+Vector3.UP*h,r*1.07,.16,r*1.92,12,SLATE,"SlateCap")
	else:
		for i in 10:
			var theta := float(i)*TAU/10.0
			var on_wall := Vector3(cos(theta),0,sin(theta))*(r*.81)
			fort._box(at+Vector3.UP*(h+.62)+on_wall,Vector3(1.22,1.26,1.3),QUOIN)

static func _crown(fort: Node3D,at: Vector3,d: float) -> void:
	var podium := at+Vector3(0,0,d*.11)
	var base := podium+Vector3.UP*5.
	fort._box(podium+Vector3.UP*2.5,Vector3(23,5,24),STONE)
	fort._box(base+Vector3.UP*7.25,Vector3(13.8,14.5,14.7),STONE)
	for y: float in [1.,8.,14.2]:
		fort._box(base+Vector3.UP*y,Vector3(15.18,.6,15.7),QUOIN)
	for side: float in [-1.,1.]:
		for f: float in [-1.,1.]:
			var at_corner := base+Vector3(side*6.72,1.,f*7.03)
			_radial(fort,at_corner,1.5,1.17,12.8,8,QUOIN,"CornerPinnacle")
			_radial(fort,at_corner+Vector3.UP*12.8,1.25,.06,5.7,8,SLATE,"PinnacleCap")
		_lancet(fort,base+Vector3(side*7.08,7.3,0),side,3.10,7.5)
	_radial(fort,base+Vector3.UP*14.5,7.2,3.7,8.8,8,SLATE,"SpireShoulder")
	_radial(fort,base+Vector3.UP*23.3,3.7,.12,13.6,8,SLATE,"CrownSpire")
	_radial(fort,base+Vector3.UP*36.9,.12,.05,2.0,8,WARM,"CopperFinial")

static func _rock(fort: Node3D,low: Vector3,high: Vector3,wide: float,deep: float,sides: int,name: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sides:
		var a := _ring(low,Vector2(wide,deep),i,sides)
		var b := _ring(low,Vector2(wide,deep),i+1,sides)
		var c := _ring(high,Vector2(wide*.58,deep*.60),i+1,sides)
		var d := _ring(high,Vector2(wide*.58,deep*.60),i,sides)
		_tri(st,a,b,c)
		_tri(st,a,c,d)
	_publish(fort,st,BASALT,name)

static func _radial(fort: Node3D,at: Vector3,bottom: float,top: float,h: float,count: int,mat: int,name: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var end := at+Vector3.UP*h
	for i in count:
		var a := _ring(at,Vector2.ONE*bottom,i,count)
		var b := _ring(at,Vector2.ONE*bottom,i+1,count)
		var c := _ring(end,Vector2.ONE*top,i+1,count)
		var d := _ring(end,Vector2.ONE*top,i,count)
		_tri(st,a,b,c)
		_tri(st,a,c,d)
		_tri(st,d,c,end)
	_publish(fort,st,mat,name)

static func _ring(at: Vector3,radii: Vector2,i: int,count: int) -> Vector3:
	var t := float(i)*TAU/float(count)
	return at+Vector3(cos(t)*radii.x,0.,sin(t)*radii.y)

static func _gable(fort: Node3D,at: Vector3,w: float,d: float,h: float,mat: int,name: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := at+Vector3(-w*.5,0,-d*.5)
	var b := at+Vector3(w*.5,0,-d*.5)
	var c := at+Vector3(w*.5,0,d*.5)
	var e := at+Vector3(-w*.5,0,d*.5)
	var f := at+Vector3(0,h,-d*.5)
	var g := at+Vector3(0,h,d*.5)
	_tri(st,a,b,f)
	_tri(st,e,g,c)
	_tri(st,a,f,e)
	_tri(st,e,f,g)
	_tri(st,b,c,f)
	_tri(st,c,g,f)
	_publish(fort,st,mat,name)

static func _tri(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

static func _publish(fort: Node3D,st: SurfaceTool,mat: int,name: String) -> void:
	st.generate_normals()
	var node := MeshInstance3D.new()
	node.name = name
	node.mesh = st.commit()
	node.material_override = fort._materials[mat]
	fort.add_child(node)
