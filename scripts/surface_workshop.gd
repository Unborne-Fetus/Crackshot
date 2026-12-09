extends Node3D

const ShipIdentity := preload("res://scripts/ship_identity.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
## Optional enclosed test deck. Visual specimens share four small batches;
## floor and wall collisions remain separate so actual contacts identify finish.
const MASONRY := preload("res://scripts/workshop_masonry.gd")
const CATALOG_PATH := "res://scripts/surface_catalog.gd"
const SHADER_PATH := "res://shaders/surface_workshop.gdshader"
const SITE_ORIGIN := Vector3(0.0,720.0,320.0)
const ENTRY := Vector3(0.0,0.15,26.4)
const HALF_X := 23.4
const NEAR_END := 29.4
const FAR_END := -35.8
const ROOM_DEPTH := NEAR_END-FAR_END
const ROOM_CENTER_Z := (NEAR_END+FAR_END)*.5
const SHELL_TOP := 6.35
const ROW_COUNTS := [11,12,11,12,11,12,11]
const STEP_X := 3.63
const STEP_Z := 8.35
const FIRST_Z := 20.44
const PAD_SIZE := Vector3(3.18,.22,4.10)
const WALL_SIZE := Vector3(3.18,3.45,1.25)
const BANK_LANDING_Z := 3.82
const SIDE_AISLE_X := 22.15
const BANK_NAMES := ["Brick & asphalt","Cobbles & clay","Glass & lava","Steel & parquet","Rubber & sand","Roofing & stone","Experimental finishes"]
const CONTACT_SURFACE := &"crackshot_surface_id"
const FAMILY_TRIM := {
	"metals": Color("#61bde2"),"wood": Color("#d7a46b"),"terrain": Color("#93c8c7"),
	"ground": Color("#a9bd79"),"ground cover": Color("#a9bd79"),"architecture": Color("#94a9d5"),
	"roof and utility": Color("#e4bda1"),"fabric": Color("#b4a7eb"),"glass": Color("#87dad7"),
	"volcanic": Color("#ea9068"),"fabrication": Color("#e4b276"),
}

var connected_gallery := false
const LINK_HALF_WIDTH := 1.8
const LINK_HEIGHT := 3.4

var _built := false
var _museum_return_center := Vector3.INF
var _exit_wayfinding: Label3D
var _exit_wayfinding_area := Vector2.ZERO
var _catalog: Script
var _physical_count := 0
var _visual_batches: Array[MultiMeshInstance3D] = []
var _stations: Array[Dictionary] = []

func _ready() -> void:
	if position.is_zero_approx():
		position = SITE_ORIGIN
	build()

func is_carrying_specimen() -> bool:
	return false

func entry_position() -> Vector3:
	return to_global(ENTRY)

func show_elevator_wayfinding() -> void:
	if is_instance_valid(_exit_wayfinding):
		_exit_wayfinding.text = ShipIdentity.CAPS + "  /  RETURN ELEVATOR"
		SignFit.fit(_exit_wayfinding,_exit_wayfinding_area)


func open_museum_return() -> void:
	if _museum_return_center.is_finite():
		return
	# A short return alcove behind the arrival point, with the same clear
	# frame as the Atrium. Neither its entrance nor threshold has a door.
	var entry := to_local(entry_position())
	_museum_return_center = Vector3(entry.x,0.,entry.z+1.47)
	if is_instance_valid(_exit_wayfinding):
		_exit_wayfinding.text="ATRIUM / WALK BACK THROUGH ENTRANCE"
		SignFit.fit(_exit_wayfinding,_exit_wayfinding_area)
	var steel := _paint(Color("#34434a"),.61)
	var line := _paint(Color("#a9d0cc"),.49)
	line.emission_enabled = true
	line.emission = Color("#658880")
	var c := _museum_return_center
	for side: float in [-1.,1.]:
		_box(c+Vector3(side*1.02,1.23,0),Vector3(.16,2.46,1.92),steel,"MuseumReturnWall",true)
		_box(c+Vector3(side*.88,.021,0),Vector3(.045,.015,1.71),line,"MuseumReturnGuide")
	_box(c+Vector3(0.,2.56,0.),Vector3(2.20,.20,1.92),steel,"MuseumReturnCanopy",true)
	_box(c+Vector3(0.,1.23,1.),Vector3(2.20,2.46,.14),steel,"MuseumReturnEnd",true)
	# The canopy's front face is at z=-.96, with a .20 m fascia.
	# Center the lettering on that face, not in the open doorway below it.
	var sign := _cloth_label("ATRIUM",c+Vector3(0,2.56,-.966),Color("#e7f5f0"),.009,18.)
	sign.name="AtriumReturnSign"
	sign.rotation.y=PI
	SignFit.fit(sign,Vector2(1.73,.16))

func crosses_museum_return(world_point: Vector3) -> bool:
	if not _museum_return_center.is_finite():
		return false
	var p := to_local(world_point)-_museum_return_center
	return absf(p.x)<.89 and p.y>=-.25 and p.y<1.22 and p.z>=.25 and p.z<1.

func contains_position(world_position: Vector3) -> bool:
	var p := to_local(world_position)
	return absf(p.x)<HALF_X and p.z>FAR_END and p.z<NEAR_END and p.y>=-.15 and p.y<SHELL_TOP

## Navigation is layout-owned. Land between rows, before both the sample
## pads and the climb wall, rather than placing the actor on a specimen.
func bank_landing(bank: int) -> Vector3:
	if bank<0 or bank>=ROW_COUNTS.size() or _stations.is_empty():
		return entry_position()
	return to_global(Vector3(0,.12,FIRST_Z-float(bank)*STEP_Z+BANK_LANDING_Z))

func bank_at(world_position: Vector3) -> int:
	return clampi(roundi((FIRST_Z+BANK_LANDING_Z-to_local(world_position).z)/STEP_Z),0,ROW_COUNTS.size()-1)

func surface_id_at(world_position: Vector3) -> int:
	var p := to_local(world_position)
	if not contains_position(world_position):
		return -1
	for i in range(_stations.size()):
		var sample: Dictionary = _stations[i]
		var pc: Vector3 = sample.pad
		var wc: Vector3 = sample.wall
		if absf(p.x-pc.x)<=PAD_SIZE.x*.5 and (
				(absf(p.z-pc.z)<=PAD_SIZE.z*.5 and p.y<1.)
				or (absf(p.z-wc.z)<=WALL_SIZE.z*.5+.38 and p.y<4.3)):
			return i
	return -1

func _paint(color: Color, rough: float = .77) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = rough
	return material

func _body_with_box(at: Vector3, dimensions: Vector3, label: String,
		surface: int = -1, key: StringName = &"") -> StaticBody3D:
	var rigid := StaticBody3D.new()
	rigid.name = label
	rigid.collision_layer = 1
	rigid.collision_mask = 0
	if surface>=0:
		rigid.set_meta(CONTACT_SURFACE,surface)
		rigid.set_meta(&"surface_key",key)
		rigid.add_to_group(&"surface_workshop_contact")
		_physical_count+=1
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	rigid.add_child(collision)
	# Register the body at its final local transform. Adding first can
	# briefly register the shape at the room origin before a physics step.
	rigid.position = at
	add_child(rigid)
	# Offline preview builders also use this helper. Their nodes acquire
	# global transforms on entry, and cannot be flushed before then.
	if rigid.is_inside_tree():
		rigid.force_update_transform()
	return rigid

func _box(at: Vector3, dimensions: Vector3, material: Material, name_suffix: String,
		collide: bool = false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.name = name_suffix
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	if collide:
		_body_with_box(at,dimensions,name_suffix+"Body")

func _cloth_label(title: String, at: Vector3, color: Color, pixel_scale: float = .005,
		range_end: float = 14.) -> Label3D:
	var label := Label3D.new()
	label.text = title
	label.font_size = 40
	label.outline_size = 4
	label.pixel_size = pixel_scale
	label.modulate = color
	label.outline_modulate = Color("#101b24")
	label.no_depth_test = false
	label.double_sided = false
	label.visibility_range_end = range_end
	label.position = at
	add_child(label)
	return label

func _track_label(long_name: String) -> String:
	if long_name.length()<32:
		return long_name
	var words := long_name.split(" ",false)
	var line := ""
	var more := ""
	for word in words:
		if (line.length()+word.length()<26 or line.is_empty()) and more.is_empty():
			line += (" " if not line.is_empty() else "")+word
		else:
			more += (" " if not more.is_empty() else "")+word
	return line+"\n"+more

func _batch(pieces: Array[Dictionary], dimensions: Vector3, shader: Shader,
		lava: bool, tag: String) -> void:
	if pieces.is_empty():
		return
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"surface_instanced_id",true)
	material.set_shader_parameter(&"surface_use_uv",false)
	material.set_shader_parameter(&"surface_material_scale",.58 if tag.begins_with("Pad") else .64)
	material.set_shader_parameter(&"surface_material_mix",1.0)
	material.set_shader_parameter(&"surface_emissive",lava)
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = pieces.size()
	for i in range(pieces.size()):
		var item: Dictionary = pieces[i]
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,item.at))
		batch.set_instance_custom_data(i,Color((float(item.id)+.5)/128.,0.,0.,1.))
	var draw := MultiMeshInstance3D.new()
	draw.name = tag
	draw.multimesh = batch
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_batches.append(draw)
	add_child(draw)

