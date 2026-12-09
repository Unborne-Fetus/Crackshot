extends Node3D

const ShipIdentity := preload("res://scripts/ship_identity.gd")
## Temporary collision-isolated practice space. Campaign targets, rewards
## and player position aren't persisted until the physical pod exit.

const SignFit := preload("res://scripts/physical_sign_fit.gd")
const GATE_SPAN := 5.43
const ROOM_ORIGIN := Vector3(0,1800,0)
const START := Vector3(0,.06,6.1)
const FIRST_GATE := -1.0
const EXIT_GATE := -14.0
var checkpoint := 0
var guide: Label3D
var gate_one: MeshInstance3D
var gate_two: MeshInstance3D
var accent: StandardMaterial3D
var scanned: StandardMaterial3D

func build() -> void:
	name = "ChargingPodVirtualPractice"
	position = ROOM_ORIGIN
	accent = _finish(Color("#4cddf0"))
	scanned = _finish(Color("#60eab2"))
	var floor := _finish(Color("#111e31"))
	var shell := _finish(Color("#0a1223"))
	var obstacle := _finish(Color("#203b51"))
	_box("PracticeFloor",Vector3(0,-.22,-4.0),Vector3(8,.44,29),floor,true)
	_box("WestWall",Vector3(-4.18,2.1,-4.0),Vector3(.38,4.2,29),shell,true)
	_box("EastWall",Vector3(4.18,2.1,-4.0),Vector3(.38,4.2,29),shell,true)
	for end: float in [10.5,-18.5]:
		_box("EndWall",Vector3(0,2.1,end),Vector3(8,4.2,.36),shell,true)
	_box("PracticeCeiling",Vector3(0,4.4,-4.0),Vector3(8,.40,29),shell,true)
	for i in range(14):
		_box("GridCrossline",Vector3(0,.012,9.0-i*2),Vector3(7.95,.016,.018),obstacle,false)
	for x: float in [-3.95,-2.9,2.9,3.95]:
		_box("Guideline",Vector3(x,.018,-4.0),Vector3(.028,.026,28.7),accent,false)
	for z: float in [FIRST_GATE,EXIT_GATE]:
		_box("LeftGatePost",Vector3(-2.70,1.42,z),Vector3(.06,2.84,.06),accent,false)
		_box("RightGatePost",Vector3(2.70,1.42,z),Vector3(.06,2.84,.06),accent,false)
		_box("TopGate",Vector3(0,2.82,z),Vector3(GATE_SPAN,.055,.055),accent,false)
	gate_one = _box("MovementCheckpoint",Vector3(0,.029,FIRST_GATE),Vector3(7.9,.038,.14),accent,false)
	gate_two = _box("ExitCheckpoint",Vector3(0,.029,EXIT_GATE),Vector3(7.9,.038,.14),accent,false)
	_box("JumpBlock",Vector3(0,.42,-6.3),Vector3(7.99,.84,1.12),obstacle,true)
	_box("JumpBlockTop",Vector3(0,.847,-6.3),Vector3(7.9,.014,1.03),accent,false)
	_board("CHARGING POD   /   VIRTUAL PRACTICE",Vector3(0,3.30,-.92),.012,Vector2(GATE_SPAN,.74),shell)
	_board("01  /  WALK THROUGH THE GATE",Vector3(0,2.41,-.90),.012,Vector2(GATE_SPAN,.60),shell)
	_board("02  /  JUMP THE BLOCK",Vector3(0,2.21,-6.25),.012,Vector2(GATE_SPAN,.68),shell)
	_board("03  /  WAKE ON THE " + ShipIdentity.CAPS,Vector3(0,2.42,-13.95),.012,Vector2(GATE_SPAN,.60),shell)
	guide = _board("MOVE FORWARD",Vector3(0,1.76,-.91),.009,Vector2(GATE_SPAN,.50),shell)

func start_position() -> Vector3:
	return global_position+START

func update_progress(point: Vector3, airborne: bool, touch: bool) -> bool:
	var at := to_local(point)
	if checkpoint==0 and at.z<FIRST_GATE and at.z>-5.7 and absf(at.x)<3.92:
		checkpoint=1
		gate_one.material_override=scanned
	if checkpoint==1 and at.z<-5.45 and at.z>-7.35 and at.y>.48 and airborne:
		checkpoint=2
		gate_two.material_override=scanned
	if checkpoint==1:
		var instruction := "USE JUMP" if touch else "JUMP OVER THE RAISED BLOCK"
		if instruction != guide.text:
			guide.text = instruction
			SignFit.fit(guide,guide.get_meta(&"sign_safe_area"))
	return checkpoint==2 and at.z<EXIT_GATE and absf(at.x)<3.92 and absf(at.y)<2.0

func outside(point: Vector3) -> bool:
	var at := to_local(point)
	return at.y<-.8 or at.y>5.0 or absf(at.x)>4.6 or at.z>11.1 or at.z<-19.1

func _board(copy: String, at: Vector3, pixel: float, panel: Vector2, backing: Material) -> Label3D:
	# Visual backings only: none of the existing walk, jump or exit gates change.
	var plate := _box("InstructionPanel",at,Vector3(panel.x,panel.y,.035),backing,false)
	var label := Label3D.new()
	label.position = at+Vector3.BACK*.022
	label.text = copy
	label.font_size = 38
	label.outline_size = 6
	label.pixel_size = pixel
	label.modulate = Color("#bcf5ff")
	label.shaded = false
	label.double_sided = false
	add_child(label)
	label.set_meta(&"sign_panel",get_path_to(plate))
	return SignFit.fit(label,panel-Vector2(.22,.10))

func _box(id: String, at: Vector3, size_in: Vector3, material: Material, solid: bool) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = id
	var shape := BoxMesh.new()
	shape.size = size_in
	visual.mesh = shape
	visual.material_override = material
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.position = at
	add_child(visual)
	if solid:
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size_in
		collision.shape = box
		body.add_child(collision)
		visual.add_child(body)
	return visual

func _finish(tone: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tone
	return material
