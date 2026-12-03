extends RefCounted
## Shieldworks districts are built in tile-sized blocks; all solid parts are
## generated from the same poses and dimensions as the instanced architecture.
const SIDE: float = 1609.344
const EDGE: float = 12.0
const HULL := 0
const PANEL := 1
const FRAME := 2
const FLOOR := 3
const STRIPE := 4
const LAMP := 5
const SERVICE := 6
const NAMES := ["BARRACKS","MOTOR POOL","COMMAND","FIELD HOSPITAL","PUMP HOUSE","ORDNANCE LOCKER"]
const COLORS := ["#535965","#795441","#202c36","#43535b","#e8b86d","#7ee7d9","#788675"]

static var _unit_meshes: Array[BoxMesh] = []
static var _road_material: StandardMaterial3D
var _root: Node3D
var _origin: Vector2
var _terrain: Callable
var _parts: Array = [[],[],[],[],[],[],[]]
var _colliders := []
var _basis := Basis.IDENTITY
var _at := Vector3.ZERO
var _road: SurfaceTool
var _road_faces := 0
var _road_y := .11

static func build_bounds(tile_origin: Vector2, tile_extent: Vector2, center: Vector2) -> Rect2:
	var min_p := center - Vector2.ONE * (SIDE * 0.5 - EDGE)
	var max_p := center + Vector2.ONE * (SIDE * 0.5 - EDGE)
	return Rect2(tile_origin,tile_extent).intersection(Rect2(min_p,max_p-min_p))

static func spawn_points(tile_origin: Vector2, tile_extent: Vector2, center: Vector2, site_index: int) -> Array[Vector2]:
	var area := build_bounds(tile_origin,tile_extent,center)
	var result: Array[Vector2] = []
	if area.size.x<22.0 or area.size.y<22.0:
		return result
	var id := floori(tile_origin.x/128.0) * 7 + floori(tile_origin.y/128.0) * 19 + site_index
	var offset := float(posmod(id,5)-2)*1.30
	# Every candidate is on a cross-lane or in a reserved plaza; no guard
	# spawns inside a solid model even when clipped by the perimeter.
	for uv: Vector2 in [Vector2(.5,.20),Vector2(.5,.39),Vector2(.5,.61),Vector2(.5,.80),Vector2(.18,.5),Vector2(.34,.5),Vector2(.66,.5),Vector2(.82,.5)]:
		var q := area.position + area.size * uv
		if uv.x == 0.5:
			q.x += offset
		else:
			q.y += offset
		result.append(q)
	return result

