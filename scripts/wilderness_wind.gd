extends RefCounted
## Deterministically selected visual wind pockets. Geometry never drives
## gameplay. Motion uses the same pause-aware clock as the living plants.
const Tumble := preload("res://shaders/wilderness_tumbleweed.gdshader")
const Shear := preload("res://shaders/wilderness_wind_sand.gdshader")
const FallingLeaf := preload("res://shaders/wilderness_drifting_leaf.gdshader")
const Turf := preload("res://scripts/wilderness_short_grass.gd")
const DRIFT := Vector2(.813,-.582)
const WEED_CAP := 2
const SAND_CAP := 6
static var _weed_mesh: Mesh
static var _sand_mesh: Mesh
static var _leaf_mesh: Mesh

static func populate(world: Node3D, holder: Node3D, key:Vector2i,p:Vector2,
		extent:Vector2,grid:PackedFloat32Array,exclusion:Rect2,canopy:Array[Vector2]) -> void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=7487+key.x*117281+key.y*52931
	var patches: Array[Vector2]=[]
	var sand_marks: Array[Vector2]=[]
	var weed_marks: Array[Vector2]=[]
	var weed_paths: Array[PackedVector2Array]=[]
	var rock_sites: Array=holder.get_meta(&"wilderness_scree_sites",[])
	var weeds: Array[Transform3D]=[]
	var weed_data: Array[Color]=[]
	var sand: Array[Transform3D]=[]
	var sand_data: Array[Color]=[]
	var step:=extent/float(world.SUBDIVISIONS)
	var end:=p+extent
	for j in 92:
		if weeds.size()>=WEED_CAP and sand.size()>=SAND_CAP:
			break
		var q:=p+extent*Vector2(rng.randf_range(.112,.81),rng.randf_range(.15,.83))
		if exclusion.has_point(q) or not world.map_bounds().has_point(q): continue
		var h:float=world._cover_height(q,p,end,step,grid)
		if h<world.WATER_LEVEL+1.9 or h>150.0:
			continue
		var hx:float=world._cover_height(q+Vector2(.86,0),p,end,step,grid)-h
		var hy:float=world._cover_height(q+Vector2(0,.86),p,end,step,grid)-h
		var incline:=1.0-Vector3(-hx,.86,hy).normalized().y
		if incline>.27: continue
		var soil_pos:Vector3=world._world(q,h)
		var sand_score:=_sand_score(Vector2(soil_pos.x,soil_pos.z),incline)
		var seed:=rng.randf_range(.012,.988)
		var can_weed:=weeds.size()<WEED_CAP and sand_score<.65
		var dusty:=sand.size()<SAND_CAP and sand_score>.64 and h<96.0
		if not can_weed and not dusty: continue
		if not world._growth_clearance_in_cell(q,23.0,key): continue
		var separated:=true
		for old:Vector2 in patches:
			if old.distance_squared_to(q)<44.0:
				separated=false
				break
		if not separated: continue
		var local:=q-p
		if dusty:
			var through:=q+DRIFT*(7.8+3.7*seed)
			if not Rect2(p,extent).has_point(through) or exclusion.has_point(through): continue
			var to_y:float=world._cover_height(through,p,end,step,grid)
			if to_y>h+.47 or to_y<h-2.7: continue
			sand.append(Transform3D(Basis.IDENTITY,
				Vector3(local.x,h+.16,-local.y)))
			sand_data.append(Color(DRIFT.x,-DRIFT.y,to_y-h,seed))
			sand_marks.append(q)
		else:
			var trail:=14.0+6.0*seed
			var through:=q+DRIFT*trail
			if not Rect2(p,extent).has_point(through) or exclusion.has_point(through): continue
			if not world._growth_clearance_in_cell(through,20.0,key): continue
			# The tumbleweed is a visual actor, so its reserved path stays
			# clear of solid trunks and loose rocks without a rigid body.
			var blocks:=false
			for trunk:Vector2 in canopy:
				if _segment_distance(trunk,q,through)<2.18:
					blocks=true
					break
			if blocks: continue
			for rock:Vector2 in rock_sites:
				if _segment_distance(rock,q,through)<1.68:
					blocks=true
					break
			if blocks: continue

			var to_y:float=world._cover_height(through,p,end,step,grid)
			if absf(to_y-h)>2.5: continue
			var fit:=true
			for f in [.25,.5,.75]:
				var actual:float=world._cover_height(q.lerp(through,f),p,end,step,grid)
				if absf(lerpf(h,to_y,f)-actual)>.30 or not world._growth_clearance_in_cell(q.lerp(through,f),19.0,key):
					fit=false
					break
			if not fit: continue
			weeds.append(Transform3D(Basis.IDENTITY,Vector3(local.x,h+.60,-local.y)))
			weed_data.append(Color(DRIFT.x,-DRIFT.y,to_y-h,seed))
			weed_marks.append(q)
			weed_paths.append(PackedVector2Array([q,through]))
		patches.append(q)
	_instanced(holder,&"WildernessWindSand",sand,sand_data,_make_sand(),142.0)
	_instanced(holder,&"WildernessTumbleweeds",weeds,weed_data,_make_weed(),164.0)
	if not sand_marks.is_empty(): holder.set_meta(&"wilderness_sand_wind_sites",sand_marks)
	if not weed_marks.is_empty():
		holder.set_meta(&"wilderness_tumbleweed_sites",weed_marks)
		holder.set_meta(&"wilderness_tumbleweed_paths",weed_paths)