func _finish_hall_frame() -> void:
	var shell := _paint(Color("#28343e"))
	var ground := _paint(Color("#3b474c"),.82)
	var ceiling := _paint(Color("#344654"),.66)
	var rib := _paint(Color("#85999a"),.51)
	var rail := _paint(Color("#d7a568"),.61)
	var directory_back := _paint(Color("#17232d"))
	directory_back.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var emit := _paint(Color("#bedce0"),.56)
	emit.emission_enabled = true
	emit.emission = Color("#94c9d7")
	emit.emission_energy_multiplier = .7
	_box(Vector3(0.,-.30,ROOM_CENTER_Z),Vector3(HALF_X*2.,.60,ROOM_DEPTH),ground,"Deck",true)
	_box(Vector3(0.,SHELL_TOP+.17,ROOM_CENTER_Z),Vector3(HALF_X*2.,.34,ROOM_DEPTH),ceiling,"Ceiling",true)
	for sign_side: int in [-1,1]:
		var flange_x := sign_side*(HALF_X+.18)
		var flange_z := NEAR_END+.18 if sign_side>0 else FAR_END-.18
		_box(Vector3(flange_x,SHELL_TOP*.5,ROOM_CENTER_Z),Vector3(.36,SHELL_TOP,ROOM_DEPTH+.72),shell,"SideShell"+str(sign_side),true)
		if connected_gallery and sign_side>0:
			var pier := HALF_X-LINK_HALF_WIDTH
			for side: float in [-1.,1.]:
				_box(Vector3(side*(LINK_HALF_WIDTH+pier*.5),SHELL_TOP*.5,flange_z),Vector3(pier,SHELL_TOP,.36),shell,"MaterialsLinkPier",true)
			_box(Vector3(0.,(SHELL_TOP+LINK_HEIGHT)*.5,flange_z),Vector3(LINK_HALF_WIDTH*2.,SHELL_TOP-LINK_HEIGHT,.36),shell,"MaterialsLinkLintel",true)
		else:
			_box(Vector3(0.,SHELL_TOP*.5,flange_z),Vector3(HALF_X*2.,SHELL_TOP,.36),shell,"EndShell"+str(sign_side),true)
		_box(Vector3(sign_side*(HALF_X-.04),.16,ROOM_CENTER_Z),Vector3(.08,.21,ROOM_DEPTH),rail,"SafetyLine"+str(sign_side))
	# Non-solid floor inlays identify the two continuous bypass lanes.
	for side: int in [-1,1]:
		_box(Vector3(side*SIDE_AISLE_X,.008,ROOM_CENTER_Z),Vector3(.085,.012,ROOM_DEPTH-.5),rail,"BankAisleGuide"+str(side))
	for i in range(ROW_COUNTS.size()):
		var rail_z := FIRST_Z-float(i)*STEP_Z+.80
		var aisle_z := FIRST_Z-float(i)*STEP_Z+BANK_LANDING_Z
		# Cross-room wayfinding marks occupy the neutral strip before the samples.
		_box(Vector3(0,.008,aisle_z+.58),Vector3(HALF_X*1.88,.012,.055),rail,"BankCrossGuide%d"%i)
		# Opaque backing makes both faces readable against busy sample rows.
		# Keep this overhead sign decorative and outside the physical aisle.
		_box(Vector3(0,4.45,aisle_z),Vector3(8.4,.72,.08),directory_back,"BankDirectoryBack%d"%i)
		var directory := _cloth_label("%02d  /  %s"%[i+1,BANK_NAMES[i].to_upper()],Vector3(0,4.45,aisle_z+.05),Color("#fff1d3"),.012,30.)
		directory.name="BankDirectory%d"%i
		SignFit.fit(directory,Vector2(8.0,.54))
		var reverse_directory := _cloth_label("%02d  /  %s"%[i+1,BANK_NAMES[i].to_upper()],Vector3(0,4.45,aisle_z-.05),Color("#fff1d3"),.012,30.)
		reverse_directory.name="BankDirectoryReverse%d"%i
		reverse_directory.rotation.y=PI
		SignFit.fit(reverse_directory,Vector2(8.0,.54))
		_box(Vector3(0.,SHELL_TOP-.36,rail_z),Vector3(HALF_X*2.,.19,.26),rib,"UtilityTruss"+str(i))
		_box(Vector3(0.,SHELL_TOP-.49,rail_z),Vector3(HALF_X*1.84,.052,.085),emit,"LumenStrip"+str(i))
		for side: int in [-1,1]:
			var at_x := side*(HALF_X-.33)
			_box(Vector3(at_x,2.6,rail_z),Vector3(.44,5.14,.58),rib,"BankPost"+str(i)+"_"+str(side),true)
			_box(Vector3(at_x,1.25,rail_z+.304),Vector3(.15,1.48,.029),emit,"BankMarker"+str(i)+"_"+str(side))
			SignFit.fit(_cloth_label("BANK %02d" % (i+1),Vector3(at_x,3.43,rail_z+.318),Color("#edc17c"),.005,13.),Vector2(.38,.20))
			var reverse := _cloth_label("BANK %02d" % (i+1),Vector3(at_x,3.43,rail_z-.318),Color("#edc17c"),.005,13.)
			reverse.rotate_y(PI)
			SignFit.fit(reverse,Vector2(.38,.20))
			_box(Vector3(side*(HALF_X-.28),2.75,rail_z),Vector3(.06,.32,2.0),rib,"BankFamilyPlaque%d_%d"%[i,side])
			var aisle_sign := _cloth_label(BANK_NAMES[i].to_upper(),Vector3(side*(HALF_X-.32),2.75,rail_z),Color("#d4e2e4"),.0048,10.)
			aisle_sign.rotation.y=-side*PI*.5
			SignFit.fit(aisle_sign,Vector2(1.85,.26))
		if i in [0,2,3,5,6]:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(((-1.) if i%2==0 else 1.)*6.,SHELL_TOP-1.1,rail_z)
			lamp.omni_range = 25.
			lamp.light_color = Color("#c6e7f5") if i%2==0 else Color("#ffead0")
			lamp.light_energy = .90
			add_child(lamp)
	# The fixed steel portal is solid only where its visible frame sits.
	# Keep the central return lane and the separate alcove unaltered.
	for side: int in [-1,1]:
		_box(Vector3(side*4.05,1.55,28.75),Vector3(.17,3.1,.39),rib,"ReturnPortalPost"+str(side),true)
	_box(Vector3(0.,3.09,28.75),Vector3(8.2,.18,.39),rib,"ReturnPortalHeader",true)
	_box(Vector3(0.,3.41,28.53),Vector3(8.10,.74,.10),directory_back,"MuseumExitWayfindingBack")
	_exit_wayfinding = _cloth_label("MODELS / RETURN ELEVATOR" if connected_gallery else ShipIdentity.CAPS + " / PAUSE TO LEAVE WORKSHOP",Vector3(0.,3.41,28.463),Color("#e9b978"),.012,20.)
	_exit_wayfinding.name="MuseumExitWayfinding"
	_exit_wayfinding.rotate_y(PI)
	_exit_wayfinding_area=Vector2(7.75,.65)
	SignFit.fit(_exit_wayfinding,_exit_wayfinding_area)
	# The entry title used to overlap the first bank directory at y=4.45.
	var title := _cloth_label("MATERIALS GALLERY" if connected_gallery else "SURFACE WORKSHOP",Vector3(0.,5.48,24.4),Color("#f2d4a0"),.021,26.)
	title.name="MuseumArrivalTitle"
	SignFit.fit(title,Vector2(9.,.65))
	SignFit.fit(_cloth_label("WALK THE PLATE  /  JUMP + HOLD TO CLIMB THE WALL",Vector3(0.,3.88,24.4),Color("#d4e2e4"),.0085,21.),Vector2(10.,.42))
	SignFit.fit(_cloth_label("BANK DIRECTORY  /  M OR TOUCH MAP",Vector3(0.,3.43,24.4),Color("#f5cc8d"),.007,16.),Vector2(9.,.34))