func build(holder: Node3D,tile_origin: Vector2,tile_extent: Vector2,site_center: Vector2,site_index: int,ground: Callable) -> void:
	var area := build_bounds(tile_origin,tile_extent,site_center)
	if area.size.x<18.0 or area.size.y<18.0:
		return
	_origin = tile_origin
	_terrain = ground
	_root = Node3D.new()
	_root.name = "FortressDistrict"
	holder.add_child(_root)
	var kx := floori(tile_origin.x/128.0)
	var ky := floori(tile_origin.y/128.0)
	var plan := posmod(kx*5 + ky*7 + site_index*3, 11)
	var focus := area.get_center()
	_road = SurfaceTool.new()
	_road.begin(Mesh.PRIMITIVE_TRIANGLES)
	_pave(Vector2(focus.x-4.5,area.position.y),Vector2(focus.x+4.5,area.end.y),Color("#403e3c"))
	_pave(Vector2(area.position.x,focus.y-4.5),Vector2(area.end.x,focus.y+4.5),Color("#403e3c"))
	# Outer service ways stay continuous at tile joins, even on a clipped cell.
	for q: Vector2 in [Vector2(0,1),Vector2(1,0)]:
		var horizontal := q.x>0
		for edge: float in [-1.0,1.0]:
			var axis_start := area.position if edge<0.0 else area.end
			if horizontal:
				var y := axis_start.y-edge*6.5
				_pave(Vector2(area.position.x,y-3.1),Vector2(area.end.x,y+3.1),Color("#58524b"))
			else:
				var x := axis_start.x-edge*6.5
				_pave(Vector2(x-3.1,area.position.y),Vector2(x+3.1,area.end.y),Color("#58524b"))
	# The four perimeter gates have clear, aligned main streets leading to
	# the center relay even where the global tile lattice crosses them.
	var axis_x0 := maxf(area.position.x,site_center.x-10.5)
	var axis_x1 := minf(area.end.x,site_center.x+10.5)
	var axis_y0 := maxf(area.position.y,site_center.y-10.5)
	var axis_y1 := minf(area.end.y,site_center.y+10.5)
	_road_y = .19
	_pave(Vector2(axis_x0,area.position.y),Vector2(axis_x1,area.end.y),Color("#666059"))
	_road_y = .22
	_pave(Vector2(area.position.x,axis_y0),Vector2(area.end.x,axis_y1),Color("#666059"))
	if area.size.x>=70.0 and area.size.y>=70.0:
		# Quarter-blocks open inward. Plan changes room mix, yard position,
		# roofing, equipment and which cells support a usable lookout.
		for i in 4:
			var sx := -1.0 if i%2==0 else 1.0
			var sy := -1.0 if i<2 else 1.0
			var p := focus + area.size*Vector2(sx,sy)*0.247
			var kind := posmod(plan*3 + i*5, NAMES.size())
			var clearance := (p-site_center).abs()
			if clearance.x<27.0 or clearance.y<31.0:
				continue
			if i==2 and plan%3==0:
				_tower(p, sy,plan)
			elif i==(plan+1)%4:
				_workyard(p,plan)
			else:
				var width := minf(20.0 + 3.0*float(kind%3),area.size.x*.28)
				var depth := minf(14.0 + 2.0*float(plan%3),area.size.y*.235)
				_building(p,Vector2(width,depth),sy,kind,plan)
	elif area.size.x>33.0 and area.size.y>33.0:
		var stash := focus+Vector2(area.size.x*.22,area.size.y*.21)
		var dif := (stash-site_center).abs()
		if dif.x >= 15.0 and dif.y >= 15.0:
			_set_pose(stash,0.0)
			_box(Vector3(0,.7,0),Vector3(4,1.6,2.8),SERVICE)
			_box(Vector3(0,1.55,0),Vector3(4.3,.17,2.9),HULL,false)
		var anchor := focus+area.size*Vector2(-.24,-.24)
		dif = (anchor-site_center).abs()
		if area.size.x>49.0 and area.size.y>49.0 and dif.x>=27.0 and dif.y>=31.0:
			_building(anchor,Vector2(area.size.x*.27,area.size.y*.23),-1.0,plan%NAMES.size(),plan)
	# Machinery and sign paint communicate separate blocks at eye level.
	_set_pose(focus+Vector2(-8.5,8.5),0.0)
	var post_clear := (focus+Vector2(-8.5,8.5)-site_center).abs()
	if area.size.x>58.0 and area.size.y>58.0 and post_clear.x>13.0 and post_clear.y>13.0:
		_box(Vector3.ZERO+Vector3.UP*1.05,Vector3(.19,2.1,.23),FRAME)
		_box(Vector3(0,2.12,0),Vector3(2.05,.35,.14),FRAME)
		_sign(Vector3(0,2.12,.08),"BLOCK  %02d–%02d"%[posmod(kx,100),posmod(ky,100)],.013)
	_flush()

func _set_pose(map: Vector2,yaw: float,height: float=INF) -> void:
	_basis = Basis(Vector3.UP,yaw)
	var offset := map - _origin
	_at = Vector3(offset.x,float(_terrain.call(map)) if is_inf(height) else height,-offset.y)

func _sample(local: Vector3) -> float:
	var p := _at + _basis * local
	return float(_terrain.call(_origin+Vector2(p.x,-p.z)))

