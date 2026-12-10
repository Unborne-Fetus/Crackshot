extends RefCounted
## Far visual layer. Terrain remains the sole owner of collision and seating.
const VIEW_SHADER := preload("res://shaders/basin_canopy_impostor.gdshader")
const AUTHORED_VIEWS := "res://art/basin_canopy_impostors.png"
const VIEW_SIZE := Vector2(1.72,1.85)
const VIEW_OFFSET := Vector2(-.86,-.5)
# Union of all 36 alpha silhouettes per species, padded by three texels.
# The shader crops each card to avoid drawing transparent atlas margins.
const VIEW_CROPS := [Vector4(7,10,73,67),Vector4(20,16,60,67),
	Vector4(9,9,71,68),Vector4(13,8,67,67),Vector4(18,14,62,67),Vector4(10,11,70,67)]
# LOD 0 retains the approved source edge. The three mip thresholds are
# the median coverage-preserving cutoffs across each species' 36 views.
# A single low cutoff makes averaged mip edges eat open crown gaps.
const ALPHA_CUTS := [Vector4(.31,.386,.408,.392),Vector4(.31,.375,.400,.408),
	Vector4(.31,.408,.453,.449),Vector4(.31,.384,.398,.390),
	Vector4(.31,.394,.406,.396),Vector4(.31,.365,.371,.369)]
const STANDARD_RADIUS := 1995.0
const WINDOWS_RADIUS := 3350.0
var radius_squared := STANDARD_RADIUS * STANDARD_RADIUS
var table: FileAccess
var lo := Vector2i.ZERO
var size := Vector2i.ZERO
var offsets := PackedInt32Array()
var counts := PackedInt32Array()
var mesh: Array[ArrayMesh] = []
var materials: Array[ShaderMaterial] = []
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
	var atlas := load(AUTHORED_VIEWS) as Texture2D
	if atlas==null: return false
	mesh.clear()
	materials.clear()
	var card := _shape()
	for i in 6:
		var pigment := ShaderMaterial.new()
		pigment.shader=VIEW_SHADER
		pigment.set_shader_parameter(&"authored_views",atlas)
		pigment.set_shader_parameter(&"species_row",float(i*3))
		pigment.set_shader_parameter(&"view_crop",VIEW_CROPS[i])
		pigment.set_shader_parameter(&"alpha_cuts",ALPHA_CUTS[i])
		materials.append(pigment)
		mesh.append(card)
	return true

func _shape() -> ArrayMesh:
	var card := SurfaceTool.new()
	card.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low:=VIEW_OFFSET
	var high:=VIEW_OFFSET+VIEW_SIZE
	# Godot's front faces are clockwise. The shader aligns this face
	# toward the eye; reversing it triggers the renderer's back-face
	# normal flip and makes the daylight-facing foliage light from below.
	for uv:Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
		card.set_uv(uv)
		card.set_normal(Vector3.BACK)
		card.add_vertex(Vector3(lerpf(low.x,high.x,uv.x),lerpf(high.y,low.y,uv.y),0))
	var result:=card.commit()
	# The shader turns and tilts the card about its actual terrain root.
	# A conservative box covers all orientations without growing per cluster.
	result.custom_aabb=AABB(Vector3(-1.62,-1.62,-1.62),Vector3(3.24,3.24,3.24))
	return result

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
	# Don't blink the entire distant wood when a neighboring fine tile
	# claims just one cell. Mask only the relinquished instances in the
	# existing six batches while their replacement packet is prepared.
	if picked.is_empty():
		_hide(group)
	else:
		for old: Vector2i in group.drawn.keys():
			if picked.get(old,-1)!=group.drawn[old]:
				_mask_drawn_cell(group.draw,old)
				group.drawn.erase(old)
	queue.erase(key)
	if packet.get("key")==key: packet.clear()
	if not picked.is_empty() and picked!=group.drawn: queue.append(key)

func _mask_drawn_cell(draw: Node3D, cell: Vector2i) -> void:
	if not is_instance_valid(draw): return
	var cells: Dictionary = draw.get_meta(&"cell_draw_ranges",{})
	for span: Array in cells.get(cell,[]):
		var batch: MultiMesh = span[0]
		for instance in range(int(span[1]),int(span[2])):
			batch.set_instance_color(instance,Color(1.0,1.0,1.0,0.0))
	cells.erase(cell)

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
		buckets[species].append([Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(w,h,w)),p),tint,cell])

func _assemble(buckets:Array)->Node3D:
	var holder:=Node3D.new()
	holder.name="FarCanopy"
	var cell_ranges:Dictionary = {}
	for i in 6:
		var items:Array=buckets[i]
		if items.is_empty(): continue
		var node:=MultiMeshInstance3D.new()
		node.material_override=materials[i]
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		node.extra_cull_margin=24.0
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		batch.mesh=mesh[i]
		batch.instance_count=items.size()
		var last_cell := Vector2i.MAX
		var last_span: Array = []
		for n in items.size():
			batch.set_instance_transform(n,items[n][0])
			# In the placement table alpha is contact metadata, not opacity.
			# Far batches reserve it for masking during the ownership handoff.
			var pigment: Color = items[n][1]
			pigment.a=1.0
			batch.set_instance_color(n,pigment)
			var cell: Vector2i = items[n][2]
			if cell!=last_cell:
				last_cell=cell
				last_span=[batch,n,n+1]
				cell_ranges.get_or_add(cell,[]).append(last_span)
			else:
				last_span[2]=n+1
		node.multimesh=batch
		holder.add_child(node)
	holder.set_meta(&"cell_draw_ranges",cell_ranges)
	return holder

