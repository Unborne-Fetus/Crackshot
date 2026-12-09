extends "res://scripts/surface_workshop.gd"

## Every specimen is visible as baked geometry from arrival. Nearby
## originals replace their baked views; heavy payloads remain bounded.
const Upper := preload("res://scripts/workshop_infrastructure_floor.gd")
const INFRASTRUCTURE := 4
const SOUTH := 2
const EAST := 1
const WEST := 3
const WALK_GUIDE_OFFSET := 1.32
const LINK_LENGTH := 8.0
const Materials := preload("res://scripts/surface_workshop.gd")
var include_materials := false
var materials_gallery: Node3D
const Carry := preload("res://scripts/workshop_specimen_carry.gd")
const Gallery = preload("res://scripts/workshop_model_gallery.gd")
const DisplayScale := preload("res://scripts/workshop_display_scale.gd")
const Marshal := preload("res://scripts/bronze_marshal.gd")
const PreviewBake := preload("res://scripts/workshop_preview_bake.gd")
const DISTANT_SPECIMENS := "res://assets/workshop_specimens.res"
const FRIENDLY_FRONTIER := preload("res://scripts/friendly_frontier.gd")
const BASIN_RELIEF_FINISH := preload("res://shaders/workshop_basin_relief.gdshader")
const ROOM_ORIGIN := Vector3(0,840,320)
const HALF_WIDTH := 6.2
const ARRIVAL := Vector3(-3.6,.12,3.9)
const AXES := [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]
const WINGS := [[0],[1],[3,4],[2]]
const WING_LABELS := ["NORTH / FIELD GEAR","EAST / HOSTILES & DUMMIES","SOUTH / PLANTS & UPPER INFRASTRUCTURE","WEST / WILDLIFE"]
const ROOF := 6.3
const ROW_SPACING := 4.8
const CASE_REACH := 3.9
const LOAD_RADIUS := 12.5
const FACING_LOAD_RADIUS := 400.0
const CAMERA_FAR := 1000.0
const DISTANT_INSPECTION_START := 39.0
const IMMEDIATE_SHELL := 4.0
const IMMEDIATE_LOAD_BUDGET := 3
const DETAIL_FOCUS_MIN := .63
# cos(1 degree): a tiny stable heading deadband for streamed exhibits.
const DETAIL_HEADING_DOT := .999847695
const MAX_VISIBLE := 40
const MAP_SAMPLES := 73
const FRONTIER_MAP_SAMPLES := 97
const MODEL_SPAN := 2.94
const SPECIMEN_SIZE_RANGE := 3.8
const SPECIMEN_NAME_RANGE := 5.5
const SPECIMEN_NAME_Y := .43
const SPECIMEN_SCALE_Y := .23
const SPECIMEN_LABEL_OFFSET := .035
const SURVEY_TITLE_RANGE := 4.5
const MODEL_FLOOR := 1.071
const MODEL_RISE := .43
const MAP_ROUTE_STEP := 42.0
# Larger terrain has a coarser lattice; 72 m still renders several road
# samples per survey square without truncating the final outer highway.
const FRONTIER_MAP_ROUTE_STEP := 72.0
const MAP_ROUTE_WIDTH := .010
const MAP_ROUTE_CLEARANCE := .009
const MAP_MAX_ROUTE_STEPS := 4600
const FRONTIER_MAP_MAX_ROUTE_STEPS := 6700
const MAP_SITE_COLORS := [Color("#9aa4b3"),Color("#d4ad75"),Color("#9b8bce"),Color("#769bb6"),Color("#e85d57"),Color("#929ba2"),Color("#4faaff"),Color("#9bd7a5")]
const MAP_SITE_LEGEND := ["OUTPOST","SETTLEMENT","ANOMALY",ShipIdentity.CAPS,"COMPLETED","LOCKED RELAY","OPEN RELAY","FRIENDLY STOP"]
const CASE_COLORS := [Color("#63c0d6"),Color("#e8a378"),Color("#88deb3"),Color("#b5b1de"),Color("#e9c486")]
var _factory: CanvasLayer
var _distant: MeshLibrary
var _mounts: Array[Node3D] = []
var _static_specimens: Array[MeshInstance3D] = []
var _specimen_colliders: Array[StaticBody3D] = []
var _authored_bounds: Array[AABB] = []
var _pad_sizes: Array[Vector3] = []
var _positions: Array[Vector3] = []
var _sections: Array[Vector3] = []
var _case_wings: Array[int] = []
var _display_half_widths: Array[Vector2] = []
var _wing_depths: Array[float] = []
var terrain_source: Node3D
var waypoint_records: Array = []
var _survey_samples := MAP_SAMPLES
var _payloads: Dictionary = {}
var _specimen_observer := Vector3.INF
var _active_id := -1
var _last_planar_look := Vector2.ZERO
var _carry := Carry.new()
var _map_show_anchor:Node3D
var _map_show_bike:Node3D
var _map_show_globe:MeshInstance3D
var _map_show_bike_panels:Dictionary={}
var _map_show_origin:=Vector3.ZERO
var _map_show_beams:Array[MeshInstance3D]=[]

func _ready() -> void:
	if position.is_zero_approx():
		position = ROOM_ORIGIN
	build()

func _exit_tree() -> void:
	if is_instance_valid(_factory):
		_factory.free()

func workshop_context() -> String:
	return "Surface Workshop / Models"

func entry_position() -> Vector3:
	return to_global(ARRIVAL)

func gallery_link_at(world_position: Vector3) -> bool:
	var p := to_local(world_position)
	return is_instance_valid(materials_gallery) and p.x>=_wing_depths[EAST] \
		and p.x<=_wing_depths[EAST]+LINK_LENGTH and absf(p.z)<LINK_HALF_WIDTH and p.y>=-.15 and p.y<LINK_HEIGHT

func contains_position(world_position: Vector3) -> bool:
	var p := to_local(world_position)
	if is_instance_valid(materials_gallery) and (materials_gallery.contains_position(world_position)
		or gallery_link_at(world_position)):
		return true
	if p.y>=ROOF:
		return p.y<Upper.CEILING and absf(p.x)<HALF_WIDTH and p.z>=HALF_WIDTH and p.z<_wing_depths[SOUTH]
	if p.y<-.15:
		return false
	if absf(p.x)<HALF_WIDTH and absf(p.z)<HALF_WIDTH:
		return true
	for i in AXES.size():
		var along: float = p.dot(AXES[i])
		if along>=HALF_WIDTH and along<_wing_depths[i] and absf(p.dot(_cross_axis(i)))<HALF_WIDTH:
			return true
	return false

func _cross_axis(wing: int) -> Vector3:
	return Vector3.UP.cross(AXES[wing])

func inspect_position(id: int) -> Vector3:
	var stand := _positions[id]
	var lateral := _cross_axis(_case_wings[id])
	var pad := _pad_sizes[id]
	var approach := maxf(2.1,.47+.5*(absf(lateral.x)*pad.x+absf(lateral.z)*pad.z))
	return to_global(stand-lateral*signf(stand.dot(lateral))*approach+Vector3.UP*.1)

func materials_at(where: Vector3) -> bool:
	return is_instance_valid(materials_gallery) and materials_gallery.contains_position(where)

func surface_id_at(where: Vector3) -> int:
	return materials_gallery.surface_id_at(where) if is_instance_valid(materials_gallery) else -1

func bank_landing(bank: int) -> Vector3:
	return materials_gallery.bank_landing(bank) if is_instance_valid(materials_gallery) else super.bank_landing(bank)

func bank_at(where: Vector3) -> int:
	return materials_gallery.bank_at(where) if is_instance_valid(materials_gallery) else super.bank_at(where)

func _join_materials(shell: Material, tread: Material, brass: Material, mist: Material, sign_back: Material) -> void:
	var start := _wing_depths[EAST]
	var mid := start+LINK_LENGTH*.5
	var span := LINK_HALF_WIDTH*2.
	_box(Vector3(mid,-.23,0.),Vector3(LINK_LENGTH,.46,span),tread,"GalleryLinkDeck",true)
	_box(Vector3(mid,LINK_HEIGHT+.14,0.),Vector3(LINK_LENGTH,.28,span+.64),shell,"GalleryLinkRoof",true)
	for side: float in [-1.,1.]:
		_box(Vector3(mid,LINK_HEIGHT*.5,side*(LINK_HALF_WIDTH+.16)),Vector3(LINK_LENGTH,LINK_HEIGHT,.32),shell,"GalleryLinkWall",true)
		_box(Vector3(mid,.008,side*(LINK_HALF_WIDTH-.19)),Vector3(LINK_LENGTH,.014,.055),brass,"GalleryLinkInlay")
	_box(Vector3(mid,LINK_HEIGHT-.015,0.),Vector3(LINK_LENGTH-.42,.03,.085),mist,"GalleryLinkLight")
	_fill_light(Vector3(mid,LINK_HEIGHT-.86,0.),Color("#e5ddd0"),.73,8.0)
	_box(Vector3(start-.03,3.76,0.),Vector3(.08,.50,3.48),sign_back,"MaterialsDirectoryBack")
	var sign := _cloth_label("MATERIALS GALLERY",Vector3(start-.08,3.76,0.),Color("#ffe5bb"),.009,22.)
	sign.rotation.y = -PI*.5
	SignFit.fit(sign,Vector2(3.31,.37))
	materials_gallery = Materials.new()
	materials_gallery.name = "MaterialsGallery"
	materials_gallery.connected_gallery = true
	materials_gallery.rotation.y = -PI*.5
	materials_gallery.position = Vector3(start+LINK_LENGTH+Materials.NEAR_END,0.,0.)
	add_child(materials_gallery)

