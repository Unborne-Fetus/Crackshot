extends StaticBody3D
## Untouched sections stream as joined slab colliders and one draw batch.
## Only an impacted bay instantiates the tutorial's actual fracture panel.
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
const ROWS := 14
const HEIGHT := ROW_HEIGHT * ROWS
const BAND_BAYS := 8
static var _wall_mesh: BoxMesh
static var _fracture_mat: StandardMaterial3D
var cells: Array[Dictionary] = []
var groups: Array[Dictionary] = []
var _group_ids: Dictionary = {}
var _persist: Dictionary
var _rendered: MultiMesh
var _min := Vector3(INF,INF,INF)
var _max := Vector3(-INF,-INF,-INF)
var activated_bays := 0

func build(holder: Node3D, tile_origin: Vector2, tile_extent: Vector2, site_center: Vector2, site_index: int, ground: Callable, state: Dictionary) -> void:
	_persist = state
	for side in 4:
		var horizontal := side<2
		var sign_dir := -1.0 if side%2==0 else 1.0
		var fixed: float = (site_center.y if horizontal else site_center.x)+sign_dir*HALF
		var bound: float = tile_origin.y if horizontal else tile_origin.x
		var limit: float = tile_extent.y if horizontal else tile_extent.x
		var variable: float = site_center.x if horizontal else site_center.y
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
					var group_key := Vector4i(side,int(half_sign),band,row)
					var id := "%d/breach/%d/%d/%d/%d"%[site_index,side,int(half_sign),i,row]
					var at := Vector3(local.x,h+(float(row)+0.5)*ROW_HEIGHT,-local.y)
					_add_cell(group_key,id,at,rot,row)
				if i>20 and i%47==18:
					_turret(holder,tile_origin,tile_extent,p,ground,state,"%d/turret/%d/%d/%d"%[site_index,side,int(half_sign),i],h+HEIGHT)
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
			_promote(i,false).restore_breach_health(snapshot)
	for i in groups.size():
		_rebuild_group(i)

func _map_point(horizontal: bool, variable: float, fixed: float) -> Vector2:
	return Vector2(variable,fixed) if horizontal else Vector2(fixed,variable)

func _owns(tile: Vector2, extent: Vector2,p: Vector2) -> bool:
	return p.x>=tile.x and p.y>=tile.y and p.x<tile.x+extent.x and p.y<tile.y+extent.y

func _turret(holder: Node3D,tile: Vector2, extent: Vector2,p: Vector2,ground: Callable,state: Dictionary,id: String,elevation: float) -> void:
	if not _owns(tile,extent,p):
		return
	var turret := Turret.new()
	turret.name = "WardSentry_"+id.replace("/","_")
	turret.setup(id,state)
	var q := p-tile
	var y: float = ground.call(p) if elevation==-INF else elevation
	turret.position = Vector3(q.x,y,-q.y)
	holder.add_child(turret)

func _add_cell(group_key: Vector4i,id: String,at: Vector3,basis: Basis,row: int) -> void:
	if not _group_ids.has(group_key):
		_group_ids[group_key] = groups.size()
		groups.append({"indices":[],"shapes":[],"basis":basis})
	var group_index: int = _group_ids[group_key]
	groups[group_index].indices.append(cells.size())
	cells.append({"id":id,"at":at,"basis":basis,"group":group_index,"row":row,"panel":null})
	var ext := Vector3.ONE * STEP * 0.51
	_min = _min.min(at-ext)
	_max = _max.max(at+ext)

func _flush() -> void:
	if _wall_mesh==null:
		_wall_mesh = BoxMesh.new()
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color.WHITE
		paint.vertex_color_use_as_albedo = true
		paint.roughness = 0.88
		_wall_mesh.material = paint
		_fracture_mat = StandardMaterial3D.new()
		_fracture_mat.albedo_color = Color("#546478")
		_fracture_mat.roughness = 0.87
	_rendered = MultiMesh.new()
	_rendered.transform_format = MultiMesh.TRANSFORM_3D
	_rendered.use_colors = true
	_rendered.mesh = _wall_mesh
	_rendered.instance_count = cells.size()*2
	for i in cells.size():
		var cell := cells[i]
		var basis: Basis = cell.basis
		var center: Vector3 = cell.at
		_rendered.set_instance_transform(i,Transform3D(basis.scaled_local(Vector3(STEP,ROW_HEIGHT,THICK)),center))
		_rendered.set_instance_transform(i+cells.size(),Transform3D(basis.scaled_local(Vector3(STEP*0.961,0.095,THICK+0.024)),center+Vector3.UP*0.67))
		var tint := Color("#4a4659") if int(cell.row)%2==0 else Color("#59546b")
		if i%19 < 3:
			tint = tint.lerp(Color("#86654f"),0.48)
		_rendered.set_instance_color(i,tint)
		_rendered.set_instance_color(i+cells.size(),Color("#37808d") if int(cell.row)==ROWS-1 else Color("#755f59"))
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
	var first := -1
	var last := -1
	for index: int in group.indices:
		if is_instance_valid(cells[index].panel):
			if first>=0:
				_join_slabs(group,first,last)
			first = -1
		else:
			if first<0:
				first = index
			last = index
	if first>=0:
		_join_slabs(group,first,last)

func _join_slabs(group: Dictionary,first: int,last: int) -> void:
	var begin: Vector3 = cells[first].at
	var end: Vector3 = cells[last].at
	var box := BoxShape3D.new()
	box.size = Vector3(begin.distance_to(end)+STEP,ROW_HEIGHT,THICK)
	var shape := CollisionShape3D.new()
	shape.transform = Transform3D(group.basis,(begin+end)*0.5)
	shape.shape = box
	add_child(shape)
	group.shapes.append(shape)

func _promote(index: int,rebuild: bool=true) -> StaticBody3D:
	var cell := cells[index]
	if is_instance_valid(cell.panel):
		return cell.panel
	var pane := Prop.new()
	pane.name = "BreachBay_%d"%index
	pane.collision_layer = 1
	pane.collision_mask = 0
	pane.transform = Transform3D(cell.basis,cell.at)
	add_child(pane)
	pane.setup(Vector3(STEP,ROW_HEIGHT,THICK),_fracture_mat,Color("#d8a76c"),true,HP)
	cell.panel = pane
	activated_bays += 1
	var id: String = cell.id
	pane.breach_state_changed.connect(func(): _persist[id] = pane.breach_health_snapshot())
	for item: int in [index,index+cells.size()]:
		var at: Vector3 = cell.at
		_rendered.set_instance_transform(item,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*0.0001),at))
	if rebuild:
		_rebuild_group(cell.group)
	return pane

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
	for i in cells.size():
		var gap := _gap(cells[i],local)
		if gap<best:
			closest = i
			best = gap
	if closest<0:
		return false
	var pane := _promote(closest)
	return pane.damage_at(amount,point,impact_size,tier)

func blast_at(point: Vector3,radius: float,amount: float) -> int:
	var local := to_local(point)
	if radius<=0.0 or amount<=0.0 or not AABB(_min,_max-_min).grow(radius).has_point(local):
		return 0
	var destroyed := 0
	for i in cells.size():
		# Already expanded panels are independently in the arsenal's blast
		# group so forwarding those here would double their damage.
		if is_instance_valid(cells[i].panel) or _gap(cells[i],local)>=radius:
			continue
		var pane := _promote(i)
		destroyed += pane.blast_at(point,radius,amount)
	return destroyed
