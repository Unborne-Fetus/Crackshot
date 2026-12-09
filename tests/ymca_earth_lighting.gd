extends SceneTree
## Headless checks the real deployed payload; the Compatibility renderer
## also compares the exact material against its old response to show lamps.
const Hub := preload("res://scenes/meridian_twin_keels.tscn")
const EarthFinish := preload("res://assets/party_mirror_ball.gdshader")
var failed := 0
var viewport: SubViewport


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, description: String) -> void:
	if not ok:
		failed += 1
		printerr("YMCA EARTH LIGHTING FAIL: ",description)


func _sample(image: Image, other: Image) -> Vector2:
	var changed := 0
	var amount := 0.0
	for y in range(54,486,3):
		for x in range(155,805,3):
			var a := image.get_pixel(x,y)
			var b := other.get_pixel(x,y)
			var d := Vector3(a.r-b.r,a.g-b.g,a.b-b.b).length()
			if d>.015:
				changed += 1
				amount += d
	return Vector2(changed,amount)


func _frame() -> Image:
	for i in 5:
		await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()


func _render(material: ShaderMaterial, sphere: Mesh) -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(960,540)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#11182c")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#284166")
	env.environment.ambient_light_energy = .08
	viewport.add_child(env)
	var camera := Camera3D.new()
	camera.position = Vector3(0,-163,890)
	camera.fov = 62.0
	camera.far = 3800.0
	viewport.add_child(camera)
	camera.look_at(Vector3.ZERO)
	camera.make_current()
	var globe := MeshInstance3D.new()
	globe.mesh = sphere
	globe.material_override = material
	viewport.add_child(globe)
	var lamp := SpotLight3D.new()
	lamp.position = Vector3(52,-20,677)
	lamp.spot_range = 1200.0
	lamp.spot_angle = 20.0
	lamp.spot_attenuation = .6
	lamp.light_energy = 12.0
	lamp.light_color = Color("#00daff")
	viewport.add_child(lamp)
	lamp.look_at(Vector3(35,-5,116))
	# The exact same shader, folding model, scene, and camera, with only
	# our contribution and removal of uncontrolled external shine reverted.
	var old_shader := Shader.new()
	var replaced := EarthFinish.code.replace(
		"if (folding_tiles) {\n\t\t\t// A black zero-specular", "if (false) {\n\t\t\t// A black zero-specular")
	check(replaced!=EarthFinish.code,"old-shader control reverts only the lighting correction")
	old_shader.code = replaced
	var control := ShaderMaterial.new()
	control.shader = old_shader
	for parameter in [&"folding_tiles",&"unfold",&"shell_radius",&"packed_panel_scale",&"landmark_deployed",&"palette_phase"]:
		control.set_shader_parameter(parameter,material.get_shader_parameter(parameter))
	globe.material_override = control
	lamp.hide()
	var old_dark := await _frame()
	lamp.show()
	var old_light := await _frame()
	globe.material_override = material
	var new_light := await _frame()
	lamp.hide()
	var new_dark := await _frame()
	var previous := _sample(old_light,old_dark)
	var actual := _sample(new_light,new_dark)
	print("YMCA EARTH LIGHT RESPONSE: original ",previous," vs corrected ",actual)
	check(previous.x>80 and previous.y>5.0,"original flat-lit foil visibly picks up the strong cyan beam")
	check(actual.x<previous.x*.05 and actual.y<previous.y*.04,"strong external beam does not wash out the corrected globe")
	# Compare against only the authored shine disabled. This is not an
	# unlit, flat projection: the controlled view catches a specular sweep.
	var matte_shader := Shader.new()
	matte_shader.code = EarthFinish.code.replace("float gloss=.13", "float gloss=0.0*.13").replace("+.17*pow(reflected,24.0)","+0.0*pow(reflected,24.0)")
	var matte := ShaderMaterial.new()
	matte.shader = matte_shader
	for parameter in [&"folding_tiles",&"unfold",&"shell_radius",&"packed_panel_scale",&"landmark_deployed",&"palette_phase"]:
		matte.set_shader_parameter(parameter,material.get_shader_parameter(parameter))
	globe.material_override = matte
	var flat := await _frame()
	var polish := _sample(flat,new_dark)
	print("YMCA EARTH GLOSS: ",polish)
	check(polish.x>40 and polish.y>1.0,"bounded lighting retains visible glossy highlights")
	viewport.free()


func _run() -> void:
	var hub := Hub.instantiate()
	root.add_child(hub)
	for i in 160:
		hub.set_underside_rainbow(true,.1)
	var ball: MeshInstance3D = hub._party_ball
	var material := ball.material_override as ShaderMaterial
	check(ball.visible and hub._party_ball_unfold>=1.0 and material.shader==EarthFinish
		and bool(material.get_shader_parameter(&"folding_tiles")),"live YMCA deploys the production Earth material")
	var active_spots := 0
	for lamp: SpotLight3D in hub._party_reflections:
		active_spots += int(lamp.visible and lamp.light_energy>11.0)
	check(active_spots==12,"original show projection lights continue illuminating the surroundings")
	check(ball.mesh.get_aabb().size.length()>1000.0 and hub._party_ball_solid.collision_layer==1,
		"full-sized tiled globe and deployed collision stay unchanged")
	var sphere := ball.mesh
	var standalone := material.duplicate() as ShaderMaterial
	hub.free()
	if DisplayServer.get_name()!="headless":
		await _render(standalone,sphere)
	else:
		print("YMCA EARTH LIGHTING NOTE: runtime assembly verified; pixel test requires Compatibility display")
	if failed==0:
		print("CRACKSHOT YMCA EARTH LIGHTING PASS")
	quit(int(failed>0))