func build() -> void:
	if _built:
		return
	_catalog = load(CATALOG_PATH) as Script
	var shader := load(SHADER_PATH) as Shader
	if _catalog==null or shader==null:
		push_error("Surface Workshop requires the surface catalog and shared shader")
		return
	var ids: Array = _catalog.get_script_constant_map()["IDS"]
	var names: Array = _catalog.get_script_constant_map()["NAMES"]
	var families: Array = _catalog.get_script_constant_map()["FAMILIES"]
	var count := 0
	for width: int in ROW_COUNTS:
		count+=width
	if ids.size()!=count or names.size()!=count or families.size()!=count:
		push_error("Surface Workshop layout/catalog mismatch: "+str(ids.size())+" vs "+str(count))
		return
	_built=true
	_finish_hall_frame()
	var pads: Array[Dictionary] = []
	var walls: Array[Dictionary] = []
	var relief_floors: Array[Dictionary] = []
	var relief_walls: Array[Dictionary] = []
	var hot_pads: Array[Dictionary] = []
	var hot_walls: Array[Dictionary] = []
	var id := 0
	for row in range(ROW_COUNTS.size()):
		var width: int = ROW_COUNTS[row]
		for col in range(width):
			var x := (float(col)-float(width-1)*.5)*STEP_X
			var zz := FIRST_Z-float(row)*STEP_Z
			var pad := Vector3(x,-.075,zz+.52)
			var wall := Vector3(x,WALL_SIZE.y*.5,zz-2.28)
			var key: StringName = ids[id]
			var family: String = families[id]
			var luminous := String(key).begins_with("lava_") or key==&"emberglass_aggregate"
			_body_with_box(pad,PAD_SIZE,"Step%02d"%id,id,key)
			_body_with_box(wall,WALL_SIZE,"Climb%02d"%id,id,key)
			if luminous:
				hot_pads.append({"at":pad,"id":id})
				hot_walls.append({"at":wall,"id":id})
			else:
				if MASONRY.has_floor(key):
					relief_floors.append({"at":pad,"key":key})
				else:
					pads.append({"at":pad,"id":id})
				if MASONRY.has_wall(key):
					relief_walls.append({"at":wall,"key":key})
				else:
					walls.append({"at":wall,"id":id})
			_stations.append({"pad":pad,"wall":wall,"id":id,"key":key})
			var badge: Color = FAMILY_TRIM.get(family.to_lower(),Color("#d3c6a6"))
			var front := wall.z+WALL_SIZE.z*.5+.023
			SignFit.fit(_cloth_label(_track_label(names[id]),Vector3(x,2.44,front),Color("#fff5df"),.006,15.),Vector2(WALL_SIZE.x-.26,.43))
			SignFit.fit(_cloth_label("%02d   %s"%[id+1,family.to_upper()],Vector3(x,2.00,front),badge.lightened(.16),.0045,13.),Vector2(WALL_SIZE.x-.26,.25))
			id+=1
	_batch(pads,PAD_SIZE,shader,false,"PadSamples")
	_batch(walls,WALL_SIZE,shader,false,"WallSamples")
	_batch(hot_pads,PAD_SIZE,shader,true,"PadEmissiveSamples")
	_batch(hot_walls,WALL_SIZE,shader,true,"WallEmissiveSamples")
	add_child(MASONRY.build(relief_floors,relief_walls,PAD_SIZE,WALL_SIZE))
