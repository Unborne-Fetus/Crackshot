extends RefCounted
## Far visual layer. Terrain remains the sole owner of collision and seating.
const Flora := preload("res://scripts/basin_flora.gd")
const STANDARD_RADIUS := 1995.0
const WINDOWS_RADIUS := 3350.0
var radius_squared := STANDARD_RADIUS * STANDARD_RADIUS
var table: FileAccess
var lo := Vector2i.ZERO
var size := Vector2i.ZERO
var offsets := PackedInt32Array()
var counts := PackedInt32Array()
var mesh: Array[ArrayMesh] = []
var material: StandardMaterial3D
var groups: Dictionary = {}
var queue: Array[Vector2i] = []
var packet: Dictionary = {}
var anchor := Vector2.INF
var enabled := true

func _s16(i:int)->int:
	return i if i < 32768 else i-65536

func load_asset(path:String, mode:int)->bool:
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null or file.get_length()<16: return false
	if file.get_32()!=0x314c5343 or file.get_16()!=mode: return false
	lo=Vector2i(_s16(file.get_16()),_s16(file.get_16()))
	size=Vector2i(file.get_16(),file.get_16())
	if file.get_16()!=14 or size.x not in [80,160] or size.y!=size.x: return false
	var n:=size.x*size.y
	var cursor:=16+6*n
	offsets.resize(n)
	counts.resize(n)
	for i in n:
		var off:=file.get_32()
		var count:=file.get_16()
		if off!=cursor or count>48: return false
		cursor=off+14*count
		if cursor>file.get_length(): return false
		offsets[i]=off
		counts[i]=count
	if cursor!=file.get_length(): return false
	table=file
	material=StandardMaterial3D.new()
	material.vertex_color_use_as_albedo=true
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.roughness=.95
	mesh.clear()
	for i in 6: mesh.append(_shape(i))
	return true

func _tri(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,tint:Color)->void:
	s.set_color(tint)
	s.add_vertex(a)
	s.add_vertex(c)
	s.add_vertex(b)

func _shape(i:int)->ArrayMesh:
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shoulder:float=[.70,.60,.81,.68,.56,.75][i]
	var wide:float=[.51,.64,.40,.58,.61,.46][i]
	var top:float=[1.,1.08,1.17,.98,.88,1.07][i]
	var lean:=Vector3(float(i%3-1)*.09,0,float(i%2)*.12)
	# Preserve habitat identity at the horizon. The reduced geometry uses
	# the same plant pigments as the detailed meshes; a little neutral
	# lift keeps the silhouettes readable under haze.
	var bark := Color(.43,.40,.36).lerp(Flora.BARK[i],.67)
	var crown := Color(.94,.97,.92).lerp(Flora.TIP[i],.79)
	var underside := Color(.67,.71,.62).lerp(Flora.LEAF[i],.75)
	for k in 3:
		var alpha:=k*TAU/3.
		var beta:=(k+1)*TAU/3.
		var a:=Vector3(cos(alpha)*.095,0,sin(alpha)*.095)
		var b:=Vector3(cos(beta)*.095,0,sin(beta)*.095)
		var a2:=a*.55+Vector3.UP*shoulder+lean*.45
		var b2:=b*.55+Vector3.UP*shoulder+lean*.45
		_tri(s,a,b,b2,bark)
		_tri(s,a,b2,a2,bark)
	for k in 4:
		var alpha:=k*TAU/4.
		var beta:=(k+1)*TAU/4.
		var a:=Vector3(cos(alpha)*wide,shoulder,sin(alpha)*wide*.79)+lean
		var b:=Vector3(cos(beta)*wide,shoulder,sin(beta)*wide*.79)+lean
		_tri(s,a,b,Vector3.UP*top+lean,crown)
		_tri(s,b,a,Vector3.UP*(shoulder-.26)+lean*.35,underside)
	s.generate_normals()
	return s.commit()

func _id(cell:Vector2i)->int:
	var p:=cell-lo
	return p.y*size.x+p.x if p.x>=0 and p.y>=0 and p.x<size.x and p.y<size.y else -1

func _hide(group:Dictionary)->void:
	var old:Node3D=group.get("draw")
	if is_instance_valid(old):
		old.hide()
		old.queue_free()
	group.draw=null
	group.drawn={}

func drop(key:Vector2i)->void:
	queue.erase(key)
	if packet.get("key")==key: packet.clear()
	if groups.has(key):
		_hide(groups[key])
		groups.erase(key)

func set_view(world:Node, at:Vector2, allow:bool)->void:
	var radius := WINDOWS_RADIUS if world.windows_expansion_enabled() and world._effective_horizon_radius()>=3 else STANDARD_RADIUS
	var limit := radius*radius
	if at==anchor and allow==enabled and limit==radius_squared: return
	anchor=at
	enabled=allow
	radius_squared=limit
	for key:Vector2i in groups: _plan(world,key)

func sync_group(world:Node,key:Vector2i,host:Node3D,owned:Dictionary)->void:
	if table==null: return
	var group:Dictionary=groups.get_or_add(key,{"host":host,"draw":null,"picked":{},"drawn":{}})
	group.owned=owned
	_plan(world,key)

