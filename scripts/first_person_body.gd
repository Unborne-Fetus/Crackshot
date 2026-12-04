extends Node3D
## Lightweight, collision-free lower suit for the on-foot first-person view.
## Uses the actor's traveled gait phase and stance, never camera pitch or input.
const SOFT := preload("res://scripts/soft_limb_mesh.gd")
var _torso: MeshInstance3D
var _pelvis: MeshInstance3D
var _legs: Array[Dictionary] = []
var _stride_strength := 0.0
var _duck := 0.0
var _slide := 0.0

func _ready() -> void:
	var textile := _mat(Color("#323d40"),.05,.84)
	var panels := _mat(Color("#575b51"),.15,.66)
	var rubber := _mat(Color("#222b2d"),.01,.92)
	var cuff := _mat(Color("#9f9570"),.15,.60)
	_torso = _mesh(self,SOFT.sweep([
		[Vector3(0,-.06,.028),.19,.105],
		[Vector3.ZERO,.222,.132],
		[Vector3(0,.106,.013),.221,.114],
		[Vector3(0,.197,.042),.175,.083]
	],12),textile,"LowerChest")
	_pelvis = _mesh(self,SOFT.sweep([
		[Vector3(0,-.10,0),.190,.099],
		[Vector3(0,-.044,0),.219,.119],
		[Vector3(0,.026,.005),.230,.130],
		[Vector3(0,.063,.005),.216,.121]
	],12),panels,"LappedBelt")
	var thigh_mesh := _limb(.104,.083,.072,.088)
	var shin_mesh := _limb(.073,.061,.047,.054)
	var boot_mesh := SOFT.sweep([
		[Vector3(0,.023,-.153),.060,.022],
		[Vector3(0,.030,-.107),.075,.028],
		[Vector3(0,.049,-.032),.077,.046],
		[Vector3(0,.063,.039),.073,.060]
	],12)
	for side in [-1,1]:
		var thigh := _mesh(self,thigh_mesh,textile,"Thigh")
		var shin := _mesh(self,shin_mesh,rubber,"Shin")
		var knee := Node3D.new()
		knee.name = "KneePlate"
		add_child(knee)
		var guard := _mesh(knee,SOFT.sweep([
			[Vector3(0,-.074,-.020),.044,.025],
			[Vector3(0,-.035,-.040),.070,.037],
			[Vector3(0,.028,-.041),.075,.034],
			[Vector3(0,.063,-.026),.048,.020]
		],10),panels,"KneeShell")
		guard.position.z = -.025
		var binding := BoxMesh.new()
		binding.size = Vector3(.10,.018,.020)
		_mesh(knee,binding,cuff,"KneeBand").position = Vector3(0,-.009,-.097)
		var boot := _mesh(self,boot_mesh,rubber,"Boot")
		var sole := BoxMesh.new()
		sole.size = Vector3(.121,.018,.178)
		_mesh(boot,sole,panels,"BootSole").position = Vector3(0,.012,-.060)
		_legs.append({"side":side,"thigh":thigh,"shin":shin,"knee":knee,"boot":boot})
	hide()

func hide_for_action() -> void:
	hide()
	_stride_strength = 0.0

func pose(root_pose: Transform3D, velocity: Vector3, phase: float, grounded: bool,
		crouched: bool, sliding: bool, sprinting: bool, delta: float) -> void:
	if not is_visible_in_tree():
		_duck = float(crouched)
		_slide = float(sliding)
	show()
	global_transform = root_pose
	var blend := 1.0-exp(-maxf(0.0,delta)*15.0)
	_duck = lerpf(_duck,float(crouched),blend)
	_slide = lerpf(_slide,float(sliding),blend)
	var pace := Vector2(velocity.x,velocity.z).length()
	var moving := smoothstep(.3,4.0,pace) if grounded and not sliding else 0.0
	_stride_strength = lerpf(_stride_strength,moving,blend)
	var lateral := velocity.x/maxf(pace,.05)
	var advance := -velocity.z/maxf(pace,.05)
	var pelvis_height := lerpf(.925,.495,_duck)-.066*_slide
	var pelvis_z := .143+.075*_slide
	_pelvis.position = Vector3(0,pelvis_height,pelvis_z)
	_pelvis.rotation.z = sin(phase)*.07*_stride_strength
	_torso.position = _pelvis.position+Vector3(0,.072,.032-.11*_slide)
	_torso.rotation.x = lerpf(0.0,.33,_duck)+.35*_slide
	for data: Dictionary in _legs:
		var side: float = float(data.side)
		var cycle := phase+(0.0 if side<0.0 else PI)
		var sweep := cos(cycle)*_stride_strength
		var lift := maxf(0.0,sin(cycle))*_stride_strength
		var step := lerpf(.24,.34,float(sprinting))*(1.0-.40*_duck)
		var hip := Vector3(side*.111,pelvis_height-.043,pelvis_z+.015)
		var heel := Vector3(side*(.145+.050*_slide)+lateral*sweep*step*.47,
			.012+lift*(.094-.046*_duck),-.151+side*.018-advance*sweep*step-.46*_slide)
		if not grounded:
			heel += Vector3(0,.115+.025*side,-.09+.09*side)
		var knee_at := hip.lerp(heel+Vector3.UP*.08,.50)
		knee_at += Vector3(side*.027,.016,-.045-.17*_duck-.045*_slide)
		var thigh: MeshInstance3D = data.thigh
		var shin: MeshInstance3D = data.shin
		var knee: Node3D = data.knee
		var boot: MeshInstance3D = data.boot
		_segment(thigh,hip,knee_at)
		_segment(shin,knee_at,heel+Vector3.UP*.076)
		knee.position = knee_at
		knee.rotation = Vector3(.08+.47*_duck,side*.10,side*.07)
		boot.position = heel
		boot.rotation = Vector3(-lift*.46+.15*_slide,side*.12+lateral*.22*_stride_strength,0.0)

func shoulder_anchor(side: float) -> Vector3:
	return _torso.to_global(Vector3(side*.166,.186,.013))

func _segment(mesh: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var diff := to-from
	var axis := diff.normalized()
	var right := Vector3.RIGHT.slide(axis).normalized()
	mesh.transform = Transform3D(Basis(right,axis*diff.length(),right.cross(axis)),from)

func _limb(a: float,b: float,c: float,d: float) -> ArrayMesh:
	return SOFT.sweep([
		[Vector3(0,-.069,0),a*.92,b*.93],
		[Vector3(0,.14,0),a,b],
		[Vector3(0,.54,0),lerpf(a,c,.46),lerpf(b,d,.46)],
		[Vector3(0,.95,0),c,d],
		[Vector3(0,1.08,0),c*.92,d*.84]
	],12)

func _mesh(parent: Node3D, mesh: Mesh, material: Material, tag: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = tag
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func _mat(color: Color, metal: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal
	material.roughness = roughness
	return material
