extends RefCounted
## A bounded streamable layer of small blades on real turf beds.
const SHADER := preload("res://shaders/wilderness_short_grass.gdshader")
const CAP := 320
const FACES_PER_PATCH := 54
const BLADE_HEIGHTS := [Vector2(.15,.31),Vector2(.17,.31),Vector2(.23,.40),
	Vector2(.14,.27),Vector2(.10,.25),Vector2(.16,.32)]
const BLADE_WIDTHS := [Vector2(.012,.020),Vector2(.016,.026),Vector2(.011,.020),
	Vector2(.015,.025),Vector2(.013,.021),Vector2(.012,.019)]
static var _material: ShaderMaterial

static func material() -> ShaderMaterial:
	if _material==null:
		_material=ShaderMaterial.new()
		_material.shader=SHADER
	return _material

static func make(world: Node3D,holder: Node3D,key:Vector2i,p:Vector2,extent:Vector2,
		grid:PackedFloat32Array,exclusion:Rect2,hub:Vector2) -> MeshInstance3D:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed=437193+key.x*92813+key.y*59399
	var placements := 0
	var anchors := PackedVector3Array()
	var step := extent/float(world.SUBDIVISIONS)
	var endpoint := p+extent
	# Reject non-turf candidates before generating faces. Real blades
	# cluster inside surviving beds, rather than a uniform dots grid.
	for i in CAP*3:
		if placements>=CAP:
			break
		var q := p+Vector2(rng.randf_range(.035,.965),rng.randf_range(.035,.965))*extent
		if q.distance_squared_to(hub)<285.0*285.0 or exclusion.has_point(q) or not world.map_bounds().has_point(q):
			continue
		var planar: Vector3=world._world(q)
		if _grass_score(Vector2(planar.x,planar.z),0.0)<.536:
			continue
		if not world._growth_clearance_in_cell(q,17.80,key):
			continue
		var h: float=world._cover_height(q,p,endpoint,step,grid)
		if h<world.WATER_LEVEL+1.4 or h>306.0:
			continue
		var dx: float=world._cover_height(q+Vector2(.66,0.),p,endpoint,step,grid)-h
		var dz: float=world._cover_height(q+Vector2(0.,-.66),p,endpoint,step,grid)-h
		if maxf(absf(dx),absf(dz))>.30:
			continue
		var n := Vector3(-dx,.66,-dz).normalized()
		var steep := smoothstep(.12,.49,1.0-absf(n.y))
		if _turf_coverage(Vector2(planar.x,planar.z),h,steep)<.78:
			continue
		var turn := rng.randf()*TAU
		for j in mini(3,CAP-placements):
			var ray := turn+j*2.39
			var site := q+Vector2(cos(ray),sin(ray))*(0.0 if j==0 else rng.randf_range(.35,1.13))
			if not Rect2(p,extent).has_point(site):
				continue
			var sample_h: float=world._cover_height(site,p,endpoint,step,grid)
			if absf(sample_h-h)>.42:
				continue
			var local := site-p
			var center := Vector3(local.x,sample_h-.020,-local.y)
			_cluster(s,center,n,int(world.biome_at(site)),rng)
			anchors.append(world._world(site,sample_h))
			placements+=1
	if placements==0:
		return null
	var patch := MeshInstance3D.new()
	patch.name=&"WildernessShortGrass"
	patch.mesh=s.commit()
	patch.material_override=material()
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.extra_cull_margin=.18
	patch.visibility_range_end=122.0
	patch.visibility_range_end_margin=14.0
	patch.set_meta(&"short_grass_patches",placements)
	patch.set_meta(&"short_grass_anchors",anchors)
	holder.add_child(patch)
	return patch