func build() -> void:
	if _built:
		return
	_built = true
	# The game and title screen never need the gallery mesh library.
	_distant = (load(DISTANT_SPECIMENS) as MeshLibrary).duplicate() as MeshLibrary
	_factory = Gallery.new()
	_factory._build_catalog()
	var pose_reference := Camera3D.new()
	pose_reference.name = "InspectionPoseReference"
	add_child(pose_reference)
	_factory._camera = pose_reference
	_positions.resize(_factory.catalog.size())
	_case_wings.resize(_positions.size())
	_sections.resize(Gallery.GROUPS.size())
	for wing in AXES.size():
		var axis: Vector3 = AXES[wing]
		var lateral := _cross_axis(wing)
		var cursor := HALF_WIDTH+3.35
		for group: int in WINGS[wing]:
			var level := Upper.HEIGHT if group==INFRASTRUCTURE else 0.0
			_sections[group] = axis*(cursor-1.9)+Vector3.UP*level
			var slot := 0
			for id in _factory.catalog.size():
				if int(_factory.catalog[id].group)!=group:
					continue
				_positions[id] = axis*(cursor+floorf(slot*.5)*ROW_SPACING)+lateral*(-3.35 if slot%2==0 else 3.35)+Vector3.UP*level
				_case_wings[id] = wing
				slot += 1
			cursor += ceilf(slot*.5)*ROW_SPACING+2.4
		_wing_depths.append(cursor-1.1)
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
	var directory_back := _paint(Color("#17232d"))
	directory_back.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var span := HALF_WIDTH*2.0
	_box(Vector3(0,-.23,0),Vector3(span,.46,span),tread,"CentralDeck",true)
	_box(Vector3(0,ROOF+.15,0),Vector3(span,.3,span),shell,"CentralRoof",true)
	_build_basin_table(steel,shell,brass)
	_carry.build(self,steel,shell,mist)
	_add_weapon_display_lighting(self)
	# Use the same physical sign finish as the two-sided wing directories.
	_box(Vector3(0,4.62,-5.71),Vector3(11.2,.80,.08),directory_back,"CentralHeaderBack")
	var central_heading:=_cloth_label("SURFACE WORKSHOP / MODELS",Vector3(0,4.62,-5.65),Color("#ffc890"),.013,18.0)
	central_heading.name="CentralHeaderCaption"
	SignFit.fit(central_heading,Vector2(10.8,.64))
	_box(Vector3(0,3.25,5.81),Vector3(11.2,.58,.08),directory_back,"MuseumExitWayfindingBack")
	# Suspend both panels from the underside of the central roof.
	# Keep the narrow supports above the text and away from the aisle.
	for side:float in [-1.0,1.0]:
		var header_top:=4.62+.80*.5
		var exit_top:=3.25+.58*.5
		_box(Vector3(side*5.24,(header_top+ROOF)*.5,-5.71),Vector3(.10,ROOF-header_top,.08),steel,"CentralHeaderHangerLeft" if side<0.0 else "CentralHeaderHangerRight")
		_box(Vector3(side*5.24,(exit_top+ROOF)*.5,5.81),Vector3(.10,ROOF-exit_top,.08),steel,"MuseumExitHangerLeft" if side<0.0 else "MuseumExitHangerRight")
	_exit_wayfinding = _cloth_label("PAUSE MENU / LEAVE WORKSHOP",Vector3(0,3.25,5.75),Color("#c7dfe6"),.007,14.0)
	_exit_wayfinding.name="MuseumExitWayfinding"
	_exit_wayfinding.rotate_y(PI)
	_exit_wayfinding_area=Vector2(10.8,.44)
	SignFit.fit(_exit_wayfinding,_exit_wayfinding_area)
	for wing in AXES.size():
		var axis: Vector3 = AXES[wing]
		var lateral := _cross_axis(wing)
		var depth := _wing_depths[wing]-HALF_WIDTH
		var along_z := absi(roundi(axis.z))==1
		var footprint := Vector3(span,.46,depth) if along_z else Vector3(depth,.46,span)
		var mid := axis*(HALF_WIDTH+depth*.5)
		_box(mid-Vector3.UP*.23,footprint,tread,"WingDeck%d"%wing,true)
		footprint.y = .30
		if wing==SOUTH:
			var deck_end := _wing_depths[wing]-Upper.SHAFT_LENGTH
			var near_end := Upper.NEAR_LIP+Upper.SHAFT_LENGTH
			var entry_length := Upper.NEAR_LIP-HALF_WIDTH
			_box(Vector3(0,ROOF+.15,HALF_WIDTH+entry_length*.5),Vector3(span,.30,entry_length),shell,"CentralAccessDeck",true)
			var side_width := HALF_WIDTH-Upper.NEAR_HALF_WIDTH
			for side: float in [-1.,1.]:
				_box(Vector3(side*(Upper.NEAR_HALF_WIDTH+side_width*.5),ROOF+.15,Upper.NEAR_LIP+Upper.SHAFT_LENGTH*.5),
					Vector3(side_width,.30,Upper.SHAFT_LENGTH),shell,"CentralAccessSideDeck",true)
			var deck_length := deck_end-near_end
			_box(Vector3(0,ROOF+.15,near_end+deck_length*.5),Vector3(span,.30,deck_length),shell,"WingRoof%d"%wing,true)
			Upper.build(self,HALF_WIDTH,_wing_depths[wing],HALF_WIDTH,shell,steel,brass,mist)
		else:
			_box(mid+Vector3.UP*(ROOF+.15),footprint,shell,"WingRoof%d"%wing,true)
		var side_wall := Vector3(.32,ROOF,depth+.33) if along_z else Vector3(depth+.33,ROOF,.32)
		var end_wall := Vector3(span+.64,ROOF,.32) if along_z else Vector3(.32,ROOF,span+.64)
		if include_materials and wing==EAST:
			var edge := _wing_depths[wing]+.16
			var pier := HALF_WIDTH+.32-LINK_HALF_WIDTH
			for side: float in [-1.,1.]:
				_box(Vector3(edge,ROOF*.5,side*(LINK_HALF_WIDTH+pier*.5)),Vector3(.32,ROOF,pier),shell,"ModelsLinkPier",true)
			_box(Vector3(edge,(ROOF+LINK_HEIGHT)*.5,0),Vector3(.32,ROOF-LINK_HEIGHT,LINK_HALF_WIDTH*2.),shell,"ModelsLinkLintel",true)
		else:
			_box(axis*(_wing_depths[wing]+.16)+Vector3.UP*ROOF*.5,end_wall,shell,"WingEnd%d"%wing,true)
		for side: float in [-1.0,1.0]:
			_box(mid+lateral*side*(HALF_WIDTH+.16)+Vector3.UP*ROOF*.5,side_wall,shell,"WingWall%d"%wing,true)
			var inlay := Vector3(.045,.013,depth-.6) if along_z else Vector3(depth-.6,.013,.045)
			_box(mid+lateral*side*WALK_GUIDE_OFFSET+Vector3.UP*.008,inlay,brass,
				"WalkwayInlay%d%s"%[wing,"Minus" if side<0.0 else "Plus"])
		for band in ceili(depth/9.2):
			var at := HALF_WIDTH+2.0+band*9.2
			if at>_wing_depths[wing]-1.0:
				break
			if wing==SOUTH and at>_wing_depths[wing]-Upper.SHAFT_LENGTH-.5:
				break
			if wing==SOUTH and at>=Upper.NEAR_LIP-.4 and at<=Upper.NEAR_LIP+Upper.SHAFT_LENGTH+.4:
				continue
			var fixture := Vector3(span,.17,.46) if along_z else Vector3(.46,.17,span)
			_box(axis*at+Vector3.UP*(ROOF-.2),fixture,steel,"GalleryHeader%d"%wing)
			_box(axis*at+Vector3.UP*(ROOF-.3),Vector3(span*.84,.04,.12) if along_z else Vector3(.12,.04,span*.84),mist,"GalleryLight%d"%wing)
			_fill_light(axis*at,Color("#d1e5f3"),.76,11.0)
		# Different information on the two faces: name the destination on
		# entry, then guide visitors back to the central map on their return.
		var directory_at := axis*(HALF_WIDTH+.10)+Vector3.UP*3.85
		var directory_size := Vector3(11.2,.64,.08) if along_z else Vector3(.08,.64,11.2)
		_box(directory_at,directory_size,directory_back,"WingDirectoryBack%d"%wing)
		var entry_label: String = "EAST / HOSTILES, DUMMIES & MATERIALS" if include_materials and wing==EAST else WING_LABELS[wing]
		var title := _cloth_label(entry_label,directory_at-axis*.05,Color("#cee4e7"),.009,22.)
		title.name="WingDirectoryEntry%d"%wing
		title.rotation.y = atan2(-axis.x,-axis.z)
		SignFit.fit(title,Vector2(HALF_WIDTH*1.75,.49))
		var return_title := _cloth_label("CENTRAL ATRIUM / BASIN MAP",directory_at+axis*.05,Color("#ffe1a9"),.009,22.)
		return_title.name="WingDirectoryReturn%d"%wing
		return_title.rotation.y=atan2(axis.x,axis.z)
		SignFit.fit(return_title,Vector2(HALF_WIDTH*1.75,.49))
	if include_materials:
		_join_materials(shell,tread,brass,mist,directory_back)
	_fill_light(Vector3.ZERO,Color("#fff0d7"),1.24,13.0)
	var shelves: Array[Vector3] = []
	var tops: Array[Vector3] = []
	var top_sizes: Array[Vector3] = []
	var plaque_positions: Array[Vector3] = []
	var plaque_sizes: Array[Vector3] = []
	# Keep the section colors in signs, without luminous strips sticking out of plinths.
	for group in Gallery.GROUPS.size():
		var axis: Vector3 = AXES[_group_wing(group)]
		var section := _cloth_label(Gallery.GROUPS[group].to_upper(),_sections[group]+Vector3.UP*3.26,
			CASE_COLORS[group],.010,15.0)
		section.rotation.y = atan2(-axis.x,-axis.z)
		SignFit.fit(section,Vector2(HALF_WIDTH*1.4,.40))
	for id in _positions.size():
		var row: Dictionary = _factory.catalog[id]
		var base: Vector3 = _positions[id]
		var group := int(row.group)
		if row.source==&"nature" and not _distant.get_item_list().has(id):
			_distant.create_item(id)
			_distant.set_item_name(id,row.id)
			_distant.set_item_mesh(id,Gallery.Nature.display_mesh(row.variant))
		if row.source==&"architecture" and not _distant.get_item_list().has(id):
			_distant.create_item(id)
			_distant.set_item_name(id,row.id)
			_distant.set_item_mesh(id,Gallery.Architecture.display_mesh(row.variant))
		if row.source==&"secondary_plant":
			if not _distant.get_item_list().has(id):
				_distant.create_item(id)
				_distant.set_item_name(id,row.id)
			# An existing library slot is not evidence its mesh is current.
			var plants := Gallery.Flora.new()
			_distant.set_item_mesh(id,plants.extra_display_mesh(row.variant))
		if not _distant.get_item_list().has(id):
			var baked := PreviewBake.build(_factory,self,row)
			if baked!=null:
				_distant.create_item(id)
				_distant.set_item_name(id,row.id)
				_distant.set_item_mesh(id,baked)
		var specimen_mesh := _distant.get_item_mesh(id)
		# The Warden exhibit's carry loop is taller than the shipped proxy.
		# Refresh only that reward display; its live asset is unchanged.
		var updated_warden: bool = row.id=="warden_rotor"
		if updated_warden or row.source in [&"cloth",&"polisher",&"commander",&"remnant",&"bike",&"dummy",&"fauna",&"canopy",&"understory"] or _is_painted_weapon_display(row) or row.source==&"turret":
			# These models have changed since the shipped static library.
			# Refresh the geometry and authored bounds together, so the
			# live representation never jumps scale when it streams in.
			var refreshed := PreviewBake.build(_factory,self,row)
			if refreshed!=null:
				specimen_mesh=refreshed
				# Keep the in-memory library and visible proxy in agreement.
				# Never overwrite the shipped resource on disk.
				_distant.set_item_mesh(id,refreshed)
			elif row.source==&"fauna" and int(row.variant)>=Gallery.FaunaSpecies.FIRST:
				# Retain a visible, current-color fallback if live baking fails.
				specimen_mesh=PreviewBake.refresh_fauna_palette(specimen_mesh,int(row.variant))
		if String(row.id) == "field_suit":
			var updated := Marshal.static_preview()
			if updated != null:
				specimen_mesh = updated
		var bounds := AABB(Vector3.ZERO,specimen_mesh.get_meta(&"authored_size",specimen_mesh.get_aabb().size))
		_authored_bounds.append(bounds)
		var aabb := specimen_mesh.get_aabb()
		var edge := aabb.position.abs().max(aabb.end.abs())
		var lateral := _cross_axis(_case_wings[id])
		var inward := -lateral*signf(base.dot(lateral))
		var quarter_turn := absf(inward.x)>.5
		_display_half_widths.append(Vector2(edge.z,edge.x) if quarter_turn else Vector2(edge.x,edge.z))
		var pad := DisplayScale.pad(bounds)
		if quarter_turn:
			pad = Vector3(pad.z,pad.y,pad.x)
		if _case_wings[id]==WEST:
			# Seat wide Wildlife cases outboard of the painted walking line.
			# Move the complete station together; preserve the exact model,
			# plinth, captions and solid geometry rather than cutting collision.
			var min_center := WALK_GUIDE_OFFSET+Gallery.PlayerHeight.BODY_RADIUS+.10+(pad.z+.07)*.5
			if absf(base.z)<min_center:
				base.z = signf(base.z)*min_center
				_positions[id] = base
		_pad_sizes.append(pad)
		var shelf := base+Vector3(0,.33,0)
		shelves.append(shelf)
		tops.append(base+Vector3(0,.67,0))
		top_sizes.append(Vector3(pad.x+.07,.08,pad.z+.06))
		_body_with_box(shelf,pad,"InspectionPlinth%dBody"%id)
		# Separate face normals keep the names readable when returning up
		# either aisle, instead of showing text mirrored through its back.
		var title := String(row.title).to_upper()
		var axis: Vector3 = AXES[_case_wings[id]]
		var face_depth := (pad.x if absf(axis.x)>.5 else pad.z)*.5
		var caption_width := (pad.z if absf(axis.x)>.5 else pad.x)-.22
		var actual_ratio := DisplayScale.ratio(bounds)
		var size_text := "1:1 / GAME SIZE" if is_equal_approx(actual_ratio,1.0) else "%d%% / REDUCED DISPLAY" % roundi(actual_ratio*100.)
		if row.source==&"dummy":
			size_text="PLAYER HEIGHT / DISPLAY"
		for side: float in [-1.,1.]:
			var normal := axis*side
			# Replace floating exhibit titles with two compact, physically mounted plaques.
			var face := base+normal*face_depth
			plaque_positions.append(face+Vector3.UP*.33+normal*.012)
			plaque_sizes.append(Vector3(.024,.48,caption_width+.10) if absf(axis.x)>.5 else Vector3(caption_width+.10,.48,.024))
			var anchor := face+Vector3.UP*SPECIMEN_NAME_Y+normal*SPECIMEN_LABEL_OFFSET
			var label := _cloth_label(title,anchor,CASE_COLORS[group],.007,SPECIMEN_NAME_RANGE)
			label.set_meta(&"specimen_name_caption",true)
			label.set_meta(&"specimen_id",id)
			label.rotation.y = atan2(normal.x,normal.z)
			SignFit.fit(label,Vector2(caption_width,.16))
			var size_label := _cloth_label(size_text,face+Vector3.UP*SPECIMEN_SCALE_Y+normal*SPECIMEN_LABEL_OFFSET,Color("#ccdbe3"),.0045,SPECIMEN_SIZE_RANGE)
			size_label.set_meta(&"specimen_scale_caption",true)
			size_label.set_meta(&"specimen_id",id)
			size_label.rotation.y = label.rotation.y
			SignFit.fit(size_label,Vector2(caption_width,.115))
		var mount := Node3D.new()
		mount.name = "DisplayTurntable%d"%id
		add_child(mount)
		mount.position = base+Vector3(0,.73,0)
		mount.rotation.y = atan2(-inward.x,-inward.z)
		_mounts.append(mount)
		var view := MeshInstance3D.new()
		view.name = "Static_"+String(row.id)
		view.mesh = specimen_mesh
		if _is_painted_weapon_display(row):
			view.layers |= WEAPON_DISPLAY_MASK
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mount.add_child(view)
		_static_specimens.append(view)
		# Keep a conservative collision envelope even when detail streams out.
		var collider := StaticBody3D.new()
		collider.name = "Specimen%dBody"%id
		collider.collision_layer = 1
		collider.collision_mask = 0
		mount.add_child(collider)
		var shape := BoxShape3D.new()
		shape.size = (bounds.size*DisplayScale.ratio(bounds)).max(Vector3(.04,.04,.04))
		var volume := CollisionShape3D.new()
		volume.shape = shape
		volume.position.y = shape.size.y*.5
		collider.add_child(volume)
		_specimen_colliders.append(collider)
	_display_batch(shelves,Vector3.ONE,steel,"InspectionPlinths",_pad_sizes)
	_display_batch(tops,Vector3.ONE,shell,"TurntableTops",top_sizes)
	_display_batch(plaque_positions,Vector3.ONE,shell,"InspectionPlaques",plaque_sizes)

