extends Node3D
## Small cosmetic first-person orbital buffer, created only on first use.
var _disc: Node3D

func _paint(color: Color, roughness: float, metallic: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

func _part(mesh: Mesh, m: StandardMaterial3D, offset: Vector3, at: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	at.add_child(node)
	node.position = offset
	return node

func _ready() -> void:
	var handle := BoxMesh.new()
	handle.size = Vector3(.088,.12,.23)
	var grip := _paint(Color("#28323a"),.72,.12)
	_part(handle,grip,Vector3(0,-.019,.055),self)
	var housing := CylinderMesh.new()
	housing.top_radius = .107
	housing.bottom_radius = .119
	housing.height = .082
	_part(housing,_paint(Color("#c6954e"),.45,.24),Vector3(0,0,-.07),self)
	_disc = Node3D.new()
	add_child(_disc)
	_disc.position = Vector3(0,-.053,-.07)
	var pad := CylinderMesh.new()
	pad.top_radius = .125
	pad.bottom_radius = .128
	pad.height = .033
	var pad_color := _paint(Color("#ded6ba"),.88,.0)
	_part(pad,pad_color,Vector3.ZERO,_disc)
	var groove := BoxMesh.new()
	groove.size = Vector3(.168,.011,.014)
	_part(groove,grip,Vector3(0,.015,0),_disc)
	animate(0.0)

func animate(seconds: float) -> void:
	position = Vector3(.25+sin(seconds*13.)*.028,-.22+sin(seconds*21.)*.009,-.54)
	rotation = Vector3(.27,.07,-.30+sin(seconds*8.)*.08)
	_disc.rotation.y = seconds*46.
