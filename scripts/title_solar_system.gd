extends SubViewportContainer
## Lightweight orbital view. Uses actual 3D meshes and the same two sky-detail
## source packets as the gameplay sky; it isn't a baked menu image.

const BODY_SHADER := preload("res://shaders/title_solar_planet.gdshader")
const SKY_DETAIL := preload("res://art/basin_planet_detail.png")
const DISPLAY := [
	["PlayableWorld",Vector3(-1.44,-.76,.28),1.22],
	["RingedGiant",Vector3(1.36,.88,-.50),.92],
	["CrateredSatellite",Vector3(-2.37,1.27,-.44),.46],
	["VerdantPlanet",Vector3(2.49,-1.19,-.22),.66],
]

var render_view: SubViewport
var stage: Node3D
var bodies: Array[MeshInstance3D] = []
var survey: ImageTexture
var source_world: Node

func setup(world: Node) -> void:
	name = "LiveSolarSystem"
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	source_world = world
	render_view = SubViewport.new()
	render_view.name = "OrbitalRender"
	render_view.size = Vector2i(600,420)
	render_view.own_world_3d = true
	render_view.handle_input_locally = false
	render_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(render_view)
	stage = Node3D.new()
	render_view.add_child(stage)
	var camera := Camera3D.new()
	camera.position = Vector3(0,0,10)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 7.8
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	stage.add_child(camera)
	camera.make_current()
	var world_env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#0c121b")
	world_env.environment = environment
	stage.add_child(world_env)
	for i in DISPLAY.size():
		var spec: Array = DISPLAY[i]
		var body := MeshInstance3D.new()
		body.name = spec[0]
		body.position = spec[1]
		var sphere := SphereMesh.new()
		sphere.radius = spec[2]
		sphere.height = 2.0*sphere.radius
		sphere.radial_segments = 64
		sphere.rings = 32
		body.mesh = sphere
		var finish := ShaderMaterial.new()
		finish.shader = BODY_SHADER
		finish.set_shader_parameter(&"sky_detail",SKY_DETAIL)
		finish.set_shader_parameter(&"body_kind",i)
		body.material_override = finish
		bodies.append(body)
		stage.add_child(body)
	_add_star()
	_add_rings(bodies[1])
	_add_stars()
	visibility_changed.connect(_visibility)
	resized.connect(_fit)
	_visibility()

func _add_star() -> void:
	var star := MeshInstance3D.new()
	star.name = "SystemStar"
	var sphere := SphereMesh.new()
	sphere.radius = .18
	sphere.height = .36
	star.mesh = sphere
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color("#ffe0ac")
	star.material_override = m
	stage.add_child(star)
	star.position = Vector3(-.96,.74,-2.0)
	for i in 3:
		var halo := _ellipse(0.22+i*.10,0.22+i*.10,Color(1.0,.67,.32,.32-float(i)*.08))
		stage.add_child(halo)
		halo.position = star.position

func _add_rings(giant: MeshInstance3D) -> void:
	var ring_plane := Node3D.new()
	ring_plane.name = "SkyGiantRings"
	giant.add_child(ring_plane)
	ring_plane.rotation_degrees = Vector3(62,0,-29)
	for i in 7:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 1.22+i*.051
		torus.outer_radius = torus.inner_radius+.035
		torus.rings = 96
		torus.ring_segments = 6
		ring.mesh = torus
		ring.rotation_degrees.x = 90
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color("#c9a788").lerp(Color("#776e86"),float(i)/8.0)
		ring.material_override = material
		ring_plane.add_child(ring)
	for i in 4:
		var orbit := _ellipse(1.08+i*.62,.46+i*.26,Color(0.63,.71,.77,.29-float(i)*.043))
		stage.add_child(orbit)
		orbit.position = Vector3(.06,.19,-2.8)
		orbit.rotation_degrees.z = 17

func _ellipse(rx: float, ry: float, color: Color) -> MeshInstance3D:
	var shape := ImmediateMesh.new()
	shape.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in range(97):
		var angle := float(i)*TAU/96.0
		shape.surface_add_vertex(Vector3(cos(angle)*rx,sin(angle)*ry,0))
	shape.surface_end()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	var view := MeshInstance3D.new()
	view.mesh = shape
	view.material_override = material
	return view

func _add_stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 63018
	var geometry := ImmediateMesh.new()
	geometry.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 175:
		var center := Vector3(rng.randf_range(-5.0,5.0),rng.randf_range(-4.0,4.0),-4.0)
		var dot_size := rng.randf_range(.003,.013)
		geometry.surface_set_color(Color("#c2d3e0")*rng.randf_range(.36,.90))
		geometry.surface_add_vertex(center+Vector3(-dot_size,-dot_size,0))
		geometry.surface_add_vertex(center+Vector3(0,dot_size,0))
		geometry.surface_add_vertex(center+Vector3(dot_size,-dot_size,0))
	geometry.surface_end()
	var starfield := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	starfield.mesh = geometry
	starfield.material_override = material
	stage.add_child(starfield)

func _fit() -> void:
	if not is_instance_valid(render_view):
		return
	# Stretch scales the 3D framing to the physical UI resolution. Keep a
	# single render on visibility/resize rather than an always-running scene.
	stretch_shrink = clampi(ceili(maxf(size.x/1440.0,size.y/1080.0)),1,4)
	var camera := render_view.get_camera_3d()
	camera.size = maxf(7.45,5.0*size.x/maxf(1.0,size.y))
	_visibility()

func _visibility() -> void:
	if not is_instance_valid(render_view):
		return
	if not is_visible_in_tree():
		render_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if survey==null and is_instance_valid(source_world):
		survey = source_world.title_survey_texture()
		bodies[0].material_override.set_shader_parameter(&"basin_survey",survey)
	render_view.render_target_update_mode = SubViewport.UPDATE_ONCE