func _plan(world:Node,key:Vector2i)->void:
	var group:Dictionary=groups[key]
	var picked:Dictionary={}
	if enabled and anchor.is_finite():
		for cell:Vector2i in group.owned:
			var i:=_id(cell)
			if i<0 or counts[i]<1: continue
			var center:Vector2=world._origin(cell)+world._cell_extent(cell)*.5
			if center.distance_squared_to(anchor)<=radius_squared:
				picked[cell]=int(group.owned[cell][0])
	if picked==group.picked: return
	group.picked=picked
	# Filling an expanded view never revokes unchanged trees which are
	# already visible. If a previously drawn cell was removed or has
	# different seating geometry, hide immediately to avoid a duplicate
	# near/far owner or a floating old tree.
	for old: Vector2i in group.drawn:
		if picked.get(old,-1)!=group.drawn[old]:
			_hide(group)
			break
	queue.erase(key)
	if packet.get("key")==key: packet.clear()
	if not picked.is_empty() and picked!=group.drawn: queue.append(key)

func step(world:Node)->void:
	if not enabled or table==null: return
	if packet.is_empty():
		if queue.is_empty(): return
		var best:=0
		var distance:=INF
		for i in queue.size():
			var cell:Vector2i=queue[i]*world.COARSE_GROUP_SIZE
			var center:Vector2=world._origin(cell)+world._cell_extent(cell)*float(world.COARSE_GROUP_SIZE)*.5
			var d:=center.distance_squared_to(anchor)
			if d<distance:
				distance=d
				best=i
		var key:Vector2i=queue.pop_at(best)
		var buckets:Array=[]
		for i in 6: buckets.append([])
		packet={"key":key,"cells":groups[key].picked.keys(),"i":0,"buckets":buckets}
	var key:Vector2i=packet.key
	var group:Dictionary=groups[key]
	var start:Vector2=world._origin(key*world.COARSE_GROUP_SIZE)
	var t:=Time.get_ticks_usec()
	for n in 6:
		var i:int=packet.i
		if i>=packet.cells.size(): break
		var cell:Vector2i=packet.cells[i]
		if not world.chunks.has(cell):
			_decode(world,cell,start,group.owned[cell][1],packet.buckets)
		packet.i=i+1
		if Time.get_ticks_usec()-t>=850: return
	if packet.i<packet.cells.size(): return
	var host:Node3D=group.host
	if is_instance_valid(host):
		var draw:=_assemble(packet.buckets)
		# Finalize in one scene tick; never show both batches together.
		_hide(group)
		host.add_child(draw)
		group.draw=draw
		group.drawn=group.picked
	packet.clear()

func _quad(p:Vector3, off:Vector2, q:Vector2)->int:
	return clampi(floori((-p.z-off.y)/q.y),0,3)*4+clampi(floori((p.x-off.x)/q.x),0,3)

func _pick(a:Vector3,b:Vector3,vertices:PackedVector3Array,indices:PackedInt32Array,hits:Array)->float:
	for i:int in hits:
		var h:Variant=Geometry3D.segment_intersects_triangle(a,b,vertices[indices[i]],vertices[indices[i+1]],vertices[indices[i+2]])
		if h is Vector3: return h.y
	return NAN

func _decode(world:Node,cell:Vector2i,start:Vector2,land:Array,buckets:Array)->void:
	var id:=_id(cell)
	var off:Vector2=world._origin(cell)-start
	var q:Vector2=world._cell_extent(cell)/4.
	var vertices:PackedVector3Array=land[Mesh.ARRAY_VERTEX]
	var indices:PackedInt32Array=land[Mesh.ARRAY_INDEX]
	var bins:Array=[]
	for i in 16: bins.append([])
	for i in range(0,indices.size(),3):
		var c:Vector3=(vertices[indices[i]]+vertices[indices[i+1]]+vertices[indices[i+2]])/3.
		bins[_quad(c,off,q)].append(i)
	table.seek(offsets[id])
	for n in counts[id]:
		var x:=float(table.get_16())/128.
		var z:=float(table.get_16())/128.
		var w:=float(table.get_16())/256.
		var h:=float(table.get_16())/256.
		var yaw:=float(table.get_8())*TAU/256.
		var species:=table.get_8()
		var tint:=Color8(table.get_8(),table.get_8(),table.get_8(),table.get_8())
		if species>=6 or w<=0. or h<=0.: continue
		var p:=Vector3(off.x+x,0.,-off.y-z)
		var a:=p+Vector3.UP*3000.
		var b:=p-Vector3.UP*3000.
		var seat:=_pick(a,b,vertices,indices,bins[_quad(p,off,q)])
		if not is_finite(seat): seat=_pick(a,b,vertices,indices,range(0,indices.size(),3))
		if not is_finite(seat): continue
		p.y=seat-.15
		buckets[species].append([Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(w,h,w)),p),tint])

func _assemble(buckets:Array)->Node3D:
	var holder:=Node3D.new()
	holder.name="FarCanopy"
	for i in 6:
		var items:Array=buckets[i]
		if items.is_empty(): continue
		var node:=MultiMeshInstance3D.new()
		node.material_override=material
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		batch.mesh=mesh[i]
		batch.instance_count=items.size()
		for n in items.size():
			batch.set_instance_transform(n,items[n][0])
			batch.set_instance_color(n,items[n][1])
		node.multimesh=batch
		holder.add_child(node)
	return holder