func _building(map: Vector2,dims: Vector2,side: float,kind: int,variant: int) -> void:
	# z+ points toward a public street regardless of which quarter this owns.
	var yaw := 0.0 if side > 0.0 else PI
	_set_pose(map,yaw)
	var w := dims.x
	var d := dims.y
	var h := 5.5 if kind in [0,2] else 4.7
	var door := 3.5 if kind==1 else 2.4
	var deck_y := maxf(_at.y,_sample(Vector3(0,0,d*.5)))+0.06
	for x: float in [-1.0,1.0]:
		for z: float in [-1.0,1.0]:
			deck_y = maxf(deck_y,_sample(Vector3(x*w*.42,0,z*d*.43))+.06)
	_at.y=deck_y
	_box(Vector3(0,-.40,0),Vector3(w,.8,d),FLOOR)
	for s: float in [-1.0,1.0]:
		_box(Vector3(s*w*.5,h*.5-.55,0),Vector3(.44,h+1.1,d),PANEL if kind in [0,5] else HULL)
		var post := Vector3(s*(w*.5-.27),h*.5-.36,d*.5-.17)
		_box(post,Vector3(.67,h+.72,.68),FRAME)
		# Front has a genuine through-door and two compartment windows.
		var span := (w-door)*.5
		var x := s*(door*.5+span*.5)
		_box(Vector3(x,.66,d*.5),Vector3(span,2.32,.44),HULL)
		_box(Vector3(x,(h+3.0)*.5,d*.5),Vector3(span,h-3.0,.44),HULL)
		for j in 3:
			_box(Vector3(s*(door*.5+span*j*.44),2.405,d*.5),Vector3(.30,1.2,.49),FRAME)
		_box(Vector3(x,1.825,d*.5+.07),Vector3(span,.14,.52),STRIPE,false)
		_box(Vector3(s*(w*.5-.48),h-.51,d*.5+.255),Vector3(.34,.12,.10),LAMP,false)
	# Opposite service doorway gives each building a second valid route.
	var rear_gap := 2.0 if kind!=5 else 2.7
	for s: float in [-1.0,1.0]:
		var span := (w-rear_gap)*.5
		_box(Vector3(s*(rear_gap*.5+span*.5),h*.5-.45,-d*.5),Vector3(span,h+.9,.42),PANEL)
	_box(Vector3(0,(h+3.1)*.5,-d*.5),Vector3(rear_gap,h-3.1,.42),FRAME)
	_box(Vector3(0,(h+3.25)*.5,d*.5),Vector3(door,h-3.25,.55),FRAME)
	_box(Vector3(0,h+.03,0),Vector3(w+.58,.35,d+.64),FRAME)
	_box(Vector3(0,h+.24,d*.23),Vector3(w-.70,.18,d*.51),PANEL,false)
	_box(Vector3(0,3.20,d*.5+.295),Vector3(door+.65,.36,.12),FRAME,false)
	_sign(Vector3(0,3.20,d*.5+.37),NAMES[kind],.016)
	for s: float in [-1.0,1.0]:
		var end_z := s*(d*.5+3.3)
		var bed_y := _sample(Vector3(0,0,end_z))-_at.y
		_ramp(Vector3(0,bed_y-.09,end_z),Vector3(0,.08,s*(d*.5-.35)),door+.78)
	for i in 3:
		var z := -d*.30 + i*d*.26
		if kind in [0,3]:
			for side_x: float in [-1.0,1.0]:
				var x := side_x*(w*.5-2.2)
				_box(Vector3(x,.28,z),Vector3(3.24,.56,1.20),FRAME)
				_box(Vector3(x,.60,z),Vector3(2.95,.18,1.08),SERVICE,false)
				_box(Vector3(x-side_x*.94,.75,z),Vector3(.60,.17,.76),HULL,false)
		else:
			_box(Vector3(-w*.5+1.6,.73,z),Vector3(2.15,1.46,1.78),SERVICE)
			_box(Vector3(-w*.5+1.61,1.49,z),Vector3(2.33,.17,1.83),FRAME,false)
			_box(Vector3(-w*.5+2.23,1.63,z),Vector3(.61,.14,.13),LAMP,false)
			_box(Vector3(w*.5-2.75,.63,z+.39),Vector3(2.4,1.26,2.14),PANEL)
	# Roof ventilation, transmitter, shallow trim and canopy create a visible skyline.
	for i in 2+(variant+kind)%2:
		var vx := (float(i)-0.5)*w*.25
		_box(Vector3(vx,h+.76,-d*.20),Vector3(3.30,1.25,2.65),SERVICE)
		_box(Vector3(vx,h+1.39,-d*.20),Vector3(3.47,.18,2.84),FRAME,false)
		for rib in 3:
			_box(Vector3(vx+(rib-1)*.68,h+1.49,-d*.20),Vector3(.48,.11,1.92),HULL,false)
	if kind==2:
		var pole := w*.32
		_box(Vector3(pole,h+2.26,-d*.28),Vector3(.65,4.13,.65),FRAME)
		_box(Vector3(pole,h+4.32,-d*.28),Vector3(2.72,.17,.39),LAMP,false)
		_box(Vector3(pole,h+2.98,-d*.28),Vector3(1.46,.51,.52),STRIPE,false)

