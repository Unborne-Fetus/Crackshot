extends StaticBody3D
## Untouched sections stream as joined slab colliders and one draw batch.
## Only an impacted bay instantiates the tutorial's actual fracture panel.
const CAST_SHADER := preload("res://shaders/fortress_cast.gdshader")
const SURFACES := preload("res://scripts/surface_catalog.gd")
const Walkway = preload("res://scripts/fortress_walkway.gd")
const Gate = preload("res://scripts/fortress_gate.gd")
const Turret = preload("res://scripts/fortress_turret.gd")
const Prop = preload("res://scripts/arena_prop.gd")
const SIDE := 1609.344 * sqrt(0.125)
const HALF := SIDE * 0.5
const GATE_HALF := 8.6
const COUNT := 102 # Preserve the tutorial-sized impact bay as the perimeter shrinks.
const STEP := (HALF - GATE_HALF) / COUNT
const THICK := 0.19
const HP := 46.0
const ROW_HEIGHT := 1.79
const ROWS := 28
const HEIGHT := ROW_HEIGHT * ROWS
const BAND_BAYS := 8
const DETAILED_BAY_CAP := 8
static var _live_panels: Array[WeakRef] = []
static var _frozen_geometry: Array = []
static var _baked_masks: Dictionary = {}
var _cell_bins: Dictionary = {}
const HIT_BIN := 6.0
static var _wall_mesh: BoxMesh
static var _fracture_mat: StandardMaterial3D
var cells: Array[Dictionary] = []
var groups: Array[Dictionary] = []
var _group_ids: Dictionary = {}
var _persist: Dictionary
var _rendered: MultiMesh
var _trim_by_cell := PackedInt32Array()
var _min := Vector3(INF,INF,INF)
var _max := Vector3(-INF,-INF,-INF)
var activated_bays := 0

func build(holder: Node3D, tile_origin: Vector2, tile_extent: Vector2, site_center: Vector2, site_index: int, ground: Callable, state: Dictionary) -> void:
	_persist = state
	Walkway.new().build(holder,tile_origin,tile_extent,site_center,HALF,HEIGHT,ground)
	for side in 4:
		var horizontal := side<2
		var sign_dir := -1.0 if side%2==0 else 1.0
		var fixed: float = (site_center.y if horizontal else site_center.x)+sign_dir*HALF
		var bound: float = tile_origin.y if horizontal else tile_origin.x
		var limit: float = tile_extent.y if horizontal else tile_extent.x
		var variable: float = site_center.x if horizontal else site_center.y
		_gate(holder,tile_origin,tile_extent,ground,_map_point(horizontal,variable,fixed),horizontal,site_index,side)
		for wing: float in [-1.0,1.0]:
			var gate := _map_point(horizontal,variable+wing*(GATE_HALF+1.6),fixed-sign_dir*2.9)
			_turret(holder,tile_origin,tile_extent,gate,ground,state,"%d/gate/%d/%d"%[site_index,side,int(wing)],-INF)
		if fixed<bound or fixed>=bound+limit:
			continue
		var low: float = tile_origin.x if horizontal else tile_origin.y
		var high: float = low+(tile_extent.x if horizontal else tile_extent.y)
		for half_sign: float in [-1.0,1.0]:
			var first_center := GATE_HALF + STEP * 0.5
			var dir_low := (low-variable)*half_sign
			var dir_high := (high-variable)*half_sign
			var begin_index := clampi(floori((minf(dir_low,dir_high)-first_center)/STEP),0,COUNT)
			var end_index := clampi(ceili((maxf(dir_low,dir_high)-first_center)/STEP)+1,0,COUNT)
			var previous_band := -1
			var h := 0.0
			for i in range(begin_index,end_index):
				var p := _map_point(horizontal,variable+half_sign*(first_center+float(i)*STEP),fixed)
				if not _owns(tile_origin,tile_extent,p):
					continue
				var band: int = i / BAND_BAYS
				if band!=previous_band:
					var middle := GATE_HALF+float(band*BAND_BAYS+mini(BAND_BAYS,COUNT-band*BAND_BAYS)*0.5)*STEP
					var coordinate := variable+half_sign*middle
					var span_mid := _map_point(horizontal,coordinate,fixed)
					var along := Vector2.RIGHT if horizontal else Vector2.DOWN
					var spread := STEP*BAND_BAYS*0.5
					h = minf(ground.call(span_mid),minf(ground.call(span_mid-along*spread),ground.call(span_mid+along*spread)))-0.19
					previous_band = band
				var local := p-tile_origin
				var rot := Basis.IDENTITY if horizontal else Basis(Vector3.UP,PI*0.5)
				for row in ROWS:
					var group_key := Vector4i(side,int(half_sign),band,0)
					var id := "%d/breach/%d/%d/%d/%d"%[site_index,side,int(half_sign),i,row]
					var at := Vector3(local.x,h+(float(row)+0.5)*ROW_HEIGHT,-local.y)
					_add_cell(group_key,id,at,rot,row,i)
				if i>20 and i%47==18:
					_turret(holder,tile_origin,tile_extent,p,ground,state,"%d/turret/%d/%d/%d"%[site_index,side,int(half_sign),i],Walkway.top(ground,p,HEIGHT))
	if cells.is_empty():
		queue_free()
		return
	name = "FortressPerimeter_%d"%site_index
	collision_layer = 1
	collision_mask = 0
	holder.add_child(self)
	add_to_group(&"arena_breach")
	_flush()
	# Restore only previously touched bays rather than creating thousands of
	# dormant fracture nodes that will never be hit.
	for i in cells.size():
		var snapshot: Variant = _persist.get(cells[i].id,null)
		if snapshot is Array:
			_bake_bay(i,snapshot)
	for i in groups.size():
		_rebuild_group(i)