func _group_wing(group: int) -> int:
	for wing in WINGS.size():
		if group in WINGS[wing]:
			return wing
	return 0

func _fill_light(at: Vector3,color: Color,energy: float,radius: float) -> void:
	var fill := OmniLight3D.new()
	fill.position = at+Vector3.UP*(ROOF-.6)
	fill.light_color = color
	fill.light_energy = energy
	fill.omni_range = radius
	add_child(fill)

func _build_basin_table(steel: Material, shell: Material, brass: Material) -> void:
	_box(Vector3(0,.48,0),Vector3(2.06,.96,1.76),shell,"BasinMapPedestal",true)
	_box(Vector3(0,.99,0),Vector3(3.24,.14,3.24),steel,"BasinMapTable",true)
	# Butt-joint the cross rails between the full-length side rails.
	# Preserve the original outer envelope while eliminating overlapping tops.
	for side: float in [-1.,1.]:
		_box(Vector3(side*1.56,1.08,0),Vector3(.045,.035,3.165),brass,"BasinMapTrimWest" if side<0.0 else "BasinMapTrimEast")
		_box(Vector3(0,1.08,side*1.56),Vector3(3.075,.035,.045),brass,"BasinMapTrimNorth" if side<0.0 else "BasinMapTrimSouth")
	var expanded: bool = is_instance_valid(terrain_source) and terrain_source.windows_expansion_enabled()
	# Put the title on a low front fascia, not over the terrain itself.
	# Seat the plaque flush against the underside and front face of the
	# table instead of leaving it detached below a recessed edge.
	_box(Vector3(0,.80,1.57),Vector3(1.94,.24,.10),shell,"BasinSurveyPlaque")
	var title_text := "BASIN + FRONTIER" if expanded else "ASHFALL BASIN"
	var title := _cloth_label(title_text,Vector3(0,.80,1.626),Color("#ffe1a9"),.005,SURVEY_TITLE_RANGE)
	title.name = "BasinSurveyTitle"
	SignFit.fit(title,Vector2(1.80,.17))
	# North is negative table Z, matching the actual survey transform.
	# The narrow brass rim alone cannot support the full compass glyph.
	# Seat a small dark plaque on each rail, inside the table footprint.
	const COMPASS_PLATE_Y := 1.1075
	for cardinal: Array in [["N",Vector3(0,COMPASS_PLATE_Y,-1.55)],["S",Vector3(0,COMPASS_PLATE_Y,1.55)],["W",Vector3(-1.55,COMPASS_PLATE_Y,0)],["E",Vector3(1.55,COMPASS_PLATE_Y,0)]]:
		var at: Vector3 = cardinal[1]
		_box(at,Vector3(.132,.020,.132),shell,"BasinCompassPlaque"+String(cardinal[0]))
		var letter := _cloth_label(cardinal[0],at+Vector3.UP*.015,Color("#fff0cb"),.003,5.)
		letter.name="BasinCompass"+String(cardinal[0])
		letter.rotation.x=-PI*.5
		SignFit.fit(letter,Vector2(.112,.112))
	# The near vertical rim leaves the relief and walking space unobstructed.
	# Only Windows has frontier stops; Web retains the original seven labels.
	var legend_count := MAP_SITE_LEGEND.size() if expanded else MAP_SITE_LEGEND.size()-1
	var label_width := 3.15/float(legend_count)
	for i in legend_count:
		var offset := (float(i)-(legend_count-1)*.5)*label_width
		var caption := _cloth_label(MAP_SITE_LEGEND[i],Vector3(offset,.99,1.628),MAP_SITE_COLORS[i].lightened(.23),.0025,5.)
		caption.name="BasinMapLegend%d"%i
		SignFit.fit(caption,Vector2(label_width-.03,.10))
	if not is_instance_valid(terrain_source):
		return
	# One bounded, indexed relief of the playable Basin, not a second
	# scene, nested viewport, or streaming camera. Flooded samples show
	# the visible waterline instead of painting the bottom of a lake blue.
	var bounds: Rect2 = terrain_source.map_bounds()
	_survey_samples = FRONTIER_MAP_SAMPLES if expanded else MAP_SAMPLES
	var water: float = terrain_source.WATER_LEVEL
	var elevations := PackedFloat32Array()
	var colors := PackedColorArray()
	var survey_data := PackedVector2Array()
	elevations.resize(_survey_samples*_survey_samples)
	colors.resize(elevations.size())
	survey_data.resize(elevations.size())
	var low := INF
	var high := -INF
	for row in _survey_samples:
		for col in _survey_samples:
			var point := _map_world(Vector2(col,row)/float(_survey_samples-1),bounds)
			var key: Vector2i = terrain_source._cell(point)
			var h: float = terrain_source.height_at(point)
			var index := row*_survey_samples+col
			var flooded: bool = h<water and terrain_source._water_depth(point,key)>0.0
			elevations[index] = water if flooded else h
			var ink: Color = terrain_source._ground_color(point,h,key)
			survey_data[index] = Vector2(h,ink.a)
			ink.a = 1.0
			colors[index] = Color("#315c77").lerp(Color("#76b3bd"),1.0-smoothstep(0.0,8.0,water-h)) if flooded else ink.lerp(Color("#e7cb9e"),.23 + .25*smoothstep(40.,350.,h))
			colors[index].a = 0.0 if flooded else 1.0
			low = minf(low,elevations[index])
			high = maxf(high,elevations[index])
	var span := maxf(high-low,1.0)
	var material := ShaderMaterial.new()
	material.shader = BASIN_RELIEF_FINISH
	material.set_shader_parameter(&"basin_span",bounds.size.x)
	material.set_shader_parameter(&"basin_min",bounds.position)
	material.set_shader_parameter(&"water_level",water)
	material.set_shader_parameter(&"texture_influence",.86)
	material.set_shader_parameter(&"slope_transition",.055)
	material.set_shader_parameter(&"relief_shading",.60)
	material.set_shader_parameter(&"contour_detail",.16)
	material.set_shader_parameter(&"contour_interval",80.0)
	material.set_shader_parameter(&"water_detail",.12)
	# No copies or previews of the actual texture resources. Read the IDs
	# from the live ground material and let both use the shared atlas.
	var ground_material: ShaderMaterial = terrain_source._terrain_mat
	material.set_shader_parameter(&"region_surface_ids",ground_material.get_shader_parameter(&"region_surface_ids"))
	material.set_shader_parameter(&"dry_sand_id",ground_material.get_shader_parameter(&"surface_dry_sand_id"))
	material.set_shader_parameter(&"wet_sand_id",ground_material.get_shader_parameter(&"surface_wet_sand_id"))
	var surf := SurfaceTool.new()
	surf.begin(Mesh.PRIMITIVE_TRIANGLES)
	surf.set_material(material)
	for row in _survey_samples:
		for col in _survey_samples:
			var i := row*_survey_samples+col
			var uv := Vector2(col,row)/float(_survey_samples-1)
			surf.set_color(colors[i])
			surf.set_uv(uv)
			surf.set_uv2(survey_data[i])
			surf.add_vertex(Vector3((uv.x-.5)*MODEL_SPAN,MODEL_FLOOR+(elevations[i]-low)/span*MODEL_RISE,(uv.y-.5)*MODEL_SPAN))
	for row in _survey_samples-1:
		for col in _survey_samples-1:
			var i := row*_survey_samples+col
			for index: int in [i,i+1,i+_survey_samples+1,i,i+_survey_samples+1,i+_survey_samples]:
				surf.add_index(index)
	surf.generate_normals()
	var relief := MeshInstance3D.new()
	relief.name = "BasinRelief"
	relief.set_meta(&"survey_bounds",bounds)
	relief.mesh = surf.commit()
	relief.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(relief)
	_build_relief_cross_section(relief.mesh)
	_build_basin_routes(bounds,elevations,low,span)
	_build_basin_sites(bounds,elevations,low,span)
	var hub: Vector2 = terrain_source.HUB_MAP
	var hub_uv := _map_uv(hub,bounds)
	var hub_y := _map_height_at(hub_uv,elevations,_survey_samples,low,span)
	var pin_at:=Vector3((hub_uv.x-.5)*MODEL_SPAN,hub_y+.045,(hub_uv.y-.5)*MODEL_SPAN)
	# Retain the exact surveyed point as a non-rendering reference.
	var marker:=Marker3D.new()
	marker.name="MeridianMapPin"
	add_child(marker)
	marker.position=pin_at
	_map_show_origin=pin_at
	var station:=get_node_or_null("BasinSiteMiniatures/Meridian") as MultiMeshInstance3D
	if station!=null:
		var poses:Array=station.get_meta(&"submitted_poses",[])
		if poses.size()>=5:
			_map_show_origin=(poses[0].origin+poses[4].origin)*.5
	_map_show_anchor=Node3D.new()
	_map_show_anchor.name="MeridianMapShow"
	add_child(_map_show_anchor)
	_map_show_anchor.position=_map_show_origin+Vector3.UP*.041
	_map_show_anchor.hide()

