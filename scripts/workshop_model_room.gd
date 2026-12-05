extends "res://scripts/surface_workshop.gd"
## Each specimen has a permanent plinth in the walkable gallery. Only nearby
## payloads are live; distant nameplates still mark their fixed places.
const Gallery = preload("res://scripts/workshop_model_gallery.gd")
const ROOM_ORIGIN := Vector3(0,840,320)
const HALF_WIDTH := 9.4
const BACK := 12.0
const ROOF := 5.5
const ROW_SPACING := 4.8
const CASE_REACH := 3.9
const LOAD_RADIUS := 12.5
const MAX_VISIBLE := 8
const CASE_COLORS := [Color("#63c0d6"),Color("#e8a378"),Color("#88deb3"),Color("#b5b1de"),Color("#e9c486")]
var _factory: CanvasLayer
var _mounts: Array[Node3D] = []
var _positions: Array[Vector3] = []
var _sections: Array[float] = []
var _payloads: Dictionary = {}
var _active_id := -1
var _front := -16.0

func _ready() -> void:
	position = ROOM_ORIGIN
	build()

func _exit_tree() -> void:
	if is_instance_valid(_factory):
		_factory.free()

func workshop_context() -> String:
	return "Surface Workshop / Models"

func entry_position() -> Vector3:
	return to_global(Vector3(0,.12,9.8))

func contains_position(world_position: Vector3) -> bool:
	var p := to_local(world_position)
	return absf(p.x)<HALF_WIDTH and p.z>_front and p.z<BACK and p.y>=-.15 and p.y<ROOF

func surface_id_at(_world_position: Vector3) -> int:
	return -1

func build() -> void:
	if _built:
		return
	_built = true
	_factory = Gallery.new()
	_factory._build_catalog()
	var pose_reference := Camera3D.new()
	pose_reference.name = "InspectionPoseReference"
	add_child(pose_reference)
	_factory._camera = pose_reference
	_positions.resize(_factory.catalog.size())
	var z_cursor := 5.2
	for group in Gallery.GROUPS.size():
		_sections.append(z_cursor+2.2)
		var slot := 0
		for id in _factory.catalog.size():
			if int(_factory.catalog[id].group)!=group:
				continue
			_positions[id] = Vector3(-4.65 if slot%2==0 else 4.65,0,z_cursor-floorf(slot*.5)*ROW_SPACING)
			slot += 1
		z_cursor -= ceilf(slot*.5)*ROW_SPACING+2.4
	_front = z_cursor+1.0
	var steel := _paint(Color("#435561"),.49)
	steel.metallic = .72
	var shell := _paint(Color("#222f39"),.74)
	var tread := _paint(Color("#38444b"),.88)
	var brass := _paint(Color("#b58250"),.51)
	brass.metallic = .58
	var mist := _paint(Color("#9ec8cc"),.55)
	mist.emission_enabled = true
	mist.emission = Color("#8bcbd1")
	mist.emission_energy_multiplier = .66
	var deck_mid := (_front+BACK)*.5
	var depth := BACK-_front
	_box(Vector3(0,-.23,deck_mid),Vector3(HALF_WIDTH*2,.46,depth),tread,"Deck",true)
	_box(Vector3(0,ROOF+.15,deck_mid),Vector3(HALF_WIDTH*2,.3,depth),shell,"Roof",true)
	for side: float in [-1.0,1.0]:
		_box(Vector3(side*(HALF_WIDTH+.16),ROOF*.5,deck_mid),Vector3(.32,ROOF,depth+.64),shell,"SideWall",true)
		_box(Vector3(0,ROOF*.5,BACK+.16 if side>0 else _front-.16),Vector3(HALF_WIDTH*2,ROOF,.32),shell,"EndWall",true)
		_box(Vector3(side*1.28,.008,deck_mid),Vector3(.042,.012,depth-.7),brass,"WalkwayInlay")
		_box(Vector3(side*HALF_WIDTH*.98,.21,deck_mid),Vector3(.14,.28,depth),steel,"WallSill")
	for band in ceili(depth/8.6):
		var z: float = BACK-3.8-float(band)*8.6
		_box(Vector3(0,ROOF-.24,z),Vector3(HALF_WIDTH*2,.28,.64),steel,"SteelHeader")
		_box(Vector3(0,ROOF-.38,z),Vector3(HALF_WIDTH*1.76,.037,.13),mist,"RecessedLight")
		var fill := OmniLight3D.new()
		fill.position = Vector3(0,ROOF-.6,z)
		fill.light_color = Color("#d1e5f3")
		fill.light_energy = .76
		fill.omni_range = 11.0
		add_child(fill)
	_cloth_label("SURFACE WORKSHOP / MODELS",Vector3(0,4.05,7.5),Color("#ffc890"),.016,21.0)
	_cloth_label("WALK THE FIVE GALLERIES",Vector3(0,3.58,7.5),Color("#cee4e7"),.009,16.0)
	var exit_sign := _cloth_label("PAUSE TO RETURN",Vector3(0,2.9,11.72),Color("#c7dfe6"),.009,14.0)
	exit_sign.rotate_y(PI)
	var accents: Array[StandardMaterial3D] = []
	var shelves: Array[Vector3] = []
	var tops: Array[Vector3] = []
	var strips: Array[Array] = [[],[],[],[],[]]
	for group in Gallery.GROUPS.size():
		var light := _paint(CASE_COLORS[group],.58)
		light.emission_enabled = true
		light.emission = CASE_COLORS[group]
		light.emission_energy_multiplier = .74
		accents.append(light)
		_cloth_label(Gallery.GROUPS[group].to_upper(),Vector3(0,3.6,_sections[group]),
			CASE_COLORS[group],.012,18.0)
	for id in _positions.size():
		var row: Dictionary = _factory.catalog[id]
		var base: Vector3 = _positions[id]
		var group := int(row.group)
		var shelf := base+Vector3(0,.33,0)
		shelves.append(shelf)
		tops.append(base+Vector3(0,.67,0))
		strips[group].append(base+Vector3(0,.58,.885))
		_body_with_box(shelf,Vector3(2.56,.66,1.74),"InspectionPlinth%dBody"%id)
		# Separate face normals keep the names readable when returning up
		# either aisle, instead of showing text mirrored through its back.
		var title := String(row.title).to_upper()
		_cloth_label(title,base+Vector3(0,2.9,.12),CASE_COLORS[group],.007,10.0)
		var return_label := _cloth_label(title,base+Vector3(0,2.9,-.12),CASE_COLORS[group],.007,10.0)
		return_label.rotate_y(PI)
		var mount := Node3D.new()
		mount.name = "DisplayTurntable%d"%id
		add_child(mount)
		mount.position = base+Vector3(0,.73,0)
		_mounts.append(mount)
	_display_batch(shelves,Vector3(2.56,.66,1.74),steel,"InspectionPlinths")
	_display_batch(tops,Vector3(2.63,.08,1.80),shell,"TurntableTops")
	for group in accents.size():
		_display_batch(strips[group],Vector3(2.38,.055,.025),accents[group],"CaseChannels%d"%group)