func _map_point(horizontal: bool, variable: float, fixed: float) -> Vector2:
	return Vector2(variable,fixed) if horizontal else Vector2(fixed,variable)

func _owns(tile: Vector2, extent: Vector2,p: Vector2) -> bool:
	return p.x>=tile.x and p.y>=tile.y and p.x<tile.x+extent.x and p.y<tile.y+extent.y

func _gate(holder:Node3D,tile:Vector2,extent:Vector2,ground:Callable,p:Vector2,horizontal:bool,site:int,side:int) -> void:
	if not _owns(tile,extent,p):
		return
	var along := Vector2.RIGHT if horizontal else Vector2.DOWN
	var y := float(ground.call(p))
	for n in 9:
		y = minf(y,float(ground.call(p+along*lerpf(-GATE_HALF,GATE_HALF,float(n)/8.0))))
	var gate := Gate.new()
	gate.name = "FortressGate_%s_%s"%[site,side]
	gate.rotation.y = 0.0 if horizontal else PI*.5
	var local := p-tile
	gate.position = Vector3(local.x,y,-local.y)
	holder.add_child(gate)
	gate.build(GATE_HALF,HEIGHT,["SOUTH","NORTH","WEST","EAST"][side])

func _turret(holder: Node3D,tile: Vector2, extent: Vector2,p: Vector2,ground: Callable,state: Dictionary,id: String,elevation: float) -> void:
	if not _owns(tile,extent,p):
		return
	var turret := Turret.new()
	turret.name = "WardSentry_"+id.replace("/","_")
	turret.setup(id,state)
	var q := p-tile
	var y: float = ground.call(p) if elevation==-INF else elevation
	var socket := StaticBody3D.new()
	socket.name = "EmbeddedSentryMount"
	socket.collision_mask = 0
	socket.position = Vector3(q.x,y-(0.48 if elevation!=-INF else 0.05),-q.y)
	var shoe := BoxMesh.new()
	shoe.size = Vector3(2.10,0.94,2.10)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("#514654")
	shoe.material = paint
	var foot := MeshInstance3D.new()
	foot.mesh = shoe
	socket.add_child(foot)
	if elevation==-INF:
		var body := CollisionShape3D.new()
		var block := BoxShape3D.new()
		block.size = shoe.size
		body.shape = block
		socket.add_child(body)
		y += 0.39
	holder.add_child(socket)
	turret.position = Vector3(q.x,y,-q.y)
	holder.add_child(turret)

