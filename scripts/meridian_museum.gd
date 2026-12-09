extends Node3D

const ShipIdentity := preload("res://scripts/ship_identity.gd")
const SignFit := preload("res://scripts/physical_sign_fit.gd")
const SURFACES := preload("res://scripts/surface_catalog.gd")
const FIELD_FINISH := preload("res://shaders/field_surfaces.gdshader")
const SIGN_PLATE_SIZE := Vector3(5.60,1.12,.10)
const SIGN_FACE_SIZE := Vector3(5.38,.90,.06)
const SIGN_SAFE_AREA := Vector2(5.08,.68)
## The starboard cargo crates are now one walkable room.
## Quarters owns the two existing museum transfer alcoves and their returns.

const HALL_BOUNDS := AABB(Vector3(92,8.82,-63),Vector3(59,12.40,36))
const FRONT_LANDING_BOUNDS := AABB(Vector3(103.5,8.82,-27),Vector3(12,5.5,4.4))
const MATERIAL_ENTRANCE := Vector3(107,9,-56)
const MODEL_ENTRANCE := Vector3(135,9,-56)

var _solid: StaticBody3D
var _hull: ShaderMaterial
var _deck: ShaderMaterial
var _rim: ShaderMaterial
var _roof: ShaderMaterial
var _fascia: ShaderMaterial
var _sign_face: ShaderMaterial
var _glass: StandardMaterial3D
var _lamp: StandardMaterial3D
# Identical immutable geometry can share resources across the fixed hall.
var _box_meshes: Dictionary = {}
var _box_shapes: Dictionary = {}

func build() -> void:
	if _solid != null:
		return
	name = "MeridianMuseumHall"
	_solid = StaticBody3D.new()
	_solid.name = "MuseumHallCollision"
	_solid.collision_mask = 0
	add_child(_solid)
	# Distinct, shared atlas finishes; glass and powered strips retain their transparent/emissive materials.
	_hull = _finish(Color("#78929e"),&"meridian_enamel",0,.22,.62,.56)
	_deck = _finish(Color("#364952"),&"terrazzo",4,.23,.68,.52)
	_rim = _finish(Color("#3e5663"),&"milled_steel",0,.08,.54,.85)
	_roof = _finish(Color("#78929e"),&"galvanized",0,.16,.58,.45)
	_fascia = _finish(Color("#78929e"),&"meridian_steel",0,.20,.60,.50)
	_sign_face = _finish(Color("#364952"),&"hammered_nickel",0,.04,.36,.95)
	_glass = _paint(Color(.30,.63,.72,.36),.12,.19)
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_lamp = _paint(Color("#b9e8f2"),.0,.37)
	_lamp.emission_enabled = true
	_lamp.emission = Color("#8be3ef")
	_lamp.emission_energy_multiplier = .65

	_box("ContinuousDeck",Vector3(121.5,8.63,-45),Vector3(59,.74,36),_deck)
	_box("ContinuousRoof",Vector3(121.5,20.89,-45),Vector3(59.72,.76,36.72),_roof)
	_wall("AftElevation",Vector3(92,9,-63),Vector3(151,9,-63))
	_wall("OutboardElevation",Vector3(151,9,-63),Vector3(151,9,-27))
	_wall("FrontWest",Vector3(92,9,-27),Vector3(105.9,9,-27))
	_wall("FrontEast",Vector3(113.1,9,-27),Vector3(151,9,-27))
	_wall("WestAft",Vector3(92,9,-63),Vector3(92,9,-41))
	_wall("WestFront",Vector3(92,9,-35),Vector3(92,9,-27))
	_box("FrontDoorLintel",Vector3(109.5,17.23,-27),Vector3(7.2,7.00,.72),_fascia)
	_box("WestDoorLintel",Vector3(92,17.23,-38),Vector3(.72,7.00,6),_fascia)

	# A recessed, guarded overlook instead of an unprotected door into air.
	_box("OverlookDeck",Vector3(109.5,8.63,-24.8),Vector3(12,.74,4.4),_deck)
	_box("OverlookRail",Vector3(109.5,9.67,-22.72),Vector3(12,1.34,.24),_glass)
	for x: float in [103.62,115.38]:
		_box("OverlookReturn",Vector3(x,9.67,-24.8),Vector3(.24,1.34,4.4),_glass)
		_box("OverlookReturnTop",Vector3(x,10.36,-24.8),Vector3(.26,.09,4.4),_rim,false)
	_box("OverlookTopRail",Vector3(109.5,10.36,-22.72),Vector3(12,.09,.26),_rim,false)

	_sign("FrontMuseumSign",Vector3(109.5,14.58,-26.6),ShipIdentity.CAPS + " MUSEUM",0.0)
	_sign("WestMuseumSign",Vector3(91.6,14.58,-38),ShipIdentity.CAPS + " MUSEUM",-PI*.5)
	for z: float in [-54.,-45.,-36.]:
		_box("RoofRib",Vector3(121.5,20.37,z),Vector3(58.1,.32,.28),_rim,false)
		for x: float in [105.5,121.5,137.5]:
			# A shallow, fitted extrusion behind each existing light lens.
			_box("GalleryLightHousing",Vector3(x,20.245,z),Vector3(8.18,.11,.25),_rim,false)
			_box("GalleryLightStrip",Vector3(x,20.17,z),Vector3(8,.065,.12),_lamp,false)
	for marker: Vector3 in [MATERIAL_ENTRANCE,MODEL_ENTRANCE]:
		for side: float in [-1.8,1.8]:
			_box("ExhibitLaneBezel",marker+Vector3(side,.005,2.8),Vector3(.23,.010,5.62),_rim,false)
			_box("ExhibitLaneMarker",marker+Vector3(side,.018,2.8),Vector3(.13,.026,5.5),_lamp,false)

