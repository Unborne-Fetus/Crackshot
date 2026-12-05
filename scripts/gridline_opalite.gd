extends RefCounted
## A fitted optical vessel and damped liquid simulation for the Gridline.
const Coolant := preload("res://shaders/gridline_coolant.gdshader")
const OpalFire := preload("res://shaders/gridline_opal_fire.gdshader")
const WINE_CRIMSON := Color("#7e0820")
const TRACER_ALBEDO := Color("#76071c")
const TRACER_EMISSION := .89
const TELEPORT_DISTANCE := 2.6
const WHITE_OPAL := Color("#f4f5f6")
var tilt := Vector2.ZERO
var _velocity := Vector2.ZERO
var _wave := 0.0
var _phase := 0.0
var _last_position := Vector3.ZERO
var _last_velocity := Vector3.ZERO
var _seeded := false
var _rig_mount: Node3D
var _water: Array[ShaderMaterial] = []
var _standard: Node3D
var _super_water: Array[ShaderMaterial] = []
var _super_fill := -1.0

func install(rig:Dictionary) -> void:
	var module: Node3D = rig.coolant
	_rig_mount = module
	_standard=rig.standard_coolant
	var bridge: Node = rig.chassis.get_node("RepeaterBridge")
	for node: Node in bridge.get_children():
		var part := node as MeshInstance3D
		if part==null:
			continue
		var old := part.material_override as StandardMaterial3D
		if old==null or not old.emission_enabled:
			continue
		var red := old.duplicate() as StandardMaterial3D
		red.albedo_color=Color("#690517")
		red.emission=WINE_CRIMSON
		red.emission_energy_multiplier=.65
		part.material_override=red
	_add_vessel(module,true)
	_add_vessel(_standard,false)

func _add_vessel(module:Node3D, vertical:bool) -> void:
	var shell := CapsuleMesh.new()
	shell.radius=.048 if vertical else .027
	shell.height=.213 if vertical else .149
	shell.radial_segments=32
	shell.rings=10
	var skin := ShaderMaterial.new()
	skin.shader=OpalFire
	skin.render_priority=3
	skin.set_shader_parameter(&"opal_body",WHITE_OPAL)
	skin.set_shader_parameter(&"pearl_strength",.58 if vertical else .49)
	var piece := MeshInstance3D.new()
	piece.name=&"WholeOpaliteTank"
	piece.mesh=shell
	piece.rotation.x=0.0 if vertical else PI*.5
	piece.material_override=skin
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	module.add_child(piece)
	var space:=Node3D.new()
	space.name=&"ClearCoolant"
	module.add_child(space)
	# The small capsule uses a uniformly smaller version of the same fluid
	# volume. Simulation planes remain in the bottle's own local axes.
	if not vertical:
		space.scale=Vector3.ONE*.59
	var wall:=CylinderMesh.new()
	wall.height=.175 if vertical else .206
	wall.top_radius=.034 if vertical else .032
	wall.bottom_radius=wall.top_radius
	wall.radial_segments=24
	var fluid:=MeshInstance3D.new()
	fluid.name=&"InnerLiquidVolume"
	fluid.mesh=wall
	fluid.rotation.x=0.0 if vertical else PI*.5
	fluid.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	space.add_child(fluid)
	_bind(fluid,false,1,vertical)
	var plane:=PlaneMesh.new()
	plane.size=Vector2(.068,.068) if vertical else Vector2(.064,.206)
	plane.subdivide_width=10
	plane.subdivide_depth=12 if vertical else 30
	var cap:=MeshInstance3D.new()
	cap.name=&"MovingMeniscus"
	cap.mesh=plane
	cap.custom_aabb=AABB(Vector3(-.043,-.10,-.11),Vector3(.086,.20,.22))
	cap.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	space.add_child(cap)
	_bind(cap,true,2,vertical)

func _bind(piece:MeshInstance3D,top:bool,priority:int,vertical:bool) -> void:
	var mat:=ShaderMaterial.new()
	mat.shader=Coolant
	mat.render_priority=priority
	mat.set_shader_parameter(&"free_surface",top)
	mat.set_shader_parameter(&"vertical_vessel",vertical)
	mat.set_shader_parameter(&"level",.004)
	mat.set_shader_parameter(&"fill_visibility",1.0)
	if vertical:
		_super_water.append(mat)
		mat.set_shader_parameter(&"level",-.089)
		mat.set_shader_parameter(&"fill_visibility",0.0)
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

func sync_super_fill(remaining_fraction:float) -> void:
	# The fill height is read from the authoritative timer, not a second
	# timer here. Holstering the gun or switching slots cannot refill it.
	var fraction:=clampf(remaining_fraction,0.0,1.0)
	if is_equal_approx(fraction,_super_fill):
		return
	_super_fill=fraction
	for mat:ShaderMaterial in _super_water:
		mat.set_shader_parameter(&"level",lerpf(-.089,.074,fraction))
		mat.set_shader_parameter(&"fill_visibility",smoothstep(0.0,.036,fraction))

func tick(delta:float,visible:bool,remaining_fraction:float) -> void:
	sync_super_fill(remaining_fraction)
	if not visible or not is_instance_valid(_rig_mount) or not _standard.is_visible_in_tree():
		reset()
		return
	if _seeded and _standard.global_position.distance_to(_last_position)>TELEPORT_DISTANCE:
		reset()
	sample(delta)

func sample(delta:float) -> void:
	# Transform and apparent gravity are sampled from the actual moving
	# mount; the secondary ripple receives only acceleration energy.
	if not _seeded:
		_seeded=true
		_last_position=_standard.global_position
		return
	var dt:=clampf(delta,.008,.040)
	var velocity:=(_standard.global_position-_last_position)/dt
	var acceleration:=(velocity-_last_velocity)/dt
	_last_velocity=velocity
	_last_position=_standard.global_position
	# Rotation of the player camera and local advance/sidestep influence
	# the same surface, without a texture time offset.
	var local:=_standard.global_basis.inverse()*(Vector3.UP*9.8+acceleration.limit_length(18.0)*.76)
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