func _add_cell(group_key: Vector4i,id: String,at: Vector3,basis: Basis,row: int,bay: int) -> void:
	if not _group_ids.has(group_key):
		_group_ids[group_key] = groups.size()
		groups.append({"indices":[],"shapes":[],"basis":basis})
	var group_index: int = _group_ids[group_key]
	groups[group_index].indices.append(cells.size())
	var bin := Vector3i((at/HIT_BIN).floor())
	if not _cell_bins.has(bin):
		_cell_bins[bin] = []
	_cell_bins[bin].append(cells.size())
	cells.append({"id":id,"at":at,"basis":basis,"group":group_index,"row":row,"bay":bay,"panel":null})
	var ext := Vector3.ONE * STEP * 0.51
	_min = _min.min(at-ext)
	_max = _max.max(at+ext)

func _flush() -> void:
	if _wall_mesh==null:
		_wall_mesh = BoxMesh.new()
		var paint := ShaderMaterial.new()
		paint.shader = CAST_SHADER
		SURFACES.finish(paint,&"cinder_block",.57,.24)
		_wall_mesh.material = paint
		_fracture_mat = StandardMaterial3D.new()
		_fracture_mat.albedo_color = Color("#555f65")
		_fracture_mat.roughness = 0.89
	_rendered = MultiMesh.new()
	_rendered.transform_format = MultiMesh.TRANSFORM_3D
	_rendered.use_colors = true
	_rendered.use_custom_data = true
	_rendered.mesh = _wall_mesh
	var count := cells.size()
	_trim_by_cell.resize(count)
	_trim_by_cell.fill(-1)
	var strip := count
	for i in count:
		# A thick cap and plinth. Interior bands are baked into the cast
		# finish so no pair of parallel faces shimmers from a distance.
		if int(cells[i].row) in [1,ROWS-1]:
			_trim_by_cell[i] = strip
			strip += 1
	_rendered.instance_count = strip
	for i in count:
		var cell := cells[i]
		var p: Vector3 = cell.at+get_parent().global_position
		var old_weather := .5+.5*sin(p.x*.13+p.z*.079+p.y*.18)
		var tint := Color("#4d575d").lerp(Color("#667071"),old_weather*.53)
		_rendered.set_instance_color(i,tint)
		_rendered.set_instance_custom_data(i,Color(float(int(cell.bay)%BAND_BAYS)/float(BAND_BAYS),
			float(int(cell.row))/float(ROWS-1),1.0,0.0))
		var trim: int = _trim_by_cell[i]
		if trim>=0:
			_rendered.set_instance_color(trim,Color("#60878b") if int(cell.row)==ROWS-1 else Color("#56636a"))
			_rendered.set_instance_custom_data(trim,Color(0.0,0.0,0.0,0.0))
		_paint_bay(i,true)
	var vis := MultiMeshInstance3D.new()
	vis.name = "IntactBastionBatch"
	vis.multimesh = _rendered
	vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(vis)

func _rebuild_group(group_index: int) -> void:
	var group := groups[group_index]
	for old: CollisionShape3D in group.shapes:
		old.set_deferred(&"disabled",true)
		old.queue_free()
	group.shapes.clear()
	var indices: Array = group.indices
	var rows: Array[Vector2i] = []
	var completed: Array[Vector4i] = []
	var previous := {}
	# Merge adjacent intact cells into rectangles, keeping holes exact.
	for row in ROWS:
		rows.clear()
		var first := -1
		var columns := indices.size()/ROWS
		for column in columns+1:
			var intact := false
			if column<columns:
				var entry := cells[indices[column*ROWS+row]]
				intact = not is_instance_valid(entry.panel) and not (_persist.get(entry.id,null) is Array)
			if intact and first<0:
				first = column
			elif not intact and first>=0:
				rows.append(Vector2i(first,column-1))
				first = -1
		var next := {}
		for span: Vector2i in rows:
			next[span] = previous.get(span,row)
		for span: Vector2i in previous:
			if not next.has(span):
				completed.append(Vector4i(span.x,int(previous[span]),span.y,row-1))
		previous = next
	for span: Vector2i in previous:
		completed.append(Vector4i(span.x,int(previous[span]),span.y,ROWS-1))
	for span: Vector4i in completed:
		_join_slabs(group,indices[span.x*ROWS+span.y],indices[span.z*ROWS+span.w])

