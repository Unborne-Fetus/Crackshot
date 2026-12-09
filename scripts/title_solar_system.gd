extends SubViewportContainer
## Lightweight orbital view. Uses actual 3D meshes and the same two sky-detail
## source packets as the gameplay sky; it isn't a baked menu image.

const BODY_SHADER := preload("res://shaders/title_solar_planet.gdshader")
const SUN_SHADER := preload("res://shaders/title_solar_sun.gdshader")
const SKY_DETAIL := preload("res://art/basin_planet_detail.png")
# Indexed by shader material, not orbital order. The rocky world is
# nearest, then Ashfall Basin, Verdant, and the ringed giant.
const DISPLAY := [
	["PlayableWorld",4.05,.72,330.0,2.58],
	["RingedGiant",8.50,.85,540.0,.60],
	["CrateredSatellite",2.35,.38,240.0,5.76],
	["VerdantPlanet",5.85,.58,420.0,4.80],
]
const ORBIT_Y_SCALE := .83
const ORBIT_DEPTH_SCALE := .557763
const ORBIT_ROLL := .19
const SUN_RADIUS := 1.23
# Encloses the entire tilted outer orbit plus the ring mesh and a safe margin.
const FRAME_HALF_EXTENT := Vector2(10.45,9.14)
const RING_ENVELOPE := 1.43
const REDRAW_PERIOD := 1.0/30.0

var elapsed := 0.0
var next_redraw := 0.0
var render_view: SubViewport
var stage: Node3D
var bodies: Array[MeshInstance3D] = []
var survey: ImageTexture
var source_world: Node
var focus: Rect2
var vertical_menu := false
var nebula: MeshInstance3D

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
	camera.position = Vector3(0,0,22)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = FRAME_HALF_EXTENT.x*2.0
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	stage.add_child(camera)
	camera.make_current()
	var world_env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#080b18")
	world_env.environment = environment
	stage.add_child(world_env)
	for i in DISPLAY.size():
		var spec: Array = DISPLAY[i]
		var body := MeshInstance3D.new()
		body.name = spec[0]
		body.position = orbit_position(i,0.0)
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
	_add_nebula()
	visibility_changed.connect(_visibility)
	resized.connect(_fit)
	_visibility()

static func orbit_position(body_kind: int, seconds: float) -> Vector3:
	var spec: Array = DISPLAY[body_kind]
	var angle: float = spec[4]+fposmod(seconds,spec[3])*TAU/spec[3]
	return _orbit_point(spec[1],angle)

static func _orbit_point(radius: float, angle: float) -> Vector3:
	var projected := Vector2(cos(angle),sin(angle)*ORBIT_Y_SCALE).rotated(ORBIT_ROLL)*radius
	return Vector3(projected.x,projected.y,sin(angle)*ORBIT_DEPTH_SCALE*radius)

func _place_bodies() -> void:
	for i in bodies.size():
		var body := bodies[i]
		body.position = orbit_position(i,elapsed)
		var sunlight := -body.position
		# A soft camera-side fill keeps the terrain readable during crescent phases.
		sunlight = sunlight.normalized()+Vector3(0,0,.85)
		body.material_override.set_shader_parameter(&"local_sun",sunlight.normalized())

func _process(delta: float) -> void:
	elapsed += delta
	next_redraw -= delta
	if next_redraw>0.0:
		return
	next_redraw = REDRAW_PERIOD+fmod(next_redraw,REDRAW_PERIOD)
	_place_bodies()
	render_view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _add_star() -> void:
	var star := MeshInstance3D.new()
	star.name = "SystemStar"
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE*(2.0*SUN_RADIUS/.61)
	star.mesh = disc
	var sun_finish := ShaderMaterial.new()
	sun_finish.shader = SUN_SHADER
	star.material_override = sun_finish
	stage.add_child(star)

func _add_nebula() -> void:
	nebula = MeshInstance3D.new()
	nebula.name = "Nebula"
	var backdrop := QuadMesh.new()
	backdrop.size = Vector2.ONE
	nebula.mesh = backdrop
	nebula.position.z = -8.0
	var finish := ShaderMaterial.new()
	finish.shader = SUN_SHADER
	finish.set_shader_parameter(&"nebula",true)
	nebula.material_override = finish
	stage.add_child(nebula)

func _add_rings(giant: MeshInstance3D) -> void:
	var ring_plane := Node3D.new()
	ring_plane.name = "SkyGiantRings"
	giant.add_child(ring_plane)
	ring_plane.rotation_degrees = Vector3(62,0,-29)
	for i in 7:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 1.055+i*.054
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
	for j in DISPLAY.size():
		var orbit := _orbit_guide(DISPLAY[j][1],Color(.52,.60,.77,.32))
		orbit.name = "OrbitGuide%d"%j
		stage.add_child(orbit)

func _orbit_guide(radius: float, color: Color) -> MeshInstance3D:
	var shape := ImmediateMesh.new()
	shape.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in range(193):
		var angle := float(i)*TAU/192.0
		var point := _orbit_point(radius,angle)
		# Track the real trajectory in screen space, while keeping guides behind bodies.
		shape.surface_add_vertex(Vector3(point.x,point.y,-6.0))
	shape.surface_end()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	var guide := MeshInstance3D.new()
	guide.mesh = shape
	guide.material_override = material
	return guide

func frame_orbits(area: Rect2, vertical: bool) -> void:
	focus = area
	vertical_menu = vertical
	_fit()

func _fit() -> void:
	if not is_instance_valid(render_view) or size.x<1.0 or size.y<1.0:
		return
	# Draw sharp at common resolutions, cap the pixel cost of large displays.
	stretch_shrink = clampi(ceili(maxf(size.x/1920.0,size.y/1200.0)),1,16)
	var camera := render_view.get_camera_3d()
	# Reserve a small amount under the artwork for its landscape caption.
	var safe := focus if focus.has_area() else Rect2(Vector2.ZERO,size)
	if not vertical_menu:
		safe.size.y -= minf(66.0,safe.size.y*.15)
	var pixels_per_unit := maxf(.001,minf(safe.size.x/FRAME_HALF_EXTENT.x,safe.size.y/FRAME_HALF_EXTENT.y)*.5)
	# Pan the orthographic camera rather than cropping out the sides of its
	# viewport. Planets have unchanged shapes at every window aspect ratio.
	var render_aspect := float(render_view.size.x)/maxf(1.0,render_view.size.y)
	var width := size.x/pixels_per_unit
	var height := width/maxf(.001,render_aspect)
	camera.size = width
	var offset := (safe.get_center()-size*.5)/pixels_per_unit
	camera.position.x = -offset.x
	camera.position.y = offset.y*height*pixels_per_unit/size.y
	nebula.position.x = camera.position.x
	nebula.position.y = camera.position.y
	nebula.scale = Vector3(width*1.012,height*1.012,1.0)
	nebula.material_override.set_shader_parameter(&"screen_aspect",render_aspect)
	_visibility()

func _visibility() -> void:
	if not is_instance_valid(render_view):
		return
	var active := is_visible_in_tree()
	set_process(active)
	if not active:
		render_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if survey==null and is_instance_valid(source_world):
		survey = source_world.title_survey_texture()
		bodies[0].material_override.set_shader_parameter(&"basin_survey",survey)
	_place_bodies()
	next_redraw = REDRAW_PERIOD
	render_view.render_target_update_mode = SubViewport.UPDATE_ONCE
