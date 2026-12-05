extends "res://scripts/surface_workshop.gd"
## Five real inspection decks. Only the current case instantiates a model,
## regardless of the size of the catalogue.
const Gallery = preload("res://scripts/workshop_model_gallery.gd")
const ROOM_ORIGIN := Vector3(0,840,320)
const HALF_WIDTH := 9.4
const BACK := 12.0
const FRONT := -16.0
const ROOF := 5.5
const STANDS := [
	Vector3(-5.6,0,5.2),Vector3(5.6,0,5.2),Vector3(-5.6,0,-4.1),
	Vector3(5.6,0,-4.1),Vector3(0,0,-11.8),
]
const CASE_COLORS := [Color("#63c0d6"),Color("#e8a378"),Color("#88deb3"),Color("#b5b1de"),Color("#e9c486")]
const CASE_REACH := 3.9
var _factory: CanvasLayer
var _mounts: Array[Node3D] = []
var _case_labels: Array[Label3D] = []
var _indices: Array[Array] = [[],[],[],[],[]]
var _selection := PackedInt32Array([0,0,0,0,0])
var _active_case := -1
var _display: Node3D
var _active_id := -1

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
	return absf(p.x)<HALF_WIDTH and p.z>FRONT and p.z<BACK and p.y>=-.15 and p.y<ROOF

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
	for id in _factory.catalog.size():
		_indices[int(_factory.catalog[id].group)].append(id)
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
	var deck_mid := (FRONT+BACK)*.5
	var depth := BACK-FRONT
	_box(Vector3(0,-.23,deck_mid),Vector3(HALF_WIDTH*2,.46,depth),tread,"Deck",true)
	_box(Vector3(0,ROOF+.15,deck_mid),Vector3(HALF_WIDTH*2,.3,depth),shell,"Roof",true)
	for side: float in [-1.0,1.0]:
		_box(Vector3(side*(HALF_WIDTH+.16),ROOF*.5,deck_mid),Vector3(.32,ROOF,depth+.64),shell,"SideWall",true)
		_box(Vector3(0,ROOF*.5,BACK+.16 if side>0 else FRONT-.16),Vector3(HALF_WIDTH*2,ROOF,.32),shell,"EndWall",true)
		_box(Vector3(side*1.28,.008,deck_mid),Vector3(.042,.012,depth-.7),brass,"WalkwayInlay")
		_box(Vector3(side*HALF_WIDTH*.98,.21,deck_mid),Vector3(.14,.28,depth),steel,"WallSill")
	for z: float in [8.2,1.4,-5.4,-12.4]:
		_box(Vector3(0,ROOF-.24,z),Vector3(HALF_WIDTH*2,.28,.64),steel,"SteelHeader")
		_box(Vector3(0,ROOF-.38,z),Vector3(HALF_WIDTH*1.76,.037,.13),mist,"RecessedLight")
		var fill := OmniLight3D.new()
		fill.position = Vector3(0,ROOF-.6,z)
		fill.light_color = Color("#d1e5f3")
		fill.light_energy = .76
		fill.omni_range = 11.0
		add_child(fill)
	_cloth_label("SURFACE WORKSHOP / MODELS",Vector3(0,4.05,7.5),Color("#ffc890"),.016,21.0)
	_cloth_label("APPROACH A CASE TO INSPECT",Vector3(0,3.58,7.5),Color("#cee4e7"),.009,16.0)
	var exit_sign := _cloth_label("PAUSE TO RETURN",Vector3(0,2.9,11.72),Color("#c7dfe6"),.009,14.0)
	exit_sign.rotate_y(PI)
	for slot in STANDS.size():
		var base: Vector3 = STANDS[slot]
		_box(base+Vector3(0,.33,0),Vector3(2.56,.66,1.74),steel,"InspectionPlinth%d"%slot,true)
		_box(base+Vector3(0,.67,0),Vector3(2.63,.08,1.80),shell,"TurntableTop")
		var light := _paint(CASE_COLORS[slot],.58)
		light.emission_enabled = true
		light.emission = CASE_COLORS[slot]
		light.emission_energy_multiplier = .74
		_box(base+Vector3(0,.58,.885),Vector3(2.38,.055,.025),light,"CaseChannel")
		_box(base+Vector3(0,.58,-.885),Vector3(2.38,.055,.025),light,"CaseChannel")
		_cloth_label(Gallery.GROUPS[slot].to_upper(),base+Vector3(0,3.42,0.08),CASE_COLORS[slot],.010,11.0)
		_case_labels.append(_cloth_label("%02d MODELS"%_indices[slot].size(),
			base+Vector3(0,2.93,0.10),Color("#dae9e9"),.007,11.0))
		var mount := Node3D.new()
		mount.name = "DisplayTurntable%d"%slot
		add_child(mount)
		mount.position = base+Vector3(0,.73,0)
		_mounts.append(mount)

func active_title() -> String:
	return String(_factory.catalog[_active_id].title) if _active_id>=0 else ""

func update_case(world_position: Vector3, advance: int=0) -> void:
	var at := to_local(world_position)
	var closest := -1
	var best := CASE_REACH*CASE_REACH
	for i in STANDS.size():
		var base: Vector3 = STANDS[i]
		var distance := Vector2(base.x-at.x,base.z-at.z).length_squared()
		if distance<best:
			closest = i
			best = distance
	if closest!=_active_case:
		if _active_case>=0:
			_case_labels[_active_case].text = "%02d MODELS"%_indices[_active_case].size()
		_active_case = closest
	if closest<0:
		_remove_display()
		return
	var index: Array = _indices[closest]
	if advance!=0:
		_selection[closest] = posmod(_selection[closest]+advance,index.size())
	var id := int(index[_selection[closest]])
	if id==_active_id:
		return
	_remove_display()
	_active_id = id
	var specimen := Node3D.new()
	specimen.name = "Model_"+String(_factory.catalog[id].id)
	_mounts[closest].add_child(specimen)
	_display = specimen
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
	_case_labels[closest].text = "%02d / %02d  •  %s"%[_selection[closest]+1,index.size(),String(row.title).to_upper()]

func _remove_display() -> void:
	if is_instance_valid(_display):
		_display.free()
	_display = null
	_active_id = -1