func _join_slabs(group: Dictionary,first: int,last: int) -> void:
	var begin: Vector3 = cells[first].at
	var end: Vector3 = cells[last].at
	var box := BoxShape3D.new()
	box.size = Vector3(Vector2(begin.x,begin.z).distance_to(Vector2(end.x,end.z))+STEP,absf(begin.y-end.y)+ROW_HEIGHT,THICK)
	var shape := CollisionShape3D.new()
	shape.transform = Transform3D(group.basis,(begin+end)*0.5)
	shape.shape = box
	add_child(shape)
	group.shapes.append(shape)

func _promote(index: int,rebuild: bool=true) -> StaticBody3D:
	var cell := cells[index]
	if is_instance_valid(cell.panel):
		return cell.panel
	_enforce_panel_budget()
	_clear_baked(cell)
	var pane := Prop.new()
	pane.streamed_breach = true
	pane.name = "BreachBay_%d"%index
	pane.collision_layer = 1
	pane.collision_mask = 0
	pane.transform = Transform3D(cell.basis,cell.at)
	add_child(pane)
	pane.setup(Vector3(STEP,ROW_HEIGHT,THICK),_fracture_mat,Color("#d8a76c"),true,HP)
	cell.panel = pane
	pane.set_meta(&"bay_index",index)
	_live_panels.append(weakref(pane))
	activated_bays += 1
	var id: String = cell.id
	pane.breach_state_changed.connect(func(): _persist[id] = pane.breach_health_snapshot())
	var snapshot: Variant = _persist.get(cell.id,null)
	if snapshot is Array:
		pane.restore_breach_health(snapshot)
	_paint_bay(index,false)
	if rebuild:
		_rebuild_group(cell.group)
	return pane

func _exit_tree() -> void:
	for i in range(_live_panels.size()-1,-1,-1):
		var node: StaticBody3D = _live_panels[i].get_ref()
		if not is_instance_valid(node) or node.get_parent()==self:
			_live_panels.remove_at(i)

func _enforce_panel_budget() -> void:
	for n in range(_live_panels.size()-1,-1,-1):
		var node: StaticBody3D = _live_panels[n].get_ref()
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			_live_panels.remove_at(n)
	while _live_panels.size()>=DETAILED_BAY_CAP:
		var oldest: StaticBody3D = _live_panels.pop_front().get_ref()
		if is_instance_valid(oldest) and is_instance_valid(oldest.get_parent()):
			oldest.get_parent().call(&"_freeze_bay",int(oldest.get_meta(&"bay_index")))

func _freeze_bay(index: int) -> void:
	var cell := cells[index]
	var pane: StaticBody3D = cell.panel
	if not is_instance_valid(pane):
		return
	cell.panel = null
	activated_bays -= 1
	pane.hide()
	pane.collision_layer = 0
	pane.remove_from_group(&"arena_breach")
	pane.queue_free()
	var snapshot: Variant = _persist.get(cell.id,null)
	if snapshot is Array:
		_bake_bay(index,snapshot)
	else:
		_paint_bay(index,true)
	_rebuild_group(cell.group)

func _paint_bay(index: int,show_shell: bool) -> void:
	var cell := cells[index]
	var basis: Basis = cell.basis
	var center: Vector3 = cell.at
	var trim: int = _trim_by_cell[index]
	var gone := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*0.0001),center)
	if show_shell:
		_rendered.set_instance_transform(index,Transform3D(basis.scaled_local(Vector3(STEP,ROW_HEIGHT,THICK)),center))
		if trim>=0:
			_rendered.set_instance_transform(trim,Transform3D(basis.scaled_local(Vector3(STEP*.991,.215,THICK+.102)),center+Vector3.UP*.67))
	else:
		_rendered.set_instance_transform(index,gone)
		if trim>=0:
			_rendered.set_instance_transform(trim,gone)

func _clear_baked(cell: Dictionary) -> void:
	for node: Node in cell.get("baked",[]):
		if is_instance_valid(node):
			if node is CollisionShape3D:
				node.set_deferred(&"disabled",true)
			else:
				node.hide()
			node.queue_free()
	cell.baked = []