func _display_batch(positions: Array, size: Vector3, material: Material, title: String) -> void:
	if positions.is_empty():
		return
	var box := BoxMesh.new()
	box.size = size
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = box
	batch.instance_count = positions.size()
	for i in positions.size():
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,positions[i]))
	var view := MultiMeshInstance3D.new()
	view.name = title
	view.multimesh = batch
	view.material_override = material
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)

func active_title() -> String:
	return String(_factory.catalog[_active_id].title) if _active_id>=0 else ""

func update_case(world_position: Vector3) -> void:
	var at := to_local(world_position)
	var close: Array[Vector2] = []
	for id in _positions.size():
		var base: Vector3 = _positions[id]
		var distance := Vector2(base.x-at.x,base.z-at.z).length_squared()
		if distance<LOAD_RADIUS*LOAD_RADIUS:
			close.append(Vector2(distance,id))
	close.sort_custom(func(a: Vector2,b: Vector2) -> bool:
		return a.x<b.x if not is_equal_approx(a.x,b.x) else a.y<b.y)
	close.resize(mini(close.size(),MAX_VISIBLE))
	_active_id = int(close[0].y) if not close.is_empty() and close[0].x<CASE_REACH*CASE_REACH else -1
	var keep := {}
	for item in close:
		keep[int(item.y)] = true
	for id: int in _payloads.keys():
		if not keep.has(id):
			var evicted: Node3D = _payloads[id]
			evicted.get_parent().remove_child(evicted)
			evicted.queue_free()
			_payloads.erase(id)
	# Limit costly factory work to one new model per update/frame. The closest
	# plinth is always the priority, including after a teleport or fast move.
	for item in close:
		var id := int(item.y)
		if not _payloads.has(id):
			_build_specimen(id)
			break

func _build_specimen(id: int) -> void:
	var specimen := Node3D.new()
	specimen.name = "Model_"+String(_factory.catalog[id].id)
	_mounts[id].add_child(specimen)
	_payloads[id] = specimen
	var content := Node3D.new()
	specimen.add_child(content)
	var row: Dictionary = _factory.catalog[id]
	_factory._build_asset(content,row.source,row.variant)
	var bounds: AABB = _factory._bounds(content,Transform3D.IDENTITY)
	if bounds.has_volume():
		var fit := minf(2.25/maxf(bounds.size.x,.001),minf(1.97/maxf(bounds.size.y,.001),1.51/maxf(bounds.size.z,.001)))
		fit = minf(fit,2.25)
		var center := bounds.get_center()
		content.scale = Vector3.ONE*fit
		content.position = Vector3(-center.x,-bounds.position.y,-center.z)*fit