# Use the already-authored display art, never the full show controller,
# emitters, colliders or giant landmark projection on the tabletop.
func _build_map_show_bike() -> void:
	var source:=load("res://art/meridian/kickstart_chopper.glb") as PackedScene
	if source==null:
		return
	var model:=source.instantiate() as Node3D
	if model==null:
		return
	var bounds:=AABB()
	var first:=true
	for child:Node in model.find_children("*","MeshInstance3D",true,false):
		var part:=child as MeshInstance3D
		if part.mesh==null:
			continue
		var pose:=part.transform
		var ancestor:=part.get_parent() as Node3D
		while ancestor!=null and ancestor!=model:
			pose=ancestor.transform*pose
			ancestor=ancestor.get_parent() as Node3D
		pose=model.transform*pose
		var area:=pose*part.get_aabb()
		bounds=area if first else bounds.merge(area)
		first=false
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_map_show_bike_panels[String(part.name)]=part
	if first or bounds.size.length()<.001:
		model.free()
		return
	_map_show_bike=Node3D.new()
	_map_show_bike.name="MiniatureKickstart"
	_map_show_anchor.add_child(_map_show_bike)
	var factor:=.20/maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z))
	_map_show_bike.add_child(model)
	# Preserve imported root orientation; normalize the measured model bounds.
	model.transform=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*factor),-bounds.get_center()*factor)*model.transform

