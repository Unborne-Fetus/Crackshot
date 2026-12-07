extends SceneTree
## Controlled Compatibility-renderer witness. This is not full-game FPS.
const Beacons := preload("res://scripts/party_settlement_beacons.gd")
var viewport: SubViewport
var beacons: Node3D
var failures := 0
const FRAMES := 100

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures+=1
		printerr("CELEBRATION RENDER FAIL: ",reason)

func frame() -> void:
	await RenderingServer.frame_post_draw

func all_displays() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	result.assign(beacons.celebrations)
	result.append_array(beacons.meridian_celebrations)
	return result

func sample_pass(force_submission: bool) -> Dictionary:
	var submitted := 0
	var draws := 0
	var durations: Array[float] = []
	for i in FRAMES:
		# Identical clock, camera, fixture transforms and shading in both
		# passes. The control submits transparent billboards like v0.590.
		beacons.sweep=float(i)/float(FRAMES)*Beacons.CYCLE_SECONDS
		var start := Time.get_ticks_usec()
		beacons.tick(.2,1.0,.0001,1700.0)
		for display in all_displays():
			if force_submission:
				display.show()
			submitted+=int(display.visible)
		await frame()
		durations.append(float(Time.get_ticks_usec()-start)/1000.0)
		draws+=viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	durations.sort()
	return {"submitted":submitted,"draws":draws,"median_ms":durations[floori(FRAMES*.5)],"p95_ms":durations[95]}