static func _segment_distance(at:Vector2,start:Vector2,end:Vector2) -> float:
	var delta:=end-start
	var t:=clampf((at-start).dot(delta)/maxf(delta.length_squared(),.001),0.,1.)
	return at.distance_to(start+delta*t)

static func sprinkle_leaves(world: Node3D, holder: Node3D,key:Vector2i,p:Vector2,
		extent:Vector2,grid:PackedFloat32Array, sites:Array[Vector2]) -> void:
	if sites.size()<12:
		return
	var rng:=RandomNumberGenerator.new()
	rng.seed=477193+key.x*46439+key.y*14221
	var poses: Array[Transform3D]=[]
	var data: Array[Color]=[]
	var seen: Array[Vector2]=[]
	var step:=extent/float(world.SUBDIVISIONS)
	var end:=p+extent
	for i in 15:
		if poses.size()>=3: break
		var q:=sites[rng.randi_range(0,sites.size()-1)]
		var target:=q+DRIFT*5.2
		if not Rect2(p,extent).has_point(target) or not world._growth_clearance_in_cell(target,13.0,key): continue
		var separated:=true
		for other in seen:
			if other.distance_squared_to(q)<53.0:
				separated=false
				break
		if not separated: continue
		var h:float=world._cover_height(q,p,end,step,grid)
		var dest:float=world._cover_height(target,p,end,step,grid)
		if absf(h-dest)>1.38: continue
		var local:=q-p
		poses.append(Transform3D(Basis.IDENTITY,Vector3(local.x,h+.83,-local.y)))
		data.append(Color(DRIFT.x,-DRIFT.y,dest-h,rng.randf_range(.02,.978)))
		seen.append(q)
	_instanced(holder,&"WildernessDriftingLeaves",poses,data,_make_leaf(),103.0)

static func _make_leaf() -> Mesh:
	if _leaf_mesh!=null: return _leaf_mesh
	var a:=SurfaceTool.new()
	a.begin(Mesh.PRIMITIVE_TRIANGLES)
	var root:=Vector3(-.158,0.0,0.0)
	var ridge:=Vector3(.006,.032,.008)
	var tip:=Vector3(.181,.022,.021)
	var left:=Vector3(.033,-.009,.103)
	var right:=Vector3(-.010,-.008,-.086)
	for point:Vector3 in [root,left,ridge,root,ridge,right,left,tip,ridge,ridge,tip,right]:
		var f:=.39+.61*clampf((point.x+.17)/.36,0.,1.)
		a.set_color(Color(f,f,f,1.))
		a.add_vertex(point)
	a.generate_normals()
	var mesh:=a.commit()
	var mat:=ShaderMaterial.new()
	mat.shader=FallingLeaf
	mesh.surface_set_material(0,mat)
	_leaf_mesh=mesh
	return _leaf_mesh

static func _sand_score(point:Vector2,incline:float) -> float:
	var t:=Vector2(point.x*.922-point.y*.387,point.x*.387+point.y*.922)
	var soil:=Turf._field(t*.0107+Vector2(7.7,22.3))
	var bowls:=Turf._field(t*.038+Vector2(-11.5,31.2)+Vector2.ONE*soil*.93)
	var dr:=Turf._field(t*Vector2(.038,.061)+Vector2(-15.4,3.9)+Vector2.ONE*soil*.63)
	return dr*.70+soil*.20+(1.0-bowls)*.13-smoothstep(.12,.49,incline)*.27

static func _instanced(holder:Node3D,label:StringName,poses:Array[Transform3D],data:Array[Color],
		mesh:Mesh,depth:float) -> void:
	if poses.is_empty(): return
	var m:=MultiMesh.new()
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.use_custom_data=true
	m.mesh=mesh
	m.instance_count=poses.size()
	for i in poses.size():
		m.set_instance_transform(i,poses[i])
		m.set_instance_custom_data(i,data[i])
	var node:=MultiMeshInstance3D.new()
	node.name=label
	node.multimesh=m
	node.extra_cull_margin=25.0
	node.visibility_range_end=depth
	node.visibility_range_end_margin=21.0
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(node)