func _tower(map: Vector2,side: float,plan: int) -> void:
	_set_pose(map,0.0 if side>0.0 else PI)
	const LAND := 4.85
	for sx: float in [-1.0,1.0]:
		for sz: float in [-1.0,1.0]:
			var p := Vector3(sx*4.05,0,sz*3.45)
			var bed := minf(-0.25,_sample(p)-_at.y-.7)
			_box(Vector3(p.x,(LAND+bed)*.5,p.z),Vector3(.64,LAND-bed,.64),FRAME)
			_box(Vector3(p.x,.35,p.z),Vector3(1.35,1.7,1.35),HULL)
	_box(Vector3(0,LAND-.29,0),Vector3(9.2,.59,8.5),FLOOR)
	_box(Vector3(0,LAND+3.55,0),Vector3(10.1,.42,9.18),PANEL)
	for s: float in [-1.0,1.0]:
		for pz: float in [-3.85,0.0,3.85]:
			_box(Vector3(s*4.14,LAND+1.65,pz),Vector3(.34,3.4,.35),FRAME)
		_box(Vector3(s*4.17,LAND+.75,0),Vector3(.31,1.5,8.19),HULL)
		_box(Vector3(s*4.18,LAND+1.55,0),Vector3(.38,.16,8.52),STRIPE,false)
		_box(Vector3(s*3.15,LAND+.57,4.02),Vector3(2.4,1.13,.26),HULL)
		_box(Vector3(s*3.85,LAND+2.65,3.75),Vector3(.32,2.1,.34),FRAME)
		_box(Vector3(s*3.85,LAND+3.06,-3.75),Vector3(.55,.22,.35),LAMP,false)
	_box(Vector3(0,LAND+.57,-4.13),Vector3(8.4,1.13,.29),HULL)
	_box(Vector3(0,LAND+7.5,-2.7),Vector3(.48,7.59,.48),FRAME)
	_box(Vector3(0,LAND+11.1,-2.7),Vector3(2.25,.27,1.0),LAMP,false)
	_box(Vector3(0,LAND+2.78,4.1),Vector3(3.24,.39,.19),FRAME,false)
	_sign(Vector3(0,LAND+2.78,4.21),"LOOKOUT  %02d"%plan,.014)
	var foot := Vector3(0,0,16.55)
	foot.y = _sample(foot)-_at.y-.1
	_ramp(foot,Vector3(0,LAND+.09,4.37),2.82)
	for side_x: float in [-1.0,1.0]:
		var low := foot+Vector3(side_x*1.65,.80,0)
		var top := Vector3(side_x*1.65,LAND+.93,4.02)
		_ramp_rail(low,top)
		_box(top+Vector3(0,-.47,0),Vector3(.22,.95,.24),FRAME)
		_box(low+Vector3(0,-.47,0),Vector3(.22,.95,.24),FRAME)

func _workyard(map: Vector2,plan: int) -> void:
	_set_pose(map,PI*.50*float(plan%4))
	for i in 3:
		var p := Vector3(0,0,float(i-1)*5.1)
		p.y = _sample(p)-_at.y
		_box(p+Vector3(0,.88,0),Vector3(8.3,1.82,3.46),HULL if i==1 else PANEL)
		_box(p+Vector3(0,1.85,0),Vector3(8.50,.25,3.60),FRAME)
		for rail: float in [-1.0,1.0]:
			_box(p+Vector3(0,1.94,rail*1.66),Vector3(8.43,.09,.14),STRIPE,false)
		_box(p+Vector3(4.22,1.56,1.31),Vector3(.14,.21,.25),LAMP,false)
		if i==1:
			_box(p+Vector3(-1.55,2.23,0),Vector3(3.50,1.36,2.83),SERVICE)
	_box(Vector3(7.3,3.3,-7.1),Vector3(.93,6.69,.93),FRAME)
	_box(Vector3(2.0,6.52,-7.10),Vector3(11.77,.57,.74),STRIPE,false)
	_box(Vector3(-3.35,5.34,-7.10),Vector3(.19,2.47,.17),FRAME,false)
	_box(Vector3(-3.35,4.05,-7.10),Vector3(.48,.32,.25),LAMP,false)

