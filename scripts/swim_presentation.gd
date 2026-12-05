extends Node3D
## Cosmetic surface-swimming sleeves. The camera owns these local poses;
## there is no physical limb, movement input, or gameplay interaction.
var phase := 0.0
var _upper: Array[MeshInstance3D] = []
var _lower: Array[MeshInstance3D] = []
var _gloves: Array[MeshInstance3D] = []

func _ready() -> void:
	name="SwimPresentation"
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color=Color("#3c4146")
	cloth.roughness=.86
	var pad := StandardMaterial3D.new()
	pad.albedo_color=Color("#665d51")
	pad.roughness=.71
	for i in 2:
		_upper.append(_sleeve("SwimUpper%d"%i,.066,cloth))
		_lower.append(_sleeve("SwimForearm%d"%i,.053,cloth))
		var glove := MeshInstance3D.new()
		glove.name="SwimGlove%d"%i
		var mesh := SphereMesh.new()
		mesh.radius=.065
		mesh.height=.13
		mesh.radial_segments=12
		mesh.rings=6
		glove.mesh=mesh
		glove.material_override=pad
		glove.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glove)
		_gloves.append(glove)
	hide()

func _sleeve(label: String,radius: float,paint: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name=label
	var mesh := CapsuleMesh.new()
	mesh.radius=radius
	mesh.height=.30
	mesh.radial_segments=12
	mesh.rings=5
	part.mesh=mesh
	part.material_override=paint
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part

func _fit(part: MeshInstance3D,a: Vector3,b: Vector3) -> void:
	var span := b-a
	part.position=(a+b)*.5
	part.basis=Basis(Quaternion(Vector3.UP,span.normalized())).scaled_local(Vector3(1.0,maxf(.1,span.length()/.30),1.0))

func tick(delta: float,showing: bool,speed: float) -> void:
	visible=showing
	if not showing:
		phase=0.0
		return
	var pace := clampf(speed,0.0,1.0)
	phase=fposmod(phase+maxf(0.0,delta)*lerpf(2.0,5.3,pace),TAU)
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		var angle := phase+float(i)*PI
		var reach := .5+.5*cos(angle)
		var sweep := sin(angle)
		var shoulder := Vector3(side*.24,-.37,-.12)
		var elbow := Vector3(side*(.31+.12*reach),-.32+.056*sweep,-.34-.11*reach)
		var wrist := Vector3(side*(.28+.17*reach),-.27+.11*sweep,-.49-.22*reach)
		_fit(_upper[i],shoulder,elbow)
		_fit(_lower[i],elbow,wrist)
		_gloves[i].position=wrist
		_gloves[i].basis=Basis(Quaternion(Vector3.UP,(wrist-elbow).normalized())).scaled_local(Vector3(.87,1.15,.70))