func _wall(label_text: String, start: Vector3, finish: Vector3) -> void:
	var along_x := absf(finish.x-start.x) > .1
	var span := start.distance_to(finish)
	var middle := (start+finish)*.5
	_box(label_text+"Plinth",middle+Vector3.UP*1.40,_wall_size(along_x,span,2.80,.72),_hull)
	_box(label_text+"Glass",middle+Vector3.UP*5.20,_wall_size(along_x,span,4.80,.44),_glass)
	_box(label_text+"Fascia",middle+Vector3.UP*9.64,_wall_size(along_x,span,4.10,.72),_fascia)
	for y: float in [2.8,7.6]:
		_box(label_text+"Rail",middle+Vector3.UP*y,_wall_size(along_x,span,.15,.79),_rim,false)
	var panes := maxi(1,ceili(span/7.5))
	for n in panes+1:
		var p := start.lerp(finish,float(n)/float(panes))
		_box(label_text+"Mullion",p+Vector3.UP*5.2,_wall_size(along_x,.22,4.86,.70),_rim,false)

func _wall_size(along_x: bool, size: float, height: float, width: float) -> Vector3:
	return Vector3(size,height,width) if along_x else Vector3(width,height,size)

func _box(part_name: String, center: Vector3, size: Vector3, material: Material, collides := true) -> void:
	if not _box_meshes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		_box_meshes[size] = mesh
	var instance := MeshInstance3D.new()
	instance.name = part_name
	instance.mesh = _box_meshes[size]
	instance.material_override = material
	instance.position = center
	add_child(instance,true)
	if collides:
		if not _box_shapes.has(size):
			var shape := BoxShape3D.new()
			shape.size = size
			_box_shapes[size] = shape
		var hit := CollisionShape3D.new()
		hit.position = center
		hit.shape = _box_shapes[size]
		_solid.add_child(hit)

func _sign(part_name: String, center: Vector3, caption: String, yaw: float) -> void:
	# Keep both exterior titles within the existing lintel, rather than floating over the hull.
	var outward := Vector3.BACK.rotated(Vector3.UP,yaw)
	var plate_size := SIGN_PLATE_SIZE if absf(outward.z)>.5 else Vector3(SIGN_PLATE_SIZE.z,SIGN_PLATE_SIZE.y,SIGN_PLATE_SIZE.x)
	var face_size := SIGN_FACE_SIZE if absf(outward.z)>.5 else Vector3(SIGN_FACE_SIZE.z,SIGN_FACE_SIZE.y,SIGN_FACE_SIZE.x)
	_box(part_name+"Frame",center,plate_size,_rim,false)
	_box(part_name+"Face",center+outward*.065,face_size,_sign_face,false)
	var label := Label3D.new()
	label.name = part_name
	label.text = caption
	label.font_size = 96
	label.pixel_size = .005
	label.modulate = Color("#e3f2ed")
	label.outline_size = 12
	label.position = center+outward*.104
	label.rotation.y = yaw
	label.double_sided = false
	add_child(label)
	SignFit.fit(label,SIGN_SAFE_AREA)

func _finish(tint: Color, profile: StringName, kind: int, seams: float, amount: float, tiles_per_meter: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FIELD_FINISH
	material.set_shader_parameter(&"paint",tint)
	material.set_shader_parameter(&"finish",kind)
	material.set_shader_parameter(&"architectural_scale",seams)
	SURFACES.finish(material,profile,amount,tiles_per_meter)
	return material

func _paint(tint: Color, metal: float, rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = metal
	material.roughness = rough
	return material