func _build_map_show_globe(source:MeshInstance3D) -> void:
	_map_show_globe=MeshInstance3D.new()
	_map_show_globe.name="MiniatureYMCA"
	# Share the immutable folding mesh, but never its world projection finish.
	_map_show_globe.mesh=source.mesh
	var finish:ShaderMaterial=(source.material_override as ShaderMaterial).duplicate()
	finish.set_shader_parameter(&"landmark_deployed",0.0)
	finish.set_shader_parameter(&"ball_view_far",0.0)
	finish.set_shader_parameter(&"surface_detail",.25)
	_map_show_globe.material_override=finish
	_map_show_globe.scale=Vector3.ONE*(.075/float(finish.get_shader_parameter(&"shell_radius")))
	_map_show_globe.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_map_show_anchor.add_child(_map_show_globe)

func _sync_map_spotlights(hub:Node3D) -> void:
	var strength:float=hub._party_strength
	if strength>0.0 and _map_show_beams.is_empty():
		var cone:=CylinderMesh.new()
		cone.bottom_radius=.001
		cone.top_radius=.012
		cone.height=.14
		cone.radial_segments=8
		for i in hub._party_beam_heads.size():
			var beam:=MeshInstance3D.new()
			beam.name="MiniatureSpotlight"+str(i)
			beam.mesh=cone
			var tint:=StandardMaterial3D.new()
			tint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			tint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			beam.material_override=tint
			beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(beam)
			_map_show_beams.append(beam)
	for i in _map_show_beams.size():
		var beam:=_map_show_beams[i]
		beam.visible=strength>0.0
		if not beam.visible:
			continue
		var head:MeshInstance3D=hub._party_beam_heads[i]
		var at:Vector3=hub._party_beam_origins[i]
		beam.basis=head.basis
		beam.position=_map_show_origin+Vector3(at.x*.00063,.025,at.z*.00063)+beam.basis.y*.07
		var tint:Color=hub._party_tint(hub._rainbow_phase+float(i)/6.0,.86)
		tint.a=.28*strength
		(beam.material_override as StandardMaterial3D).albedo_color=tint

# Observe the actual world show after its update; no independent clock,
# extra full-size show controller, lights, physics or projection effects.
func update_map_show(hub:Node3D) -> void:
	if not is_instance_valid(_map_show_anchor) or not is_instance_valid(hub):
		return
	var source_globe:MeshInstance3D=hub._party_ball
	var source_bike:Node3D=hub._kickstart_chopper
	var show_globe:=is_instance_valid(source_globe) and source_globe.visible
	var show_bike:=is_instance_valid(source_bike) and source_bike.visible
	if show_globe and not is_instance_valid(_map_show_globe):
		_build_map_show_globe(source_globe)
	if show_bike and not is_instance_valid(_map_show_bike):
		_build_map_show_bike()
	if is_instance_valid(_map_show_globe):
		_map_show_globe.visible=show_globe
		if show_globe:
			var finish:=_map_show_globe.material_override as ShaderMaterial
			finish.set_shader_parameter(&"unfold",hub._party_ball_unfold)
			finish.set_shader_parameter(&"palette_phase",hub._rainbow_phase)
			_map_show_globe.rotation=source_globe.rotation
			_map_show_globe.position.y=(source_globe.position.y-(hub.TRACK_Y-.52))*.000234375
	if is_instance_valid(_map_show_bike):
		_map_show_bike.visible=show_bike
		if show_bike:
			for source_panel:MeshInstance3D in source_bike.panels:
				var miniature:MeshInstance3D=_map_show_bike_panels.get(String(source_panel.name))
				if is_instance_valid(miniature):
					miniature.transform=source_panel.transform
			_map_show_bike.rotation=source_bike.model.rotation
			_map_show_bike.position.y=(source_bike.position.y-(hub.TRACK_Y-.52))*.000234375
	_map_show_anchor.visible=show_globe or show_bike
	_sync_map_spotlights(hub)

## Miniatures use the live POI coordinates and surveyed fortress footprint.
## Small settlements and anomalies are deliberately enlarged symbols; no
## second terrain scene, physics bodies, AI or per-building draw calls.
# Close the raised miniature at the actual perimeter samples. The tabletop
# is already solid; this is a small display-only cross-section, not terrain.
func _build_relief_cross_section(top: Mesh) -> void:
	var arrays := top.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var pigments: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var n := _survey_samples
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo=true
	finish.roughness=.87
	surface.set_material(finish)
	for edge in 4:
		for step in range(n-1):
			var a := 0
			var b := 0
			match edge:
				0:
					a=step
					b=step+1
				1:
					a=step*n+n-1
					b=(step+1)*n+n-1
				2:
					a=n*n-1-step
					b=a-1
				3:
					a=(n-1-step)*n
					b=a-n
			var p := vertices[a]
			var q := vertices[b]
			var pb := Vector3(p.x,1.06,p.z)
			var qb := Vector3(q.x,1.06,q.z)
			var ca := pigments[a].lerp(Color("#60574e"),.62)
			var cb := pigments[b].lerp(Color("#60574e"),.62)
			ca.a=1.0
			cb.a=1.0
			# Side face, continuous from the sampled edge to the table top.
			var bottom := Color("#45413e")
			var points: Array[Vector3] = [p,pb,q,q,pb,qb]
			var shades: Array[Color] = [ca,bottom,cb,cb,bottom,bottom]
			for i in points.size():
				surface.set_color(shades[i])
				surface.add_vertex(points[i])
	surface.generate_normals()
	var edge_mesh := MeshInstance3D.new()
	edge_mesh.name="BasinReliefCrossSection"
	edge_mesh.mesh=surface.commit()
	edge_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(edge_mesh)

