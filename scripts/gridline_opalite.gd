extends RefCounted
## A fitted optical vessel and damped liquid simulation for the Gridline.
const Coolant := preload("res://shaders/gridline_coolant.gdshader")
const OpalFire := preload("res://shaders/gridline_opal_fire.gdshader")
const WINE_CRIMSON := Color("#7e0820")
const TRACER_ALBEDO := Color("#76071c")
const TRACER_EMISSION := .89
const TELEPORT_DISTANCE := 2.6
var tilt := Vector2.ZERO
var _velocity := Vector2.ZERO
var _wave := 0.0
var _phase := 0.0
var _last_position := Vector3.ZERO
var _last_velocity := Vector3.ZERO
var _seeded := false
var _rig_mount: Node3D
var _water: Array[ShaderMaterial] = []

func install(rig:Dictionary) -> void:
	var module: Node3D = rig.coolant
	_rig_mount = module
	var source: MeshInstance3D
	var housing: MeshInstance3D
	var bridge: Node = rig.chassis.get_node("RepeaterBridge")
	for holder: Node in [bridge,module]:
		for node: Node in holder.get_children():
			var part := node as MeshInstance3D
			if part==null:
				continue
			if holder==module and part.mesh is CylinderMesh and is_equal_approx(part.position.z,.002):
				source=part
			var old := part.material_override as StandardMaterial3D
			if old==null or not old.emission_enabled:
				continue
			var red := old.duplicate() as StandardMaterial3D
			red.albedo_color=Color("#690517")
			red.emission=WINE_CRIMSON
			red.emission_energy_multiplier=.65
			part.material_override=red
			if holder==module:
				housing=part
	if source==null or housing==null:
		push_error("Gridline coolant vessel cannot locate the factory mount and indicator")
		return
	for child: Node in module.get_children():
		if child is MeshInstance3D:
			child.visible=child==housing
	_add_inner_volume(module,source)
	var shell := CapsuleMesh.new()
	shell.radius=.045
	shell.height=.259
	shell.radial_segments=32
	shell.rings=10
	var skin := ShaderMaterial.new()
	skin.shader=OpalFire
	skin.render_priority=3
	var piece := MeshInstance3D.new()
	piece.name=&"WholeOpaliteTank"
	piece.mesh=shell
	piece.position=source.position
	piece.rotation.x=PI*.5
	piece.material_override=skin
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	module.add_child(piece)
	var frame := BoxMesh.new()
	frame.size=Vector3(.025,.033,.163)
	var bracket := MeshInstance3D.new()
	bracket.name=&"UnderTankMount"
	bracket.mesh=frame
	bracket.position=Vector3(.019,-.037,-.004)
	var steel := StandardMaterial3D.new()
	steel.albedo_color=Color("#4b463f")
	steel.metallic=.48
	steel.roughness=.51
	bracket.material_override=steel
	bracket.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	module.add_child(bracket)

func _add_inner_volume(module:Node3D,shell:MeshInstance3D) -> void:
	var space:=Node3D.new()
	space.name=&"ClearCoolant"
	space.position=shell.position
	module.add_child(space)
	var wall:=CylinderMesh.new()
	wall.height=.206
	wall.top_radius=.032
	wall.bottom_radius=.032
	wall.radial_segments=24
	var fluid:=MeshInstance3D.new()
	fluid.name=&"InnerLiquidVolume"
	fluid.mesh=wall
	fluid.rotation.x=PI*.5
	fluid.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	space.add_child(fluid)
	_bind(fluid,false,1)
	var plane:=PlaneMesh.new()
	plane.size=Vector2(.064,.206)
	plane.subdivide_width=8
	plane.subdivide_depth=30
	var cap:=MeshInstance3D.new()
	cap.name=&"MovingMeniscus"
	cap.mesh=plane
	cap.custom_aabb=AABB(Vector3(-.04,-.042,-.11),Vector3(.08,.085,.22))
	cap.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	space.add_child(cap)
	_bind(cap,true,2)

func _bind(piece:MeshInstance3D,top:bool,priority:int) -> void:
	var mat:=ShaderMaterial.new()
	mat.shader=Coolant
	mat.render_priority=priority
	mat.set_shader_parameter(&"free_surface",top)
	piece.material_override=mat
	_water.append(mat)

func reset() -> void:
	if not _seeded:
		return
	_seeded=false
	_last_velocity=Vector3.ZERO
	_velocity=Vector2.ZERO
	tilt=Vector2.ZERO
	_wave=0.0
	_phase=0.0
	_write_surface()

func tick(delta:float,visible:bool) -> void:
	if not visible or not is_instance_valid(_rig_mount) or not _rig_mount.is_visible_in_tree():
		reset()
		return
	if _seeded and _rig_mount.global_position.distance_to(_last_position)>TELEPORT_DISTANCE:
		reset()
	sample(delta)

func sample(delta:float) -> void:
	# Transform and apparent gravity are sampled from the actual moving
	# mount; the secondary ripple receives only acceleration energy.
	if not _seeded:
		_seeded=true
		_last_position=_rig_mount.global_position
		return
	var dt:=clampf(delta,.008,.040)
	var velocity:=(_rig_mount.global_position-_last_position)/dt
	var acceleration:=(velocity-_last_velocity)/dt
	_last_velocity=velocity
	_last_position=_rig_mount.global_position
	# Rotation of the player camera and local advance/sidestep influence
	# the same surface, without a texture time offset.
	var local:=_rig_mount.global_basis.inverse()*(Vector3.UP*9.8+acceleration.limit_length(18.0)*.76)
	var safe:=maxf(7.5,absf(local.y))
	var target:=Vector2(-local.x,-local.z)/safe
	target.x=clampf(target.x,-.28,.28)
	target.y=clampf(target.y,-.22,.22)
	_velocity+=(target-tilt)*53.0*dt
	_velocity*=exp(-5.1*dt)
	tilt+=_velocity*dt
	tilt.x=clampf(tilt.x,-.27,.27)
	tilt.y=clampf(tilt.y,-.23,.23)
	_wave=move_toward(_wave,minf(.0055,acceleration.length()*.00028),dt*.040)
	_phase+=dt*(3.2+_wave*190.0)
	_write_surface()

func _write_surface() -> void:
	for mat:ShaderMaterial in _water:
		mat.set_shader_parameter(&"tilt",tilt)
		mat.set_shader_parameter(&"traveling_wave",_wave)
		mat.set_shader_parameter(&"wave_phase",_phase)
