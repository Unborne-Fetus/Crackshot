extends StaticBody3D
## One mile-side perimeter split into deterministic local collision panels.
const Turret = preload("res://scripts/fortress_turret.gd")
const SIDE := 1609.344
const HALF := SIDE*0.5
const GATE_HALF := 8.6
const COUNT := 199 # panel size almost four metres; does not leave end slivers.
const STEP := (HALF-GATE_HALF)/COUNT
const THICK := 0.96
const HP := 82.0
const BASE_HEIGHT := 3.35
const TOP_HEIGHT := 2.9
static var _wall_mesh: BoxMesh
var cells: Array[Dictionary] = []
var wall_count := 0
var _persist: Dictionary
var _rendered: MultiMesh
var _min := Vector3(INF,INF,INF)
var _max := Vector3(-INF,-INF,-INF)

func build(holder: Node3D, tile_origin: Vector2, tile_extent: Vector2, site_center: Vector2, site_index: int, ground: Callable, state: Dictionary) -> void:
	_persist = state
	# Each edge's centre opens into a navigable gate. Each cell owns by center,
	# so the same segment/state ID survives stream-out and never spawns twice.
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
			var panel_start := GATE_HALF+STEP*0.5
			var dir_low := (low-variable)*half_sign
			var dir_high := (high-variable)*half_sign
			var begin_index := clampi(floori((minf(dir_low,dir_high)-panel_start)/STEP),0,COUNT)
			var end_index := clampi(ceili((maxf(dir_low,dir_high)-panel_start)/STEP)+1,0,COUNT)
			for i in range(begin_index,end_index):
				var distance := panel_start+float(i)*STEP
				var p := _map_point(horizontal,variable+half_sign*distance,fixed)
				if not _owns(tile_origin,tile_extent,p):
					continue
				var along := Vector2.RIGHT if horizontal else Vector2.DOWN
				var local := p-tile_origin
				var h: float = ground.call(p)
				var hw := STEP*0.51
				var base := minf(h,minf(ground.call(p-along*hw),ground.call(p+along*hw)))-0.17
				var crown := maxf(h,maxf(ground.call(p-along*hw),ground.call(p+along*hw)))+BASE_HEIGHT
				var rot := Basis.IDENTITY if horizontal else Basis(Vector3.UP,PI*0.5)
				var namepart := "%d/wall/%d/%d/%d" % [site_index,side,int(half_sign),i]
				_add_cell(namepart+"/0",Vector3(local.x,(base+crown)*0.5,-local.y),rot,Vector3(STEP+0.012,crown-base,THICK),i,h)
				_add_cell(namepart+"/1",Vector3(local.x,crown+TOP_HEIGHT*0.5,-local.y),rot,Vector3(STEP+0.012,TOP_HEIGHT,THICK),i+1,h)
				if i>18 and i%45==14:
					_turret(holder,tile_origin,tile_extent,p,ground,state,"%d/turret/%d/%d/%d"%[site_index,side,int(half_sign),i],crown+TOP_HEIGHT)
	if cells.is_empty():
		queue_free()
		return
	name = "FortressPerimeter_%d"%site_index
	collision_layer = 1
	collision_mask = 0
	holder.add_child(self)
	add_to_group(&"arena_breach")
	_flush()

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

func _add_cell(id: String,at: Vector3,basis: Basis,size: Vector3,variant: int,base_y: float) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.transform = Transform3D(basis,at)
	shape.shape = box
	var health := float(_persist.get(id,HP))
	shape.disabled = health<=0.0
	add_child(shape)
	wall_count += int(health>0.0)
	cells.append({"id":id,"at":at,"basis":basis,"size":size,"shape":shape,"hp":health,"variant":variant,"ground":base_y})
	var ext := Vector3.ONE*maxf(size.x,size.y)*0.5
	_min = _min.min(at-ext)
	_max = _max.max(at+ext)