func _build_basin_sites(bounds: Rect2,elevations: PackedFloat32Array,low: float,span: float) -> void:
	var groups: Array = [[],[],[],[],[],[],[],[]]
	var locations: Array[Vector2] = []
	var completed: Array[int] = []
	var fort_span: float = terrain_source.FORT_SIDE/bounds.size.x*MODEL_SPAN
	var fort_rows: Dictionary = {}
	var fort_tints: Array[Color] = []
	# The world has already indexed the real simplified exterior geometry.
	# Reuse this snapshot instead of constructing any duplicate district.
	for bin: Array in terrain_source._proxy_bins.values():
		for row: Array in bin:
			if int(row[2]) in [7,8] and bounds.has_point(row[0]):
				var site_id: int = row[1]
				if not fort_rows.has(site_id):
					fort_rows[site_id]=[]
				fort_rows[site_id].append(row)
	for id in terrain_source.POIS.size():
		var site: Array = terrain_source.POIS[id]
		var at: Vector2 = terrain_source.site_map(id)
		var uv := _map_uv(at,bounds)
		locations.append(at)
		var pos := _map_route_vertex(uv,elevations,low,span)
		pos.y -= MAP_ROUTE_CLEARANCE
		match String(site[2]):
			"outpost":
				# Real exterior masses at survey scale. The relief's vertical
				# scale is intentionally emphasized, just like the terrain.
				var horizontal:=MODEL_SPAN/bounds.size.x
				var vertical:=maxf(MODEL_RISE/span,horizontal*2.0)
				var rows: Array = fort_rows.get(id,[])
				for row: Array in rows:
					var point: Vector2 = row[0]
					var spec: Vector4 = row[3]
					var ground:=_map_route_vertex(_map_uv(point,bounds),elevations,low,span)-Vector3.UP*MAP_ROUTE_CLEARANCE
					var base_height: float = row[5]
					if is_finite(base_height):
						ground.y+=maxf(0.0,base_height-terrain_source.height_at(point))*vertical
					var size:=Vector3(spec.x*horizontal,spec.y*vertical,spec.z*horizontal)
					var pose:=Transform3D(Basis(Vector3.UP,spec.w).scaled_local(size),ground+Vector3.UP*size.y*.5)
					groups[0].append(pose)
					var tint: Color = row[4] if int(row[2])==7 else Color("#697782")
					fort_tints.append(tint.lerp(MAP_SITE_COLORS[0],.28))
				# Guard against a future sparse terrain source missing skyline
				# records: preserve a readable footprint as the fallback.
				if rows.is_empty():
					var half:=fort_span*.5
					for side:float in [-1.,1.]:
						_map_site_box(groups[0],pos+Vector3(side*half,0,0),Vector3(.004,.028,fort_span))
						_map_site_box(groups[0],pos+Vector3(0,0,side*half),Vector3(fort_span,.028,.004))
						fort_tints.append(MAP_SITE_COLORS[0])
						fort_tints.append(MAP_SITE_COLORS[0])
				# Read only existing campaign completion state. A small red
				# sword-shaped map icon sits on the miniature's center tower.
				if terrain_source._defeated.get("%d:0"%[terrain_source.COMMANDER_ID+id],false):
					completed.append(id)
					var icon := pos+Vector3.UP*.064
					_map_site_box(groups[4],icon,Vector3(.012,.068,.008))
					_map_site_box(groups[4],icon+Vector3.UP*.056,Vector3(.043,.009,.012))
					_map_site_box(groups[4],icon+Vector3.UP*.065,Vector3(.010,.022,.010))
			"village":
				for i in 3:
					var offset := Vector3((i-1)*.017,0,.009 if i==1 else -.010)
					_map_site_box(groups[1],pos+offset,Vector3(.012,.022+.006*(i%2),.016))
			"anomaly":
				for i in 3:
					var angle := TAU*float(i)/3.0
					var offset := Vector3(cos(angle),0,sin(angle))*.011
					_map_site_box(groups[2],pos+offset,Vector3(.008,.024+.008*i,.008))
			"base":
				# A readable scale-model of the current twin-keel station.
				# Keep its entire footprint inside the Web relief border.
				var center:=pos
				center.z=clampf(center.z,-MODEL_SPAN*.5+.105,MODEL_SPAN*.5-.09)
				center.x=clampf(center.x,-MODEL_SPAN*.5+.09,MODEL_SPAN*.5-.09)
				_add_meridian_map_shape(groups[3],center)
	# Read-only relay snapshot uses the actual tower locations.
	var locked_ids: Array[StringName] = []
	var open_ids: Array[StringName] = []
	for record: Dictionary in waypoint_records:
		if not bounds.grow(.01).has_point(record.map):
			continue
		var relay_uv := _map_uv(record.map,bounds)
		var relay_pos := _map_route_vertex(relay_uv,elevations,low,span)
		relay_pos.y-=MAP_ROUTE_CLEARANCE
		var unlocked: bool = record.unlocked
		_map_site_box(groups[6 if unlocked else 5],relay_pos,Vector3(.015,.105+.0015*float(record.floors),.015))
		if unlocked:
			open_ids.append(record.id)
		else:
			locked_ids.append(record.id)
	# A trio of green volumes marks genuine inhabited sites. Read the
	# same catalogue as the Atlas and streaming terrain, never extra actors.
	var friendly_sites: Dictionary = {}
	if terrain_source.windows_expansion_enabled():
		for site: Dictionary in FRIENDLY_FRONTIER.sites():
			var at: Vector2 = site.position
			if not bounds.has_point(at):
				continue
			var stop := _map_route_vertex(_map_uv(at,bounds),elevations,low,span)
			stop.y-=MAP_ROUTE_CLEARANCE
			friendly_sites[StringName(site.id)] = at
			_map_site_box(groups[7],stop,Vector3(.026,.035,.022))
			_map_site_box(groups[7],stop+Vector3(-.021,0,.009),Vector3(.012,.019,.016))
			_map_site_box(groups[7],stop+Vector3(.021,0,.009),Vector3(.012,.019,.016))
	var colors := MAP_SITE_COLORS
	var holder := Node3D.new()
	holder.name="BasinSiteMiniatures"
	holder.set_meta(&"survey_positions",locations)
	holder.set_meta(&"completed_outposts",completed)
	holder.set_meta(&"locked_relays",locked_ids)
	holder.set_meta(&"open_relays",open_ids)
	holder.set_meta(&"friendly_stops",friendly_sites)
	add_child(holder)
	for i in groups.size():
		var poses: Array = groups[i]
		if poses.is_empty():
			continue
		var cube := BoxMesh.new()
		cube.size=Vector3.ONE
		var marker_finish := _paint(Color.WHITE if i==0 else colors[i],.73)
		if i==0:
			marker_finish.vertex_color_use_as_albedo=true
		# Waypoint state and friendly-stop colors stay distinct in the hall.
		# No lights, shadows or extra draw calls are added.
		if i>=5:
			marker_finish.emission_enabled=true
			marker_finish.emission=colors[i]
			marker_finish.emission_energy_multiplier=.45
		cube.material=marker_finish
		var mm := MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=i==0
		mm.mesh=cube
		mm.instance_count=poses.size()
		for j in poses.size():
			mm.set_instance_transform(j,poses[j])
			if i==0:
				mm.set_instance_color(j,fort_tints[j])
		var batch := MultiMeshInstance3D.new()
		batch.name=["Outposts","Settlements","Anomalies","Meridian","CompletedOutposts","LockedRelays","OpenRelays","FriendlyStops"][i]
		batch.multimesh=mm
		if i==0 or i==3 or i>=5:
			# The exact submitted instance poses are also available to the
			# headless survey regression (the dummy renderer has no GPU buffer).
			batch.set_meta(&"submitted_poses",poses.duplicate())
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(batch)

# Geometry is deliberately magnified like the other map icons. The
# two separated hulls, covered bridge, raised ring and port lift follow
# the real station's plan. No additional scene or draw batch is needed.
func _add_meridian_map_shape(poses:Array,center:Vector3) -> void:
	for side:float in [-1.0,1.0]:
		var keel:=center+Vector3(side*.057,0,0)
		_map_site_box(poses,keel,Vector3(.034,.020,.118))
		_map_site_box(poses,keel+Vector3(0,0,-.067),Vector3(.025,.020,.016))
		_map_site_box(poses,keel+Vector3(0,0,.067),Vector3(.025,.020,.016))
		_map_site_box(poses,keel+Vector3(0,.020,-.014),Vector3(.030,.013,.080))
	_map_site_box(poses,center+Vector3(0,.012,0),Vector3(.114,.012,.014))
	_map_site_box(poses,center+Vector3(.057,.020,0),Vector3(.012,.044,.012))
	# +X is the port keel in the integrated world's rotated station.
	# Ring segments use a shared cube with tangential orientation.
	const SEGMENTS:=24
	const RADIUS:=.043
	for i in SEGMENTS:
		var angle:=TAU*float(i)/SEGMENTS
		var radial:=Vector3(cos(angle),0,sin(angle))
		var at:=center+radial*RADIUS+Vector3.UP*.041
		var tangent:=Vector3(-radial.z,0,radial.x)
		var axes:=Basis(radial,Vector3.UP,tangent)
		var length:=2.0*RADIUS*tan(PI/SEGMENTS)+.001
		poses.append(Transform3D(axes.scaled_local(Vector3(.014,.009,length)),at))

func _map_site_box(poses: Array,at: Vector3,size: Vector3) -> void:
	poses.append(Transform3D(Basis.IDENTITY.scaled(size),at+Vector3.UP*size.y*.5))

func _map_uv(point: Vector2,bounds: Rect2) -> Vector2:
	var normalized := (point-bounds.position)/bounds.size
	return Vector2(normalized.x,1.0-normalized.y)

func _map_world(uv: Vector2,bounds: Rect2) -> Vector2:
	return bounds.position+Vector2(uv.x,1.0-uv.y)*bounds.size