static func _make_sand() -> Mesh:
	if _sand_mesh!=null: return _sand_mesh
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# One draw contains a low drifting ribbon and a narrower lofted veil.
	# Both share the same fade and world route, but rise at different rates.
	for layer in 2:
		var span:=Vector2(12.4,4.9) if layer==0 else Vector2(9.3,3.6)
		for j in 3:
			for i in 7:
				var uv0:=Vector2(float(i)/7.0,float(j)/3.0)
				var uv1:=Vector2(float(i+1)/7.0,float(j+1)/3.0)
				for uv:Vector2 in [uv0,Vector2(uv1.x,uv0.y),uv1,uv0,uv1,Vector2(uv0.x,uv1.y)]:
					var local:Vector2=(uv-Vector2(.5,.5))*span
					surface.set_uv(uv)
					surface.set_uv2(Vector2(float(layer),0.0))
					surface.add_vertex(Vector3(local.x-(1.2*layer),float(layer)*.18,local.y))
	surface.generate_normals()
	var mesh:=surface.commit()
	var mat:=ShaderMaterial.new()
	mat.shader=Shear
	mesh.surface_set_material(0,mat)
	_sand_mesh=mesh
	return _sand_mesh

static func _make_weed() -> Mesh:
	if _weed_mesh!=null: return _weed_mesh
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng:=RandomNumberGenerator.new()
	rng.seed=319327
	for i in 13:
		var axis:=Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.)).normalized()
		var tangent:=axis.cross(Vector3.UP if absf(axis.y)<.9 else Vector3.RIGHT).normalized()
		var side:=axis.cross(tangent).normalized()
		var roll:=rng.randf()*TAU
		var radius:=rng.randf_range(.45,.67)
		var length:=rng.randf_range(3.8,5.8)
		var prev:=tangent*cos(roll)*radius+side*sin(roll)*radius
		for j in 10:
			var f:float=float(j+1)/10.0
			var phase:=roll+f*length
			var ring:=radius*(1.0+.15*sin(phase*3.12+float(i)))
			var point:Vector3=(tangent*cos(phase)+side*sin(phase))*ring+axis*(sin(f*4.1+float(i))*.26)
			var color:=Color("#705338").lerp(Color("#c1a479"),rng.randf_range(.21,.82)).srgb_to_linear()
			_twig(mesh,prev,point,.024-.013*f,color,f)
			if j%3==1:
				var tip:=point+point.normalized()*(.08+.03*sin(i*4.1))+tangent*.083
				_twig(mesh,point,tip,.013,color.lightened(.08),f)
				if (j+i)%2==0:
					var mid:=point.lerp(tip,.71)
					var fin:=side*.028
					var blade:=point.normalized()*.054+tangent*.024
					_leaf(mesh,mid,mid+blade,fin,color.lightened(.12),f)
			prev=point
	# Short inner branches make the silhouette a dry clump rather than
	# an empty wire sphere. All this geometry is shared by every weed.
	for i in 7:
		var d:=Vector3(cos(i*2.39),.62*sin(i*2.14),sin(i*2.39)).normalized()
		var c:=Color("#a38056").srgb_to_linear()
		var a0:=d*.18
		var a1:=d*.48+Vector3.UP*.045
		var a2:=d*.65+Vector3.UP*(.07*cos(float(i)))
		_twig(mesh,a0,a1,.021,c,.38)
		_twig(mesh,a1,a2,.014,c.lightened(.15),.71)
	mesh.generate_normals()
	var a:=mesh.commit()
	var mat:=ShaderMaterial.new()
	mat.shader=Tumble
	a.surface_set_material(0,mat)
	_weed_mesh=a
	return a

static func _twig(s:SurfaceTool,a:Vector3,b:Vector3,width:float,c:Color,h:float) -> void:
	var along:=(b-a).normalized()
	var normal:=along.cross(Vector3.UP if absf(along.y)<.9 else Vector3.RIGHT).normalized()
	var alt:=along.cross(normal).normalized()
	var col:=Color(c.r,c.g,c.b,h)
	for side:Vector3 in [normal,alt]:
		for v:Vector3 in [a-side*width,a+side*width,b-side*width*.63,
			a+side*width,b+side*width*.63,b-side*width*.63]:
			s.set_color(col)
			s.add_vertex(v)

static func _leaf(s:SurfaceTool,root:Vector3,tip:Vector3,fin:Vector3,c:Color,leaf:float) -> void:
	var bend:=root.lerp(tip,.46)+Vector3.UP*.015
	for p:Vector3 in [root,bend-fin,bend+fin,bend-fin,tip,bend+fin]:
		s.set_color(Color(c.r,c.g,c.b,leaf))
		s.add_vertex(p)