static func _cluster(s:SurfaceTool,anchor:Vector3,n:Vector3,kind:int,rng:RandomNumberGenerator) -> void:
	# Folded blades make a real tuft rather than four single panels.
	# Tall inner growth and low dry outer leaves don't share a silhouette.
	var roll := rng.randf()*TAU
	for i in 6:
		var angle := roll+float(i)*TAU*.38196+rng.randf_range(-.16,.16)
		if kind==1: # iris sedge opens as a narrow fan
			angle=roll+float(i%2)*PI+rng.randf_range(-.27,.27)
		var spring:float=[1.03,.82,.59,1.38,1.29,.97][kind]
		var leaf_shape:float=[1.0,1.12,.76,1.31,.83,.99][kind]
		var d := Vector3(cos(angle),0.,sin(angle))
		var side := Vector3(-d.z,0.,d.x)
		var outer: bool=i>=3
		var a := anchor+d*rng.randf_range(.024,.132 if outer else .075)
		var t := rng.randf_range(BLADE_HEIGHTS[kind].x,BLADE_HEIGHTS[kind].y)*(0.76 if outer else 1.30)
		var w := rng.randf_range(BLADE_WIDTHS[kind].x,BLADE_WIDTHS[kind].y)*(1.07 if outer else 1.25)*leaf_shape
		var fold := a+d*(.13 if outer else .057)*spring+n*t*.60
		var tip := a+d*rng.randf_range(.19,.29 if outer else .22)*spring+n*t+side*rng.randf_range(-.037,.035)
		var left:=fold+side*w*.73
		var right:=fold-side*w*.67
		var crease:=fold+d*w*.69
		var vitality:=rng.randf_range(.35,.67) if outer else rng.randf_range(.73,1.0)
		var ink:=Color(vitality,vitality,vitality)
		_v(s,a+side*w,anchor,n,ink*.67,0.0)
		_v(s,a,anchor,n,ink*.53,0.0)
		_v(s,left,anchor,n,ink*.83,.57)
		_v(s,a,anchor,n,ink*.53,0.0)
		_v(s,a-side*w,anchor,n,ink*.67,0.0)
		_v(s,right,anchor,n,ink*.91,.57)
		_v(s,left,anchor,n,ink*.83,.57)
		_v(s,a,anchor,n,ink*.53,0.0)
		_v(s,crease,anchor,n,ink,.61)
		_v(s,a,anchor,n,ink*.53,0.0)
		_v(s,right,anchor,n,ink*.91,.57)
		_v(s,crease,anchor,n,ink,.61)
		_v(s,left,anchor,n,ink*.83,.57)
		_v(s,right,anchor,n,ink*.91,.57)
		_v(s,tip,anchor,n,ink,1.0)
	# Short overlapping skirts fill the spaces between the six hero
	# blades. Their seed is derived locally: existing roots do not move
	# just because the full-quality tuft gained extra leaves.
	for i in 8:
		var twist:=roll*6.49+float(i)*9.73
		var texture_roll:=.50+.50*sin(twist*2.1)
		var theta:=roll+float(i)*2.399963+sin(twist)*.29
		var tangent:=Vector3(cos(theta),0.,sin(theta))
		tangent=(tangent-n*n.dot(tangent)).normalized()
		var side:=n.cross(tangent).normalized()
		var spread:float=[.53,.42,.34,.66,.51,.48][kind]
		var reach:=.09+spread*(.25+.75*texture_roll)
		var foot:=anchor+tangent*reach
		var t:float=BLADE_HEIGHTS[kind].x*(.68+.88*texture_roll)
		var w:float=BLADE_WIDTHS[kind].x*(.86+.96*texture_roll)
		var bend:float=[.16,.10,.064,.24,.20,.15][kind]
		var mid:Vector3=foot+tangent*bend*.42+n*t*.60
		var end:Vector3=foot+tangent*bend+n*t+side*.019*sin(twist)
		var vigor:=.34+.53*texture_roll
		var ink:=Color(vigor,vigor,vigor)
		_v(s,foot-side*w,anchor,n,ink*.54,0.0)
		_v(s,foot+side*w,anchor,n,ink*.62,0.0)
		_v(s,mid+side*w*.64,anchor,n,ink,.58)
		_v(s,foot-side*w,anchor,n,ink*.54,0.0)
		_v(s,mid+side*w*.64,anchor,n,ink,.58)
		_v(s,mid-side*w*.64,anchor,n,ink*.87,.58)
		_v(s,mid-side*w*.64,anchor,n,ink*.87,.58)
		_v(s,mid+side*w*.64,anchor,n,ink,.58)
		_v(s,end,anchor,n,ink,1.0)

static func _v(s:SurfaceTool,v:Vector3,a:Vector3,n:Vector3,c:Color,u:float) -> void:
	s.set_uv(Vector2(v.y-a.y,u))
	s.set_uv2(Vector2(a.x,a.z))
	s.set_normal(n)
	s.set_color(c)
	s.add_vertex(v)

static func _hash(p: Vector2) -> float:
	var a := Vector2(fposmod(p.x*.1031,1.0),fposmod(p.y*.11369,1.0))
	var dot_mix := a.dot(Vector2(a.y,a.x)+Vector2.ONE*19.19)
	a+=Vector2.ONE*dot_mix
	return fposmod((a.x+a.y)*a.x,1.0)

static func _field(p: Vector2) -> float:
	var i := p.floor()
	var f := p-i
	var u := f*f*f*(f*(f*6.0-Vector2.ONE*15.0)+Vector2.ONE*10.0)
	return lerpf(lerpf(_hash(i),_hash(i+Vector2.RIGHT),u.x),
		lerpf(_hash(i+Vector2.DOWN),_hash(i+Vector2.ONE),u.x),u.y)

static func _grass_terms(at:Vector2) -> Vector4:
	var p := Vector2(at.x*.922-at.y*.387,at.x*.387+at.y*.922)
	var deposit := _field(p*.0107+Vector2(7.7,22.3))
	var bowls := _field(p*.038+Vector2(-11.5,31.2)+Vector2.ONE*deposit*.93)
	var mill := _field(p*.113+Vector2(57.2,-30.4))
	var patch := _field(p*.048+Vector2(-5.2,18.4)+Vector2.ONE*mill*.37)
	var edge := _field(p*.51+Vector2(-1.9,5.1))-.5
	return Vector4(deposit,bowls,patch,edge)

static func _grass_score(at:Vector2,steep:float) -> float:
	# Fast conservative filter before sampling the live terrain height.
	var terms:=_grass_terms(at)
	return terms.z*.64+terms.y*.27+terms.x*.12-steep*.29+terms.w*.064

static func _turf_coverage(at:Vector2,altitude:float,steep:float) -> float:
	# The same grass, sand, and bedrock weights as the blade shader.
	# Do not spend a geometry slot on a dune or exposed bedrock.
	var terms:=_grass_terms(at)
	var p:=Vector2(at.x*.922-at.y*.387,at.x*.387+at.y*.922)
	var score:=terms.z*.64+terms.y*.27+terms.x*.12-steep*.29+terms.w*.064
	var grass:=smoothstep(.473,.596,score)*(1.0-steep*.93)
	if grass<.75: return grass
	var rock:=smoothstep(.23,.75,steep*.73+_field(p*.064+Vector2(8.1,-3.7))*.30)
	var drift:=_field(p*Vector2(.038,.061)+Vector2(-15.4,3.9)+Vector2.ONE*terms.x*.63)
	var hollow:=1.0-smoothstep(44.,145.,altitude)
	var sand:=smoothstep(.537,.693,drift*.70+terms.x*.20+(1.0-terms.y)*.13-steep*.27)*hollow*(1.0-rock)
	return grass*(1.0-rock-sand)