func _map_route_vertex(uv: Vector2, elevations: PackedFloat32Array, low: float, span: float) -> Vector3:
	var clamped := uv.clamp(Vector2.ZERO,Vector2.ONE)
	return Vector3((clamped.x-.5)*MODEL_SPAN,_map_height_at(clamped,elevations,_survey_samples,low,span)+MAP_ROUTE_CLEARANCE,(clamped.y-.5)*MODEL_SPAN)

# Each shared bend uses one bounded miter on both adjoining strips.
# Keep the survey centerline, sample spacing and indexed mesh budget intact.
func _map_route_join(route: PackedVector2Array,index: int,bounds: Rect2) -> Vector2:
	var at := _map_uv(route[index],bounds)
	var incoming := Vector2.ZERO
	var outgoing := Vector2.ZERO
	for j in range(index-1,-1,-1):
		if route[index].distance_squared_to(route[j])>=.01:
			incoming=(at-_map_uv(route[j],bounds)).normalized().orthogonal()
			break
	for j in range(index+1,route.size()):
		if route[index].distance_squared_to(route[j])>=.01:
			outgoing=(_map_uv(route[j],bounds)-at).normalized().orthogonal()
			break
	var side := incoming if incoming!=Vector2.ZERO else outgoing
	if incoming!=Vector2.ZERO and outgoing!=Vector2.ZERO:
		var combined := incoming+outgoing
		if combined.length_squared()>.0001:
			var miter := combined.normalized()
			side=miter/maxf(.60,miter.dot(incoming))
	return side*MAP_ROUTE_WIDTH*.5/MODEL_SPAN

func _build_basin_routes(bounds: Rect2,elevations: PackedFloat32Array,low: float,span: float) -> void:
	# Use the same authored/rounded courseways as the paved world. Width
	# is exaggerated like a printed map so routes are readable at 1:3400.
	var courseways: Dictionary = terrain_source._road_courseways
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Match the world's authored mineral-slate deck palette at display scale.
	# Preserve the intentionally enlarged footprint, but remove gold glow.
	var pavement := _paint(Color.WHITE,.84)
	pavement.metallic = .015
	pavement.metallic_specular = .17
	# The full-size road uses warm mineral shoulders around a slate deck.
	# Bake that cross-section into a tiny shared texture so a ribbon retains
	# its existing two vertices per station, including the joined bends.
	var profile := Gradient.new()
	profile.offsets = PackedFloat32Array([0.,.055,.12,.19,.81,.88,.945,1.])
	profile.colors = PackedColorArray([Color(.42,.287,.312),Color(.42,.287,.312),
		Color(.38,.276,.35),Color(.34,.265,.385),Color(.34,.265,.385),
		Color(.38,.276,.35),Color(.42,.287,.312),Color(.42,.287,.312)])
	var road_finish := GradientTexture2D.new()
	road_finish.gradient = profile
	road_finish.width = 64
	road_finish.height = 2
	road_finish.fill_from = Vector2.ZERO
	road_finish.fill_to = Vector2.RIGHT
	pavement.albedo_texture = road_finish
	pavement.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	pavement.texture_repeat = false
	surface.set_material(pavement)
	var emitted := 0
	var vertex_count := 0
	var expanded: bool = terrain_source.windows_expansion_enabled()
	var route_step := FRONTIER_MAP_ROUTE_STEP if expanded else MAP_ROUTE_STEP
	var route_limit := FRONTIER_MAP_MAX_ROUTE_STEPS if expanded else MAP_MAX_ROUTE_STEPS
	var gradient_scale := MODEL_RISE*float(_survey_samples-1)/(span*MODEL_SPAN)
	for route: PackedVector2Array in courseways.values():
		for i in range(1,route.size()):
			var a := route[i-1]
			var b := route[i]
			if a.distance_squared_to(b)<.01:
				continue
			var across := _map_uv(b,bounds)-_map_uv(a,bounds)
			across = across.normalized().orthogonal()*MAP_ROUTE_WIDTH*.5/MODEL_SPAN
			var steps := ceili(a.distance_to(b)/route_step)
			var budget := mini(steps,route_limit-emitted)
			var start_join := _map_route_join(route,i-1,bounds)
			var end_join := _map_route_join(route,i,bounds)
			for n in budget+1:
				var uv := _map_uv(a.lerp(b,float(n)/steps),bounds)
				var bank := start_join if n==0 else (end_join if n==steps else across)
				_add_map_route_corner(surface,uv+bank,Vector2(0.,.5),elevations,low,span,gradient_scale)
				_add_map_route_corner(surface,uv-bank,Vector2(1.,.5),elevations,low,span,gradient_scale)
			for n in budget:
				var l := vertex_count+n*2
				for index: int in [l,l+2,l+3,l,l+3,l+1]:
					surface.add_index(index)
			emitted += budget
			vertex_count += (budget+1)*2
			if emitted>=route_limit:
				break
		if emitted>=route_limit:
			break
	if emitted==0:
		return
	var routes := MeshInstance3D.new()
	routes.name = "BasinRouteInlay"
	routes.mesh = surface.commit()
	routes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(routes)

# Follow the same triangle split as the relief instead of lighting a
# hillside road as though it were horizontal. No extra mesh vertices.
func _add_map_route_corner(surface: SurfaceTool, uv: Vector2, texcoord: Vector2,
		heights: PackedFloat32Array, low: float, span: float, gradient_scale: float) -> void:
	var size := _survey_samples
	var clamped := uv.clamp(Vector2.ZERO,Vector2.ONE)
	var point := clamped*float(size-1)
	var x := mini(floori(point.x),size-2)
	var z := mini(floori(point.y),size-2)
	var tail := point-Vector2(x,z)
	var a := heights[z*size+x]
	var b := heights[z*size+x+1]
	var c := heights[(z+1)*size+x+1]
	var d := heights[(z+1)*size+x]
	var right_triangle := tail.x>=tail.y
	var gradient := Vector2(b-a,c-b) if right_triangle else Vector2(c-d,d-a)
	gradient *= gradient_scale
	var h := a+(b-a)*tail.x+(c-b)*tail.y if right_triangle else a+(c-d)*tail.x+(d-a)*tail.y
	var y := MODEL_FLOOR+clampf((h-low)/span,0.,1.)*MODEL_RISE
	surface.set_normal(Vector3(-gradient.x,1.0,-gradient.y).normalized())
	surface.set_uv(texcoord)
	surface.add_vertex(Vector3((clamped.x-.5)*MODEL_SPAN,y+MAP_ROUTE_CLEARANCE,(clamped.y-.5)*MODEL_SPAN))

func _map_height_at(uv: Vector2, heights: PackedFloat32Array, size: int, low: float, span: float) -> float:
	var point := uv.clamp(Vector2.ZERO,Vector2.ONE)*float(size-1)
	var x := mini(floori(point.x),size-2)
	var z := mini(floori(point.y),size-2)
	var tail := point-Vector2(x,z)
	var a := heights[z*size+x]
	var b := heights[z*size+x+1]
	var c := heights[(z+1)*size+x+1]
	var d := heights[(z+1)*size+x]
	var h := a+(b-a)*tail.x+(c-b)*tail.y if tail.x>=tail.y else a+(c-d)*tail.x+(d-a)*tail.y
	return MODEL_FLOOR+clampf((h-low)/span,0.,1.)*MODEL_RISE

func _display_batch(positions: Array,size: Vector3,material: Material,title: String,dimensions: Array[Vector3]=[]) -> void:
	if positions.is_empty():
		return
	var box := BoxMesh.new()
	box.size = size
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = box
	batch.instance_count = positions.size()
	for i in positions.size():
		var basis := Basis.IDENTITY if dimensions.is_empty() else Basis.from_scale(dimensions[i])
		batch.set_instance_transform(i,Transform3D(basis,positions[i]))
	var view := MultiMeshInstance3D.new()
	view.name = title
	view.multimesh = batch
	view.material_override = material
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)

func active_title() -> String:
	return String(_factory.catalog[_active_id].title) if _active_id>=0 else ""

func carry_toggle(feet: Vector3, view: Transform3D) -> void:
	_carry.toggle(self,feet,view)

func is_carrying_specimen() -> bool:
	return _carry.specimen>=0

func carry_tick(view: Transform3D) -> void:
	_carry.follow(self,view)

func carry_hint(feet: Vector3, view: Transform3D) -> String:
	return _carry.hint(self,feet,view)

func reset_carried_specimen() -> void:
	_carry.restore(self)

static func unoriented_detail_score(delta: Vector2,half_widths: Vector2) -> float:
	# Looking vertically or using a proximity-only caller must not drop a
	# nearby large specimen simply because its plinth center is far away.
	var shell := (delta.abs()-half_widths).max(Vector2.ZERO).length()
	if shell<IMMEDIATE_SHELL:
		return shell-DISTANT_INSPECTION_START
	var center_distance := delta.length_squared()
	return center_distance if center_distance<LOAD_RADIUS*LOAD_RADIUS else INF