func _bake_bay(index: int,snapshot: Array) -> void:
	var cell := cells[index]
	_paint_bay(index,false)
	if _frozen_geometry.is_empty():
		var source := Prop.new()
		_frozen_geometry = source.fracture_geometry_for_size(Vector3(STEP,ROW_HEIGHT,THICK))
		source.free()
	var mask := 0
	for i in mini(snapshot.size(),_frozen_geometry.size()):
		if float(snapshot[i])>0.0:
			mask |= 1<<i
	if mask==0:
		return
	if not _baked_masks.has(mask):
		var bake := SurfaceTool.new()
		bake.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in _frozen_geometry.size():
			if (mask & (1<<i))!=0:
				var shard: Dictionary = _frozen_geometry[i]
				bake.append_from(shard.edges,0,Transform3D(Basis.IDENTITY,shard.at))
		var baked_mesh: ArrayMesh = bake.commit()
		var hull: ConcavePolygonShape3D = baked_mesh.create_trimesh_shape()
		hull.backface_collision = true
		if _baked_masks.size()>=48:
			_baked_masks.erase(_baked_masks.keys()[0])
		_baked_masks[mask] = [baked_mesh,hull]
	var data: Array = _baked_masks[mask]
	var view := MeshInstance3D.new()
	view.transform = Transform3D(cell.basis,cell.at)
	view.mesh = data[0]
	view.material_override = _fracture_mat
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	var shape := CollisionShape3D.new()
	shape.transform = view.transform
	shape.shape = data[1]
	add_child(shape)
	cell.baked = [view,shape]

func _near_cells(p: Vector3,radius: float) -> Array[int]:
	var low := Vector3i(((p-Vector3.ONE*(radius+STEP))/HIT_BIN).floor())
	var high := Vector3i(((p+Vector3.ONE*(radius+STEP))/HIT_BIN).floor())
	var result: Array[int] = []
	for x in range(low.x,high.x+1):
		for y in range(low.y,high.y+1):
			for z in range(low.z,high.z+1):
				result.append_array(_cell_bins.get(Vector3i(x,y,z),[]))
	return result

func _gap(cell: Dictionary,p: Vector3) -> float:
	var center: Vector3 = cell.at
	var basis: Basis = cell.basis
	return ((basis.transposed()*(p-center)).abs()-Vector3(STEP,ROW_HEIGHT,THICK)*0.5).max(Vector3.ZERO).length()

func damage_at(amount: float,point: Vector3,impact_size: float=0.0,tier: int=-1) -> bool:
	if amount<=0.0:
		return false
	var local := to_local(point)
	var closest := -1
	var best := 0.025
	for i in _near_cells(local,0.025):
		var gap := _gap(cells[i],local)
		if gap<best:
			closest = i
			best = gap
	if closest<0:
		return false
	var pane := _promote(closest)
	return pane.damage_at(amount,point,impact_size,tier)

func motorcycle_breach(point: Vector3, direction: Vector3, feet_y: float) -> bool:
	var local := to_local(point)
	var ground_y := to_local(Vector3(point.x,feet_y,point.z)).y
	var approach := global_basis.inverse()*direction
	var changed := false
	var changed_groups: Dictionary = {}
	for i in _near_cells(local,3.1):
		var cell := cells[i]
		var axis: Basis = cell.basis
		var at: Vector3 = cell.at
		if at.y + ROW_HEIGHT*.5 <= ground_y-.24 or at.y - ROW_HEIGHT*.5 >= ground_y+2.04:
			continue
		var face := axis.transposed()*(local-at)
		var heading := axis.transposed()*approach
		if absf(heading.z)<.22 or absf(face.z)>THICK*.5+.13:
			continue
		var half_width := .57/absf(heading.z)+absf(heading.x/heading.z)*THICK
		if absf(face.x)>=STEP*.5+half_width:
			continue
		var fresh := not is_instance_valid(cell.panel)
		var pane := _promote(i,false)
		if fresh:
			changed_groups[cell.group] = true
		if pane.clear_motorcycle_aperture(point,direction,feet_y):
			changed = true
	for group_index: int in changed_groups:
		_rebuild_group(group_index)
	return changed

func blast_at(point: Vector3,radius: float,amount: float) -> int:
	var local := to_local(point)
	if radius<=0.0 or amount<=0.0 or not AABB(_min,_max-_min).grow(radius).has_point(local):
		return 0
	var destroyed := 0
	for i in _near_cells(local,radius):
		# Already expanded panels are independently in the arsenal's blast
		# group so forwarding those here would double their damage.
		if is_instance_valid(cells[i].panel) or _gap(cells[i],local)>=radius:
			continue
		var pane := _promote(i)
		destroyed += pane.blast_at(point,radius,amount)
	return destroyed
