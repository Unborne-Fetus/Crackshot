extends RefCounted
## A single instanced burst per contact, with gravity and fading sparks.
static func burst(parent: Node3D, point: Vector3, tint: Color, count := 22, smoke := false) -> void:
	if DisplayServer.get_name()=="headless" or not parent.is_inside_tree():
		return
	var spray := CPUParticles3D.new()
	var mesh: PrimitiveMesh
	if smoke:
		mesh = QuadMesh.new()
		mesh.size = Vector2(.28,.28)
	else:
		mesh = BoxMesh.new()
		mesh.size = Vector3(.012,.012,.067)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if smoke:
		paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		paint.albedo_texture = haze()
		spray.scale_amount_min = .39
		spray.scale_amount_max = 1.24
	mesh.material = paint
	spray.mesh = mesh
	spray.amount = count
	spray.one_shot = true
	spray.explosiveness = .98
	spray.direction = Vector3(0,.65,1.)
	spray.spread = 86.
	spray.gravity = Vector3(0,-12.,0.) if not smoke else Vector3(.8,.4,0.)
	spray.initial_velocity_min = 1.25 if not smoke else .2
	spray.initial_velocity_max = 4.7 if not smoke else 1.6
	spray.lifetime = .47
	spray.color_ramp = Gradient.new()
	spray.color_ramp.offsets = PackedFloat32Array([0.,.18,1.])
	if smoke:
		spray.color_ramp.colors = PackedColorArray([Color(tint,.07),Color(tint,.37),Color(tint,0.)])
	else:
		spray.color_ramp.colors = PackedColorArray([Color.WHITE,tint,Color(tint,0.)])
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.finished.connect(spray.queue_free)
	parent.add_child(spray)
	spray.top_level = true
	spray.global_position = point
	spray.restart()

static var _haze: GradientTexture2D

static func haze() -> Texture2D:
	if not _haze:
		_haze = GradientTexture2D.new()
		_haze.fill = GradientTexture2D.FILL_RADIAL
		_haze.fill_from = Vector2(.5,.5)
		_haze.fill_to = Vector2(1.,.5)
		_haze.gradient = Gradient.new()
		_haze.gradient.offsets = PackedFloat32Array([0.,.42,1.])
		_haze.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.45),Color(1,1,1,0)])
	return _haze