func update_case(world_position: Vector3, world_look: Vector3 = Vector3.ZERO) -> void:
	_specimen_observer = world_position
	var at := to_local(world_position)
	var look_3d := global_basis.inverse()*world_look
	var look := Vector2(look_3d.x,look_3d.z)
	var facing := look.length_squared()>.025
	if facing:
		look = look.normalized()
		# Keep a stable heading anchor through sub-degree mouse jitter.
		# Compare to the anchor, not the previous sample, so a slow deliberate
		# turn still updates as soon as it crosses the deadband.
		if _last_planar_look.is_zero_approx() or look.dot(_last_planar_look)<DETAIL_HEADING_DOT:
			_last_planar_look = look
		look = _last_planar_look
	elif look_3d.length_squared()>.025 and not _last_planar_look.is_zero_approx():
		# A real camera looking almost vertically still has an aisle heading.
		# Preserve the same selection anchor through a jump or pitch change.
		look = _last_planar_look
		facing = true
	else:
		# Explicit Vector3.ZERO callers retain proximity-only selection and
		# reset the heading anchor before the next oriented inspection.
		_last_planar_look = Vector2.ZERO
	# The proximity caption continues to follow the nearest plinth. The
	# heavier render selection is separate: don't let stands behind the
	# camera take every slot from the specimens ahead in the same row.
	_active_id = -1
	var caption_distance := CASE_REACH*CASE_REACH
	var close: Array[Vector2] = []
	var distant_inspection := -1
	var distant_alignment := .999
	# Classify the physical deck once, not independently for every case.
	var on_upper := at.y>=ROOF and absf(at.x)<HALF_WIDTH and at.z>=HALF_WIDTH and at.z<_wing_depths[SOUTH]
	for id in _positions.size():
		if _carry.reserved(id):
			continue
		var base: Vector3 = _positions[id]
		# A jump over a plinth must not evict the entire floor.
		var case_on_upper := base.y>=ROOF
		if case_on_upper!=on_upper:
			continue
		var delta := Vector2(base.x-at.x,base.z-at.z)
		var distance := delta.length_squared()
		# Retain a tighter interaction radius than the rendering radius.
		if absf(base.y-at.y)<=2.8 and distance<caption_distance:
			_active_id = id
			caption_distance = distance
		if distance>FACING_LOAD_RADIUS*FACING_LOAD_RADIUS:
			continue
		if not facing:
			var proximity_score := unoriented_detail_score(delta,_display_half_widths[id])
			if is_finite(proximity_score):
				close.append(Vector2(proximity_score,id))
			continue
		# Large commanders and arches enter the guaranteed near zone at their
		# surface rather than only when the player reaches their plinth center.
		var shell := (delta.abs()-_display_half_widths[id]).max(Vector2.ZERO).length()
		var front := look.dot(delta.normalized())
		var focus := smoothstep(DETAIL_FOCUS_MIN,.985,front)
		# Reserve at most one non-immediate slot for a deliberately centered
		# far exhibit. Ordinary panning keeps the nearby selection stable.
		if distance>DISTANT_INSPECTION_START*DISTANT_INSPECTION_START and front>distant_alignment:
			distant_alignment = front
			distant_inspection = id
		# Every same-floor exhibit in range is eligible; focus affects priority,
		# not admission. The larger budget can therefore fill behind the view.
		var score := shell
		if shell < IMMEDIATE_SHELL:
			score -= DISTANT_INSPECTION_START
		else:
			score *= lerpf(1.12,.49,focus)
			# Mild retention dampens swaps from small mouse movements without
			# stealing a slot from a genuinely close or centered inspection.
			if _payloads.has(id):
				score -= .66
		close.append(Vector2(score,id))
	close.sort_custom(func(a: Vector2,b: Vector2) -> bool:
		return a.x<b.x if not is_equal_approx(a.x,b.x) else a.y<b.y)
	close.resize(mini(close.size(),MAX_VISIBLE-_carry.reserved_count()))
	if distant_inspection>=0 and not close.is_empty() and not close.any(func(item: Vector2): return int(item.y)==distant_inspection):
		# Negative scores are immediate shell hits and must never be evicted.
		if close[-1].x>=0.0:
			close[-1] = Vector2(close[-1].x,distant_inspection)
	var keep := {}
	for id: int in _carry.staged:
		keep[id]=true
	if _carry.specimen>=0:
		keep[_carry.specimen]=true
	for item in close:
		keep[int(item.y)] = true
	for id: int in _payloads.keys():
		if not keep.has(id):
			var evicted: Node3D = _payloads[id]
			evicted.get_parent().remove_child(evicted)
			evicted.queue_free()
			_payloads.erase(id)
			_static_specimens[id].show()
	# Fill up to three immediate neighbors on a fresh arrival. Background
	# loads remain limited to one per update and never compete with nearby
	# missing specimens. The existing resident limit still applies.
	var built := 0
	for item in close:
		var id := int(item.y)
		if _payloads.has(id):
			continue
		if item.x>=0.0 and built>0:
			break
		_build_specimen(id)
		built+=1
		if item.x>=0.0 or built>=IMMEDIATE_LOAD_BUDGET:
			break

func detail_camera_far() -> float:
	return CAMERA_FAR

func animate_previews(delta: float) -> void:
	_carry.advance_drops(self,delta)
	# Only the already-loaded detail payloads animate; the distant mesh
	# library stays static outside the forty-specimen streaming budget.
	for id: int in _payloads:
		var payload: Node3D = _payloads[id]
		if is_instance_valid(payload) and payload.get_child_count()>0:
			_preview_turntable(id,payload,delta)
			var content := payload.get_child(0) as Node3D
			if is_instance_valid(content):
				Gallery.animate_asset(content,delta)

func _preview_turntable(id: int, payload: Node3D, delta: float) -> void:
	# Cosmetic showcase rotation only; leave the plinth and collider fixed.
	if _factory.catalog[id].source!=&"turret" or payload.get_parent()!=_mounts[id] or _carry.reserved(id) or not _specimen_observer.is_finite():
		return
	var viewer := _mounts[id].to_local(_specimen_observer)
	var angle := 0.0
	if absf(viewer.y)<3.2 and viewer.z<-.05 and Vector2(viewer.x,viewer.z).length_squared()<81.0:
		angle = clampf(atan2(-viewer.x,-viewer.z),-deg_to_rad(25.0),deg_to_rad(25.0))
	payload.rotation.y = move_toward(payload.rotation.y,angle,maxf(delta,0.0)*deg_to_rad(45.0))

func tick_display_mirrors(delta: float,observer: Vector3,enabled: bool) -> void:
	for id: int in _payloads:
		if _factory.catalog[id].source!=&"bike":
			continue
		var payload: Node3D = _payloads[id]
		if is_instance_valid(payload) and payload.get_child_count()>0:
			var content := payload.get_child(0) as Node3D
			if is_instance_valid(content) and content.get_child_count()>0:
				var bike: Node3D = content.get_child(0) as Node3D
				if is_instance_valid(bike) and bike.has_method(&"tick_parked_mirrors"):
					bike.tick_parked_mirrors(delta,observer,enabled)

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
		DisplayScale.align(content,bounds)
		if _is_painted_weapon_display(row):
			_route_weapon_display(content)
		_static_specimens[id].hide()

# One fixed Workshop-only studio setup for the entire exhibit family.
# Equal direction and energy at every case, including streamed-out previews.
const WEAPON_DISPLAY_MASK := 1 << 17

static func _is_painted_weapon_display(row: Dictionary) -> bool:
	return int(row.variant) in [0,1,2,3] and row.source in [&"weapon",&"super"]

static func _route_weapon_display(content: Node3D) -> void:
	for part: MeshInstance3D in content.find_children("*","MeshInstance3D",true,false):
		# Preserve zero masks for legacy animation-only donor meshes.
		if part.layers!=0 and part.is_visible_in_tree():
			part.layers |= WEAPON_DISPLAY_MASK

static func _add_weapon_display_lighting(room: Node3D) -> void:
	var rig := Node3D.new()
	rig.name = "SharedWeaponDisplayLighting"
	room.add_child(rig)
	for sample: Array in [
		["SoftKey",Vector3(-57, -28, 0),Color("#fff5e9"),.34],
		["SoftFill",Vector3(-49, 152, 0),Color("#e6efff"),.21],
	]:
		var lamp := DirectionalLight3D.new()
		lamp.name = sample[0]
		lamp.rotation_degrees = sample[1]
		lamp.light_color = sample[2]
		lamp.light_energy = sample[3]
		lamp.light_specular = .28
		lamp.light_cull_mask = WEAPON_DISPLAY_MASK
		lamp.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		lamp.shadow_enabled = false
		rig.add_child(lamp)
