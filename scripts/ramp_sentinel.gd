extends RefCounted
## Presentation for the friendly fictional North Ramp sentinels. The rotor
## stays anchored to the carrier; the upper trunnion gives the model pitch.

const Parts := preload("res://scripts/fortress_turret.gd")
const GridlineFinish := preload("res://scripts/gridline_finish.gd")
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
	Parts._tube(bracket,.89,.97,.15,Vector3(0,.06,0),ALLOY).name = "AzimuthTurntable"
	Parts._tube(bracket,.81,.84,.17,Vector3(0,.20,0),GASKET).name = "AzimuthBearing"
	Parts._tube(bracket,.63,.76,.23,Vector3(0,.36,0),FRAME)
	Parts._block(bracket,Vector3(.88,.29,.85),Vector3(0,.46,.13),FRAME)
	Parts._block(bracket,Vector3(.69,.07,.09),Vector3(0,.44,-.29),BADGE)
	for side: float in [-1.0,1.0]:
		var lower := Vector3(side*.52,.39,.36)
		var knee := Vector3(side*.56,1.09,.38)
		var upper := Vector3(side*.52,HEAD_Y,.02)
		_brace(bracket,lower,knee,Vector2(.31,.43),FRAME)
		_brace(bracket,knee,upper,Vector2(.29,.35),FRAME)
		_brace(bracket,lower+Vector3(side*.15,.08,-.22),upper+Vector3(side*.09,-.14,.08),Vector2(.10,.12),ALLOY).name = "LiftRamShield"
		Parts._block(bracket,Vector3(.14,.31,.24),Vector3(side*.69,.90,.28),BADGE).rotation.x = -.28
		Parts._tube(bracket,.28,.28,.17,upper+Vector3(side*.08,0,0),GASKET).rotation.z = PI*.5
		Parts._tube(bracket,.17,.17,.19,upper+Vector3(side*.10,0,0),ALLOY).rotation.z = PI*.5
		Parts._tube(bracket,.059,.059,.026,upper+Vector3(side*.21,0,0),signal_color,true).rotation.z = PI*.5
	var pitch := Node3D.new()
	pitch.name = "PitchTrunnion"
	pitch.position.y = HEAD_Y
	azimuth.add_child(pitch)
	Parts._tube(pitch,.127,.127,1.20,Vector3(0,-.15,.045),ALLOY).rotation.z = PI*.5
	Parts._block(pitch,Vector3(.47,.18,.36),Vector3(0,-.08,.043),GASKET).name = "GridlineMount"
	var display: Dictionary = artist.build_mounted_gridline(signal_color)
	var cosmetic: Node3D = display.model
	cosmetic.scale = Vector3.ONE*SCALE
	pitch.add_child(cosmetic)
	# The North Ramp's military-industrial finish is distinct from the
	# player's decorative wood and opal field model. Preserve signal lights
	# and coolant assemblies, which the Gridline finish already excludes.
	var decorated: Dictionary = GridlineFinish.apply(display)
	var gray_finishes: Dictionary = {}
	for piece: MeshInstance3D in decorated:
		var original := decorated[piece] as StandardMaterial3D
		if original == null:
			continue
		var key := original.albedo_color
		if not gray_finishes.has(key):
			var steel := StandardMaterial3D.new()
			var shade := clampf(key.get_luminance(),0.0,1.0)
			steel.albedo_color = Color("#30363b").lerp(Color("#7f878a"),shade)
			steel.metallic = .68
			steel.roughness = .43
			gray_finishes[key] = steel
		piece.material_override = gray_finishes[key]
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
	return {"pivot":azimuth,"pitch":pitch,"casing":casting,"tip":tip}

static func _brace(holder: Node3D,a: Vector3,b: Vector3,width: Vector2,color: Color) -> MeshInstance3D:
	var axis := b-a
	var arm := Parts._block(holder,Vector3(width.x,axis.length()+.10,width.y),(a+b)*.5,color)
	arm.basis = Basis(Quaternion(Vector3.UP,axis.normalized()))
	return arm