func _ramp(a: Vector3,b: Vector3,width: float) -> void:
	var delta := b-a
	var axis := Vector3(0,0,-1) if delta.z<0.0 else Vector3(0,0,1)
	var angle := -atan2(delta.y,absf(delta.z))*axis.z
	var tilt := Basis(Vector3.RIGHT,angle)
	var at := (a+b)*.5 - tilt.y*.19
	_box(at,Vector3(width,.38,delta.length()+.12),FLOOR,true,tilt)
	for side: float in [-1.0,1.0]:
		_box(at+Vector3(side*width*.5,0,0)+tilt.y*.24,Vector3(.11,.06,delta.length()),STRIPE,false,tilt)

func _ramp_rail(a: Vector3,b: Vector3) -> void:
	var delta := b-a
	var angle := -atan2(delta.y,absf(delta.z))*signf(delta.z)
	_box((a+b)*.5,Vector3(.24,.26,delta.length()),FRAME,true,Basis(Vector3.RIGHT,angle))

func _pave(a: Vector2,b: Vector2,c: Color) -> void:
	if a.x>=b.x or a.y>=b.y:
		return
	var seg_x := maxi(1,ceili((b.x-a.x)/9.0))
	var seg_y := maxi(1,ceili((b.y-a.y)/9.0))
	for j in seg_y:
		for i in seg_x:
			var nw := a+Vector2((b.x-a.x)*i/seg_x,(b.y-a.y)*j/seg_y)
			var se := a+Vector2((b.x-a.x)*(i+1)/seg_x,(b.y-a.y)*(j+1)/seg_y)
			var ne := Vector2(se.x,nw.y)
			var sw := Vector2(nw.x,se.y)
			for p: Vector2 in [nw,sw,ne,sw,se,ne]:
				var local := p-_origin
				_road.set_color(c)
				_road.add_vertex(Vector3(local.x,float(_terrain.call(p))+_road_y,-local.y))
				_road_faces += 1

func _sign(at: Vector3,words: String,pixel: float) -> void:
	var sign := Label3D.new()
	sign.position = _at+_basis*at
	sign.rotation.y = _basis.get_euler().y
	sign.text = words
	sign.pixel_size = pixel
	sign.font_size = 37
	sign.modulate = Color("#d8f2e7")
	sign.outline_size = 3
	sign.visibility_range_end = 65.0
	_root.add_child(sign)

func _box(p: Vector3,dims: Vector3,type: int,solid: bool=true,basis: Basis=Basis.IDENTITY) -> void:
	var rotated := _basis*basis
	var aligned := _at+_basis*p
	_parts[type].append(Transform3D(rotated.scaled_local(dims),aligned))
	if solid:
		_colliders.append([dims,Transform3D(rotated,aligned)])

func _flush() -> void:
	if _unit_meshes.is_empty():
		for i in COLORS.size():
			var material := StandardMaterial3D.new()
			material.albedo_color = Color(COLORS[i])
			material.roughness = .83
			if i==LAMP:
				material.emission_enabled = true
				material.emission = material.albedo_color
				material.emission_energy_multiplier = .64
			var asset := BoxMesh.new()
			asset.size = Vector3.ONE
			asset.material = material
			_unit_meshes.append(asset)
		_road_material = StandardMaterial3D.new()
		_road_material.vertex_color_use_as_albedo = true
		_road_material.roughness = 1.0
		_road_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if _road_faces>0:
		_road.generate_normals()
		var deck := MeshInstance3D.new()
		deck.name = "DistrictPaving"
		deck.mesh = _road.commit()
		deck.material_override = _road_material
		deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(deck)
	for i in COLORS.size():
		if _parts[i].is_empty():
			continue
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = _unit_meshes[i]
		mesh.instance_count = _parts[i].size()
		for n in _parts[i].size():
			mesh.set_instance_transform(n,_parts[i][n])
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = mesh
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(batch)
	var solid := StaticBody3D.new()
	solid.name = "FortressArchitecture"
	solid.collision_layer = 1
	solid.collision_mask = 0
	for part: Array in _colliders:
		var box := BoxShape3D.new()
		box.size = part[0]
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.transform = part[1]
		solid.add_child(shape)
	_root.add_child(solid)
	_root.set_meta(&"fortress_shape_count",_colliders.size())
