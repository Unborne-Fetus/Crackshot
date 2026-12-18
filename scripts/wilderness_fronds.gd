extends RefCounted
## Near-only fern banks, branching from existing vegetation clusters.
## Leaflets use actual bent geometry and a stable, terrain-following base.
const SHADER := preload("res://shaders/wilderness_fronds.gdshader")
const LOW := [Color("#414b3d"),Color("#554857"),Color("#304f51"),
	Color("#513e3d"),Color("#554737"),Color("#43495d")]
const HIGH := [Color("#a3a267"),Color("#9d90ad"),Color("#8cb9a1"),
	Color("#ad8268"),Color("#c09960"),Color("#a0b1bb")]
const TRIANGLES_PER_PATCH := 180
const INCLINATION := [.84,.98,1.13,.77,.69,1.14]
const ARCH := [.95,.66,.70,1.16,1.19,.72]
static var _material: ShaderMaterial

static func material() -> ShaderMaterial:
	if _material==null:
		_material=ShaderMaterial.new()
		_material.shader=SHADER
	return _material

static func make(entries: Array[Dictionary],rng: RandomNumberGenerator) -> ArrayMesh:
	if entries.is_empty():
		return null
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e in entries:
		var bush: bool=bool(e.get("brush",false))
		var form: int=e.kind
		var base: Vector3=e.at
		var scale: float=e.scale
		var axis: Vector3=e.up
		var yaw := rng.randf_range(-PI,PI)
		if bush and int(e.get("variant",0))==1:
			_cushion(s,base,axis,form,scale,yaw,rng)
			continue
		var arm_count := 5 if bush and form in [1,3,4] else (4 if bush else 3)
		for arm in arm_count:
			var a := yaw+TAU*float(arm)/float(arm_count)+rng.randf_range(-.31,.24)
			var forward := Vector3(cos(a),0.,sin(a))
			var across := Vector3(-forward.z,0,forward.x)
			var tall := scale*float(INCLINATION[form])*(.60+.12*arm)*rng.randf_range(.82,1.11)*(1.0 if not bush else .69)
			var reach := scale*float(ARCH[form])*rng.randf_range(.48,.84)*(1.0 if not bush else 1.42)
			var joint := base+forward*.055
			var next := joint
			for j in 5:
				var t := float(j+1)/5.0
				var root := joint+forward*(reach*t*t)+axis*(tall*sin(t*2.01))
				var fresh: Color=(LOW[form] as Color).lerp(HIGH[form],.47+.48*t).srgb_to_linear()
				var stem_r := (.019-.013*t)*scale
				_leaf(s,next,root,across,stem_r,.011*scale,(LOW[form] as Color).srgb_to_linear(),fresh,t*.71)
				next=root
				for side in [-1.0,1.0]:
					var carry := scale*(.34-.172*t)*(1.0+.17*sin(j*7.0+arm+side))*(.77 if form in [2,5] else 1.0)
					var tip := root+across*float(side)*carry+forward*carry*.57+axis*carry*(.43-t*.18)
					_leaf(s,root,tip,(tip-root).cross(axis).normalized(),carry*(.35 if form in [0,1,3] else .28),
						carry*.27,(LOW[form] as Color).srgb_to_linear(),fresh,t)
	s.generate_normals()
	return s.commit()