func _flush() -> void:
	if _wall_mesh==null:
		_wall_mesh = BoxMesh.new()
		_wall_mesh.size = Vector3.ONE
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color.WHITE
		paint.vertex_color_use_as_albedo = true
		paint.roughness = 0.94
		_wall_mesh.material = paint
	_rendered = MultiMesh.new()
	_rendered.transform_format = MultiMesh.TRANSFORM_3D
	_rendered.use_colors = true
	_rendered.mesh = _wall_mesh
	# Rubble and armor bands share the structural MultiMesh draw.
	_rendered.instance_count = cells.size()*3
	for i in cells.size():
		var cell: Dictionary = cells[i]
		_sync_panel(i)
		var pigment := [Color("#695871"),Color("#765341"),Color("#464755"),Color("#454951"),Color("#535461")]
		var body_color: Color = pigment[posmod(int(cell.variant),pigment.size())]
		_rendered.set_instance_color(i,body_color)
		var band_color := Color("#aa744f") if int(cell.variant)%7==0 else Color("#303039")
		_rendered.set_instance_color(i+cells.size(),band_color)
		_rendered.set_instance_color(i+2*cells.size(),body_color.darkened(0.21))
	var vis := MultiMeshInstance3D.new()
	vis.multimesh = _rendered
	vis.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(vis)

func _sync_panel(i: int) -> void:
	var cell: Dictionary = cells[i]
	var alive: bool = cell.hp>0.0
	var hidden := Vector3.ONE*0.001
	var size: Vector3 = cell.size if alive else hidden
	var basis: Basis = cell.basis
	var center: Vector3 = cell.at
	_rendered.set_instance_transform(i,Transform3D(basis.scaled_local(size),center))
	var band: Vector3 = Vector3(size.x*0.86,0.10,size.z+0.08) if alive else hidden
	_rendered.set_instance_transform(i+cells.size(),Transform3D(basis.scaled_local(band),center+Vector3.UP*size.y*0.34))
	var shift := basis*Vector3(0.8 if int(cell.variant)%2==0 else -0.8,0,1.25)
	var fallen_center := Vector3(center.x,float(cell.ground)+0.16,center.z)+shift
	var fallen_dims := hidden if alive else Vector3(1.16,0.30,0.58)
	var fallen_basis := basis*Basis(Vector3.UP,0.38-float(int(cell.variant)%3)*0.28)
	_rendered.set_instance_transform(i+2*cells.size(),Transform3D(fallen_basis.scaled_local(fallen_dims),fallen_center))

func damage_at(amount: float,point: Vector3,radius: float=0.0,tier: int=-1) -> bool:
	if amount<=0.0 or cells.is_empty():
		return false
	var local := to_local(point)
	var closest := -1
	var distance := INF
	for i in cells.size():
		var c: Dictionary = cells[i]
		if float(c.hp)<=0.0:
			continue
		var gap := _gap(c,local)
		if gap<distance:
			distance = gap
			closest = i
	if closest<0 or distance>maxf(0.20,radius):
		return false
	var blast_radius := 0.0 if tier<=0 else maxf(radius,float([0.,0.45,0.72,1.5][clampi(tier,0,3)]))
	var affected := false
	for i in cells.size():
		var c: Dictionary = cells[i]
		if float(c.hp)<=0.0:
			continue
		var gap := _gap(c,local)
		if i==closest:
			var damage := amount if tier<2 else maxf(amount,HP)
			_impact(i,damage)
			affected = true
		elif blast_radius>0.0 and gap<=blast_radius:
			_impact(i,amount*0.52*(1.0-gap/blast_radius))
			affected = true
	return affected

func blast_at(point: Vector3,radius: float,amount: float) -> int:
	var local := to_local(point)
	if not AABB(_min,_max-_min).grow(radius).has_point(local):
		return 0
	var before := wall_count
	for i in cells.size():
		var c: Dictionary = cells[i]
		if float(c.hp)<=0.0:
			continue
		var gap := _gap(c,local)
		if gap<radius:
			_impact(i,amount*(1.0-gap/radius))
	return before-wall_count

func _gap(cell: Dictionary,p: Vector3) -> float:
	var center: Vector3 = cell.at
	var basis: Basis = cell.basis
	var extent: Vector3 = cell.size*0.5
	return ((basis.transposed()*(p-center)).abs()-extent).max(Vector3.ZERO).length()

func _impact(index: int,amount: float) -> void:
	var cell: Dictionary = cells[index]
	var h := maxf(0.0,float(cell.hp)-amount)
	cell.hp = h
	_persist[cell.id] = h
	if h<=0.0:
		wall_count -= 1
		cell.shape.set_deferred(&"disabled",true)
		_sync_panel(index)
