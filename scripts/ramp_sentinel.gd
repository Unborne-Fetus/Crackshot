extends RefCounted
## Presentation for the friendly fictional North Ramp sentinels. The rotor
## stays anchored to the carrier; the upper trunnion gives the model pitch.

const Parts := preload("res://scripts/fortress_turret.gd")
const SCALE := 2.45
const HEAD_Y := 1.74
const FRAME := Color("#43484b")
const ALLOY := Color("#777d7c")
const GASKET := Color("#232c30")
const BADGE := Color("#687175")

static func build(azimuth: Node3D,artist: RefCounted,signal_color: Color) -> Dictionary:
	var bracket := Node3D.new()
	bracket.name = "LoadBearingSwingArm"
	azimuth.add_child(bracket)
	# A low deck shoe under a clear shoulder / elbow / wrist silhouette.
	Parts._block(bracket,Vector3(1.42,.24,1.24),Vector3(0,.12,.12),FRAME).name = "DeckShoe"
	Parts._block(bracket,Vector3(.69,.11,.16),Vector3(0,.24,-.51),BADGE)
	var shoulder := _joint(bracket,"ShoulderJoint",.35,signal_color)
	var elbow := _joint(bracket,"ElbowJoint",.28,signal_color)
	var wrist := _joint(bracket,"WristJoint",.20,signal_color)
	var upper := _link(bracket,"UpperArm",UPPER_LENGTH,.69,.42)
	var fore := _link(bracket,"Forearm",FORE_LENGTH,.50,.36)
	var arm: Dictionary = {"shoulder":shoulder,"elbow":elbow,"wrist":wrist,"upper":upper,"fore":fore}
	pose_arm(arm,Vector3.ZERO,0.0)
	var pitch := Node3D.new()
	pitch.name = "PitchTrunnion"
	pitch.position.y = HEAD_Y
	azimuth.add_child(pitch)
	var saddle := Parts._block(pitch,Vector3(.47,.18,.36),Vector3(0,-.08,.043),GASKET)
	saddle.name = "GridlineMount"
	var display: Dictionary = artist.build_mounted_gridline()
	var cosmetic: Node3D = display.model
	cosmetic.scale = Vector3.ONE*SCALE
	pitch.add_child(cosmetic)
	var tip: Vector3 = display.muzzle*SCALE
	var pilot := Parts._tube(pitch,.044,.044,.017,tip+Vector3(0,0,.027),signal_color,true)
	pilot.name = "LuminousEmitter"
	pilot.rotation.x = PI*.5

	var casting := AnimatableBody3D.new()
	casting.name = "SentinelEmitterHousing"
	casting.collision_layer = 1
	casting.collision_mask = 0
	casting.sync_to_physics = false
	pitch.add_child(casting)
	# Fitted, simple colliders only on the mounted cosmetic, not the lanes.
	for part: Array in [
		[Vector3(.43,.36,1.39),Vector3(0,.055,-.51)],
		[Vector3(.34,.30,.66),Vector3(0,.105,-1.39)],
		[Vector3(.39,.35,.63),Vector3(0,.00,.47)],
		[Vector3(.27,.47,.34),Vector3(0,-.44,-.46)],
	]:
		Parts._box_collision(casting,part[0],Transform3D(Basis.IDENTITY,part[1]))
	return {"pivot":azimuth,"pitch":pitch,"casing":casting,"tip":tip,"party_model":cosmetic,"party_pose":cosmetic.rotation,"party_position":cosmetic.position,"saddle":saddle,"saddle_position":saddle.position,"articulated_arm":arm}

# Fixed-length links meet at a visible elbow. The small dance offset only
# steers the rendered arm and its shell; the existing physics rig is separate.
const SHOULDER := Vector3(0,.40,.38)
const WRIST := Vector3(0,HEAD_Y-.15,.045)
const UPPER_LENGTH := 1.31
const FORE_LENGTH := 1.11

static func pose_arm(arm: Dictionary, offset: Vector3, flourish: float) -> void:
	var end := WRIST+offset
	var span := end-SHOULDER
	var distance := span.length()
	var along := span/distance
	var reach := (UPPER_LENGTH*UPPER_LENGTH-FORE_LENGTH*FORE_LENGTH+distance*distance)/(2.0*distance)
	var bow := sqrt(maxf(0.0,UPPER_LENGTH*UPPER_LENGTH-reach*reach))
	var back := (Vector3.BACK-along*along.dot(Vector3.BACK)).normalized()
	back = back.rotated(along,flourish)
	var knee := SHOULDER+along*reach+back*bow
	var shoulder: Node3D = arm.shoulder
	var elbow: Node3D = arm.elbow
	var wrist: Node3D = arm.wrist
	shoulder.position = SHOULDER
	elbow.position = knee
	wrist.position = end
	_place_link(arm.upper,SHOULDER,knee)
	_place_link(arm.fore,knee,end)
	# Only the links tilt. The spherical bearings have no hinge axis, and
	# their cups stay aligned with the mounting frame as the limbs move.

static func _place_link(link: Node3D,a: Vector3,b: Vector3) -> void:
	link.position = (a+b)*.5
	link.basis = Basis(Quaternion(Vector3.UP,(b-a).normalized()))

static func _joint(holder: Node3D, label: String, radius: float, signal_color: Color) -> Node3D:
	var joint := Node3D.new()
	joint.name = label
	holder.add_child(joint)
	var ball_mesh := SphereMesh.new()
	ball_mesh.radius = radius
	ball_mesh.height = radius*2.0
	ball_mesh.radial_segments = 20
	ball_mesh.rings = 10
	var steel := StandardMaterial3D.new()
	steel.albedo_color = ALLOY
	steel.metallic = .83
	steel.roughness = .27
	var bearing := MeshInstance3D.new()
	bearing.name = "SphericalBearing"
	bearing.mesh = ball_mesh
	bearing.material_override = steel
	joint.add_child(bearing)
	var cup_mesh := TorusMesh.new()
	cup_mesh.inner_radius = radius*.77
	cup_mesh.outer_radius = radius*1.14
	cup_mesh.rings = 20
	cup_mesh.ring_segments = 8
	var coating := StandardMaterial3D.new()
	coating.albedo_color = GASKET
	coating.metallic = .46
	coating.roughness = .42
	var cup := MeshInstance3D.new()
	cup.name = "SocketRim"
	cup.mesh = cup_mesh
	cup.material_override = coating
	cup.position.y = -radius*.42
	joint.add_child(cup)
	for side: float in [-1.0,1.0]:
		Parts._block(joint,Vector3(.06,.041,.055),Vector3(side*radius*.88,-radius*.38,0),signal_color,true)
	return joint

static func _link(holder: Node3D, label: String, length: float, width: float, depth: float) -> Node3D:
	var link := Node3D.new()
	link.name = label
	holder.add_child(link)
	Parts._block(link,Vector3(width*.80,length*.79,depth),Vector3.ZERO,FRAME)
	# Raised cheek plates and bright separation seams read behind the shell.
	for side: float in [-1.0,1.0]:
		Parts._block(link,Vector3(.11,length*.64,depth*.68),Vector3(side*width*.46,0,.03),ALLOY)
		Parts._block(link,Vector3(.026,length*.44,depth*.39),Vector3(side*width*.55,0,.03),BADGE)
	Parts._block(link,Vector3(width*.59,length*.29,.052),Vector3(0,0,-depth*.51),GASKET)
	return link