# Dense cushion shrubs sit under the airy fern banks, with rooted
# forked stems and overlapping curled leaves rather than a copied fern.
static func _cushion(s:SurfaceTool,root:Vector3,up:Vector3,form:int,scale:float,yaw:float,rng:RandomNumberGenerator) -> void:
	# Warm savanna fans, iris blades, brine reedbeds, woodland mats,
	# desert rosettes, and highland cushion scrub have separate architecture.
	var branch_color: Color=(LOW[form] as Color).lerp(Color("#554637"),.24).srgb_to_linear()
	var leaf_color: Color=(HIGH[form] as Color).lerp(Color("#748268"),.18).srgb_to_linear()
	var crowns: int=[7,6,11,8,10,9][form]
	var heights: float=[.74,1.12,1.47,.61,.34,.25][form]
	var spread: float=[.52,.31,.24,.64,.78,.37][form]
	var leaf_width: float=[.40,.32,.19,.51,.39,.56][form]
	var tiers: int=[3,3,2,4,2,3][form]
	for j in crowns:
		var angle:=yaw+float(j)*TAU/float(crowns)+rng.randf_range(-.17,.18)
		# Iris fans grow in two opposing planes instead of a round puff.
		if form==1:
			angle=yaw+float(j%2)*PI+rng.randf_range(-.33,.33)
		var along:=Vector3(cos(angle),0.,sin(angle))
		var side:=Vector3(-along.z,0.,along.x)
		var foot:=root+along*scale*(.06 if form==2 else .024)
		var stagger:=rng.randf_range(.64,1.17)
		var height:=scale*heights*stagger
		var reach:=scale*spread*rng.randf_range(.65,1.14)
		var elbow:=foot+along*reach*(.59 if form==4 else .27)+up*height*.46
		var neck:=foot+along*reach+up*height+side*sin(angle*2.1)*.052
		_leaf(s,foot,elbow,side,.016*scale,.014*scale,branch_color,branch_color,.34)
		_leaf(s,elbow,neck,side,.012*scale,.013*scale,branch_color,leaf_color.darkened(.27),.55)
		for tier in tiers:
			var progress:=float(tier)/float(tiers)
			var at:=elbow.lerp(neck,.13+.70*progress)
			for sign_side:float in [-1.0,1.0]:
				var length:float=scale*[.29,.40,.31,.31,.36,.16][form]*rng.randf_range(.82,1.15)*(1.-.25*progress)
				var rise:float=[.23,.94,.75,.09,.28,.30][form]
				var head:=at+along*length*.74+side*sign_side*length*(.28 if form==1 else .72)+up*rise*length
				var breadth:=length*leaf_width
				var fresh:=leaf_color.lerp(Color("#b9b182").srgb_to_linear(),rng.randf_range(.0,.33))
				_leaf(s,at,head,(head-at).cross(up).normalized(),breadth,length*.23,branch_color,fresh,.69+.19*progress)
		# Reed seedheads and separate amber fans read at a distance; the
		# desert form ends in a pointed leaf instead of the same flower.
		var tip_lift:float=[.20,.37,.23,.10,.19,.060][form]
		var tip:=neck+along*scale*(.30 if form==4 else .14)+up*scale*tip_lift
		var crest:float=[.10,.076,.047,.067,.12,.058][form]
		_leaf(s,neck,tip,side,scale*crest,scale*.061,branch_color,leaf_color.lightened(.14),.84)

static func _leaf(s:SurfaceTool,root:Vector3,end:Vector3,side:Vector3,width:float,bow:float,
		pigment:Color,fresh:Color,growth:float) -> void:
	var at := root.lerp(end,.57)
	var mid := at+Vector3.UP*bow
	var left := at+side*width
	var right := at-side*width*.82
	var low := pigment.lerp(fresh,.32)
	var edge := fresh.darkened(.14)
	_v(s,root,low,.5,0.,growth*.55); _v(s,left,edge,0.,.56,growth); _v(s,mid,fresh,.5,.56,growth)
	_v(s,root,low,.5,0.,growth*.55); _v(s,mid,fresh,.5,.56,growth); _v(s,right,edge,1.,.56,growth)
	_v(s,left,edge,0.,.56,growth); _v(s,end,fresh,.5,1.,growth); _v(s,mid,fresh,.5,.56,growth)
	_v(s,mid,fresh,.5,.56,growth); _v(s,end,fresh,.5,1.,growth); _v(s,right,edge,1.,.56,growth)

static func _v(s:SurfaceTool,at:Vector3,c:Color,u:float,v:float,flex:float) -> void:
	s.set_uv(Vector2(-3.-u,v))
	s.set_color(Color(c.r,c.g,c.b,1.0-flex))
	s.add_vertex(at)