func verify_compact_billboard(camera: Camera3D) -> void:
	# Isolate the same production material from the surrounding fixtures.
	beacons.hide()
	var display:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(195.0,195.0)
	display.mesh=quad
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://assets/party_celebration.gdshader")
	mat.set_shader_parameter("gain",1.0)
	display.material_override=mat
	viewport.add_child(display)
	display.hide()
	for i in 3:
		await frame()
	var background:=viewport.get_texture().get_image().get_data()
	display.show()
	var maximum_difference:=0
	var visible_cases:=0
	for distance in [300.0,1300.0]:
		display.position=camera.position+Vector3(0,0,-distance)
		for phase in [.015,.035,.12,.229,.23,.45]:
			mat.set_shader_parameter("progress",phase)
			mat.set_shader_parameter("compact_ascent",false)
			for i in 3:
				await frame()
			var control:=viewport.get_texture().get_image().get_data()
			mat.set_shader_parameter("compact_ascent",true)
			for i in 3:
				await frame()
			var optimized:=viewport.get_texture().get_image().get_data()
			check(control.size()==optimized.size() and control.size()>0,"valid comparison at phase %s depth %s" % [phase,distance])
			if control.size()!=optimized.size():
				continue
			visible_cases+=int(control!=background)
			var difference:=0
			for i in control.size():
				difference=maxi(difference,absi(int(control[i])-int(optimized[i])))
			maximum_difference=maxi(maximum_difference,difference)
			check(difference<=1,"compact billboard preserves pixel channels at phase %s depth %s (max difference %s)" % [phase,distance,difference])
	check(visible_cases==12,"every comparison contains a visible effect")
	print("CELEBRATION COMPACT WITNESS: ",visible_cases," visible cases; max channel difference ",maximum_difference,"; ascent quad area ratio 0.18")
	# Compare each decorative style during expansion, maturity and fading.
	# Include a remote projected fixture as well as near and midrange.
	mat.set_shader_parameter("compact_ascent",true)
	mat.set_shader_parameter("remote_min_angle",.052)
	mat.set_shader_parameter("effect_view_far",camera.far)
	var bloom_cases:=0
	var bloom_difference:=0
	var bloom_visible:=0
	for style in 4:
		mat.set_shader_parameter("burst_style",style)
		for distance in [300.0,1300.0,7600.0]:
			display.position=camera.position+Vector3(0,0,-distance)
			display.extra_cull_margin=50000.0
			for phase in [.23,.24,.26,.30,.36,.45,.65,.90]:
				mat.set_shader_parameter("progress",phase)
				mat.set_shader_parameter("compact_bloom",false)
				for i in 3:
					await frame()
				var control:=viewport.get_texture().get_image().get_data()
				mat.set_shader_parameter("compact_bloom",true)
				for i in 3:
					await frame()
				var optimized:=viewport.get_texture().get_image().get_data()
				check(control.size()==optimized.size() and control.size()>0,"valid bloom comparison")
				if control.size()!=optimized.size():
					continue
				bloom_cases+=1
				bloom_visible+=int(control!=background)
				var difference:=0
				for i in control.size():
					difference=maxi(difference,absi(int(control[i])-int(optimized[i])))
				bloom_difference=maxi(bloom_difference,difference)
				check(difference<=1,"bloom crop preserves style %s phase %s depth %s (max difference %s)" % [style,phase,distance,difference])
	check(bloom_cases==96 and bloom_visible==96,"all 96 bloom comparisons contain visible decoration")
	print("CELEBRATION BLOOM WITNESS: ",bloom_cases," cases; ",bloom_visible," visible; max channel difference ",bloom_difference)
	display.queue_free()
	beacons.show()
	await frame()

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		check(false,"requires actual Compatibility renderer")
		quit(1)
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	viewport=SubViewport.new()
	viewport.size=Vector2i(640,360)
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var env := WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#101822")
	viewport.add_child(env)
	var camera:=Camera3D.new()
	camera.far=1700.0
	camera.fov=65.0
	viewport.add_child(camera)
	camera.position=Vector3(0,300,1450)
	camera.look_at(Vector3(0,300,0))
	camera.make_current()
	beacons=Beacons.new()
	viewport.add_child(beacons)
	var coast: Array[Vector3]=[Vector3(-500,0,0),Vector3(-160,0,0),Vector3(180,0,0),Vector3(500,0,0)]
	var ship: Array[Vector3]=[Vector3(-300,0,100),Vector3(0,0,100),Vector3(300,0,100)]
	beacons.build(coast,ship)
	# First verify identical rendered pixels when a tail is skipped.
	beacons.sweep=.985*Beacons.CYCLE_SECONDS
	beacons.tick(.2,1.0,.0001,camera.far)
	check(not beacons.celebrations[0].visible,"control includes a transparent tail")
	for i in 8:
		await frame()
	var optimized_image:=viewport.get_texture().get_image()
	var hidden_count:=0
	for display in all_displays():
		if not display.visible:
			hidden_count+=1
			display.show()
	for i in 5:
		await frame()
	var control_image:=viewport.get_texture().get_image()
	check(hidden_count>0 and not optimized_image.is_empty() and not control_image.is_empty(),"valid rendered comparison")
	check(optimized_image.get_data()==control_image.get_data(),"transparent submissions do not change any rendered pixels")
	await verify_compact_billboard(camera)
	# Warm the renderer; then alternate order to reduce warm-up bias.
	await sample_pass(false)
	var old_a:=await sample_pass(true)
	var new_a:=await sample_pass(false)
	var new_b:=await sample_pass(false)
	var old_b:=await sample_pass(true)
	var control_draws:int=old_a.draws+old_b.draws
	var optimized_draws:int=new_a.draws+new_b.draws
	var control_submissions:int=old_a.submitted+old_b.submitted
	var optimized_submissions:int=new_a.submitted+new_b.submitted
	print("CELEBRATION RENDER WITNESS control=",old_a," / ",old_b," optimized=",new_a," / ",new_b)
	print("CELEBRATION RENDER TOTAL submissions ",control_submissions," -> ",optimized_submissions,"; visible draw calls ",control_draws," -> ",optimized_draws)
	check(control_submissions==FRAMES*2*all_displays().size(),"control submits every decorative billboard")
	check(optimized_submissions<control_submissions,"optimization reduces actual submitted billboards")
	check(control_draws>0 and optimized_draws>0,"real renderer reports nonzero draw calls")
	check(optimized_draws<control_draws,"transparent suppression reduces rendered draw calls")
	# Times are observational only: shared CI software rendering is not
	# representative of a player's Windows GPU and no speed threshold is set.
	if failures==0:
		print("CRACKSHOT CELEBRATION RENDER PASS: identical tail pixels and reduced actual draw submissions")
	quit(int(failures>0))
