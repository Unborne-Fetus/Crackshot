extends SceneTree
## A real Compatibility shader gate for the pack and its MultiMesh id path.
## CI should lack an audio/input requirement; headless is intentionally rejected.
const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const Bore := preload("res://scripts/frontier_tunnels.gd")
const Road := preload("res://scripts/frontier_road.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const SurfaceShader := preload("res://shaders/surface_workshop.gdshader")
const Out := "build/surface-render/"
var fail := ""

func _initialize() -> void:
	call_deferred("_run")

func _frame() -> Image:
	for i in range(4):
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _count(left: Image, right: Image, center: float) -> int:
	var count := 0
	for y in range(roundi(right.get_height()*.35),roundi(right.get_height()*.65),3):
		for x in range(roundi(right.get_width()*(center-.059)),roundi(right.get_width()*(center+.059)),3):
			var a := left.get_pixel(x,y)
			var b := right.get_pixel(x,y)
			count += int(absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>.07)
	return count

# The free atlas tail holds eleven approved studies. A single screenshot
# covers every new slot, including the last column of the last row.
func _capture_studies(plates: MultiMesh, mats: ShaderMaterial, cam: Camera3D) -> bool:
	const FIRST_STUDY := 69
	const STUDY_COUNT := 11
	if Catalog.IDS.size()!=FIRST_STUDY+STUDY_COUNT:
		return false
	plates.instance_count=STUDY_COUNT
	for i in range(STUDY_COUNT):
		var row := floorf(float(i)/6.0)
		var column := float(i%6)
		var x := (column-2.5)*1.54
		var y := (0.5-row)*1.85
		var id := FIRST_STUDY+i
		plates.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(x,y,0.)))
		plates.set_instance_custom_data(i,Color((float(id)+.5)/128.0,0.,0.,0.))
	cam.size=6.55
	mats.set_shader_parameter(&"surface_instanced_id",false)
	mats.set_shader_parameter(&"surface_emissive",false)
	var before := await _frame()
	mats.set_shader_parameter(&"surface_instanced_id",true)
	var after := await _frame()
	mats.set_shader_parameter(&"surface_emissive",true)
	var lit := await _frame()
	if before == null or after == null or lit == null or before.is_empty() or after.is_empty() or lit.is_empty():
		return false
	for i in range(STUDY_COUNT):
		var id := FIRST_STUDY+i
		var x := roundi((.5+(float(i%6)-2.5)*1.54/(6.55*1.5))*after.get_width())
		var y := roundi((.5-(.5-floorf(float(i)/6.0))*1.85/6.55)*after.get_height())
		var mapped := 0
		var glow := 0
		for yy in range(y-20,y+21,2):
			for xx in range(x-20,x+21,2):
				if not before.get_pixel(xx,yy).is_equal_approx(after.get_pixel(xx,yy)):
					mapped += 1
				if not lit.get_pixel(xx,yy).is_equal_approx(after.get_pixel(xx,yy)):
					glow += 1
		var luminous := Catalog.IDS[id]==&"emberglass_aggregate"
		if mapped<70 or (glow<20 if luminous else glow!=0):
			printerr("New finish rendered incorrectly: ",Catalog.IDS[id]," mapped=",mapped," emission=",glow)
			return false
	return lit.save_png(Out+"05-new-studies.png")==OK


func _capture_world(camera: Camera3D, at: Vector3, toward: Vector3,
		material: ShaderMaterial, title: String, parameter: StringName = &"surface_material_mix", minimum_hits: int = 30) -> bool:
	camera.global_position = at
	camera.look_at(toward)
	var configured: Variant = material.get_shader_parameter(parameter)
	if configured==null or not (configured is float or configured is int):
		printerr("CRACKSHOT SURFACE RENDER FAIL: missing numeric material parameter ",parameter," on ",title)
		return false
	var strength := float(configured)
	if strength<=0.0 or not is_finite(strength) or int(material.get_shader_parameter(&"surface_material_id"))<0:
		printerr("CRACKSHOT SURFACE RENDER FAIL: invalid configured finish on ",title)
		return false
	material.set_shader_parameter(parameter,0.0)
	var before := await _frame()
	material.set_shader_parameter(parameter,strength)
	var after := await _frame()
	if before == null or after == null or before.is_empty() or after.is_empty() or before.get_size()!=after.get_size():
		return false
	var hits := 0
	# The player-view lower field excludes sky/animated portal accents.
	for y in range(roundi(before.get_height()*.54),roundi(before.get_height()*.90),4):
		for x in range(roundi(before.get_width()*.15),roundi(before.get_width()*.85),4):
			var a := before.get_pixel(x,y)
			var b := after.get_pixel(x,y)
			hits += int(absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b) > .013)
	if hits < minimum_hits:
		printerr("CRACKSHOT SURFACE RENDER FAIL: no authored ",title," material effect (",hits,")")
		return false
	print("CRACKSHOT WORLD SURFACE changed samples ",title," ",hits)
	return before.save_png(Out+title+"-before.png")==OK and after.save_png(Out+title+"-after.png")==OK


## The marked Windows report positions enter the real terrain streaming
## path. Only the relevant shader feature changes between captures.
func _capture_upland(camera: Camera3D, world: Node3D, marker: Vector3, heading: float,
		title: String, parameter: StringName, aim_target := Vector3.INF) -> bool:
	var at := marker + Vector3.UP*1.65
	for i in 12:
		world.update_view(at,false)
	var angle := deg_to_rad(heading)
	var direction := Vector3(-sin(angle),-.027,-cos(angle))
	camera.global_position=at
	camera.look_at(aim_target if aim_target.is_finite() else at+direction)
	var finish: ShaderMaterial = world._terrain_mat
	finish.set_shader_parameter(parameter,0.0)
	var before := await _frame()
	finish.set_shader_parameter(parameter,1.0)
	var after := await _frame()
	if before==null or after==null or before.is_empty() or after.is_empty() or before.get_size()!=after.get_size():
		return false
	var changed := 0
	for y in range(roundi(after.get_height()*.26),roundi(after.get_height()*.82),4):
		for x in range(roundi(after.get_width()*.08),roundi(after.get_width()*.92),4):
			var a := before.get_pixel(x,y)
			var b := after.get_pixel(x,y)
			changed += int(absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>.027)
	print("CRACKSHOT UPLAND FORMS changed samples ",title," ",changed)
	return changed>=24 and before.save_png(Out+title+"-before.png")==OK and after.save_png(Out+title+"-after.png")==OK


func _capture_authored_world() -> bool:
	var level := Arena.new()
	root.add_child(level)
	level.build()
	level.set_physics_process(false)
	level.set_outdoor_view(true)
	var world: Node3D = level.open_world
	var camera := Camera3D.new()
	camera.fov=66.0
	camera.far=3800.0
	level.add_child(camera)
	camera.make_current()
	var run: Dictionary = world._tunnels[0]
	var approach := -Bore.DECK_EXTENSION-7.0
	var road_at: Vector2 = run.a+run.dir*approach+run.cross*2.55
	var road_target: Vector2 = run.a+run.dir*(approach+17.)+run.cross*1.28
	var at: Vector3 = world._world(road_at,world._rendered_height(road_at)+2.55)
	for i in 10:
		world.update_view(at,false)
	var road_mat := Road.material()
	var guide_policy := is_equal_approx(float(road_mat.get_shader_parameter(&"guide_strength")),1.0) \
		and is_equal_approx(float(road_mat.get_shader_parameter(&"shoulder_detail")),.65) \
		and int(road_mat.get_shader_parameter(&"surface_material_id"))==Catalog.id(&"orchid_vein_slate") \
		and road_mat.shader.code.contains("guide = clamp(rib+stud") \
		and not road_mat.shader.code.contains("center_paint")
	var road_ok := await _capture_world(camera,at,world._world(road_target,world._rendered_height(road_target)+.07),
		Road.material(),"03-road")
	var character_ok := await _capture_world(camera,at,world._world(road_target,world._rendered_height(road_target)+.07),
		Road.material(),"03-road-character",&"pavement_character",20)
	# Render the actual marked promenade, not the generic bore approach.
	# The old tile pattern and new aggregate use exactly the same camera,
	# atlas, lighting, road geometry, and route without cyan guide marks.
	var promenade_eye := Vector3(.53,89.57,-5453.11)
	for i in 5:
		world.update_view(promenade_eye,false)
	var promenade_detail := await _capture_world(camera,promenade_eye,promenade_eye+Vector3(-.036,-.28,-1.0),
		road_mat,"03-meridian-aggregate",&"promenade_aggregate",24)
	var patch := World.HUB_MAP+Vector2(-251.0,233.0)
	var next := patch+Vector2(-3.0,6.5)
	var foot: Vector3 = world._world(patch,world._rendered_height(patch)+2.45)
	for i in 12:
		world.update_view(foot,false)
	var terrain_ok := await _capture_world(camera,foot,world._world(next,world._rendered_height(next)+.07),
		world._terrain_mat,"04-terrain")
	# Same fixed camera and shared terrain material: compare dry/wet images.
	world.set_rain_wetness(0.)
	var dry := await _frame()
	world.set_rain_wetness(1.)
	var wet := await _frame()
	if dry == null or wet == null or dry.is_empty() or wet.is_empty() or dry.get_size()!=wet.get_size():
		world.set_rain_wetness(0.)
		level.free()
		printerr("CRACKSHOT TERRAIN RAIN: missing or mismatched render")
		return false
	var wet_hits := 0
	var dark_hits := 0
	for y in range(roundi(dry.get_height()*.58),roundi(dry.get_height()*.90),4):
		for x in range(roundi(dry.get_width()*.15),roundi(dry.get_width()*.85),4):
			var a := dry.get_pixel(x,y)
			var b := wet.get_pixel(x,y)
			var d := (a.r+a.g+a.b)-(b.r+b.g+b.b)
			wet_hits+=int(absf(d)>.025)
			dark_hits+=int(d>.025)
	var wet_ok := wet_hits>=30 and dark_hits>=20
	print("CRACKSHOT TERRAIN RAIN samples changed=",wet_hits," darkened=",dark_hits)
	wet_ok=wet_ok and dry.save_png(Out+"05-terrain-dry.png")==OK and wet.save_png(Out+"06-terrain-wet.png")==OK
	world.set_rain_wetness(0.)
	var mountain := await _capture_upland(camera,world,Vector3(22.44,23.28,-6040.87),-33.9,
		"07-weathered-mountain",&"uplift_weathering")
	var cliff := await _capture_upland(camera,world,Vector3(37.97,65.21,-5788.85),-121.0,
		"08-layered-escarpment",&"escarpment_strata")
	var peak := await _capture_upland(camera,world,Vector3(22.44,23.28,-6040.87),-33.9,
		"09-north-peak-lichen",&"north_peak_crust",Vector3(750.30,449.0,-7124.04))
	level.free()
	return guide_policy and road_ok and character_ok and promenade_detail and terrain_ok and wet_ok and mountain and cliff and peak


# Read the production fragment functions with illumination disabled so
# changing reflection angle cannot conceal a distance-induced pigment shift.
func _bike_finish_stats(frame: Image) -> Vector2:
	var total := 0.0
	var square := 0.0
	var samples := 0
	var center := frame.get_size()/2
	for y in range(center.y-190,center.y+190):
		for x in range(center.x-190,center.x+190):
			var value := frame.get_pixel(x,y).get_luminance()
			total += value
			square += value*value
			samples += 1
	var mean := total/float(samples)
	return Vector2(mean,sqrt(maxf(0.0,square/float(samples)-mean*mean)))

func _verify_exhibit_reflection_transition() -> bool:
	var art := preload("res://scripts/motorcycle_presentation.gd")
	var bike := art.new()
	bike.parked_display=true
	root.add_child(bike)
	bike.tick_parked_mirrors(0.0,Vector3(0,0,7),true)
	var ok: bool = bike._rear_view==null
	bike.tick_parked_mirrors(0.0,Vector3(0,0,4),true)
	var feed: SubViewport = bike._rear_view
	ok=ok and feed!=null and bike._view_live
	ok=ok and is_equal_approx(bike._exhibit_reflection_mix,1.0)
	bike.tick_parked_mirrors(0.0,Vector3(0,0,5.5),true)
	ok=ok and is_equal_approx(bike._exhibit_reflection_mix,.5)
	for face: MeshInstance3D in bike._mirrors:
		ok=ok and is_equal_approx(float(face.material_override.get_shader_parameter(&"exhibit_reflection_mix")),.5)
	bike.tick_parked_mirrors(0.0,Vector3(0,0,6.49),true)
	ok=ok and bike._exhibit_reflection_mix<.001
	bike.tick_parked_mirrors(0.0,Vector3(0,0,6.5),true)
	ok=ok and not bike._view_live and bike._rear_view==feed and feed.render_target_update_mode==SubViewport.UPDATE_DISABLED
	bike.tick_parked_mirrors(0.0,Vector3(0,0,5.5),true)
	ok=ok and bike._rear_view==feed and bike._view_live and is_equal_approx(bike._exhibit_reflection_mix,.5)
	bike.free()
	print("CRACKSHOT EXHIBIT MIRROR DISTANCE: ",ok," (1.0 -> .5 -> 0.0; original range, reused viewport)")
	return ok

# Measure the real parked model against a uniform, distinguishable background.
# No replacement meshes or shader overrides: the native materials are rendered.
func _bike_silhouette(frame: Image) -> Vector3:
	var background := frame.get_pixel(0,0)
	var lower := frame.get_size()
	var upper := Vector2i(-1,-1)
	var count := 0
	for y in frame.get_height():
		for x in frame.get_width():
			var pixel := frame.get_pixel(x,y)
			if absf(pixel.r-background.r)+absf(pixel.g-background.g)+absf(pixel.b-background.b)>.12:
				lower=Vector2i(mini(lower.x,x),mini(lower.y,y))
				upper=Vector2i(maxi(upper.x,x),maxi(upper.y,y))
				count+=1
	return Vector3(upper.x-lower.x+1,upper.y-lower.y+1,count) if count>0 else Vector3.ZERO

func _capture_whole_bike_distance() -> bool:
	var stage := Node3D.new()
	root.add_child(stage)
	var art := preload("res://scripts/motorcycle_presentation.gd")
	var bike := art.new()
	bike.parked_display=true
	stage.add_child(bike)
	bike.set_mirrors_enabled(false)
	var world_settings := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#d93bb5")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#cdd6e0")
	env.ambient_light_energy=.72
	world_settings.environment=env
	stage.add_child(world_settings)
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees=Vector3(-38,-52,0)
	lamp.light_energy=1.15
	stage.add_child(lamp)
	var camera := Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	stage.add_child(camera)
	camera.make_current()
	var center := Vector3(0,.70,-.35)
	var bearing := Vector3(1,.12,.25).normalized()
	var measurements: Array[Vector3] = []
	for factor: float in [1.0,2.0,4.0]:
		camera.position=center+bearing*5.0*factor
		camera.look_at(center)
		camera.size=3.5*factor
		var capture := await _frame()
		if capture==null or capture.is_empty():
			stage.free()
			return false
		measurements.append(_bike_silhouette(capture))
		capture.save_png(Out+"bike-whole-%dx.png"%int(factor))
	stage.free()
	var near := measurements[0]
	var ok := near.x>50.0 and near.y>30.0 and near.z>800.0
	for i in range(1,measurements.size()):
		var factor := pow(2.0,float(i))
		var sample := measurements[i]
		var width_ratio := sample.x*factor/maxf(1.0,near.x)
		var height_ratio := sample.y*factor/maxf(1.0,near.y)
		var coverage_ratio := sample.z*factor*factor/maxf(1.0,near.z)
		ok=ok and width_ratio>.78 and width_ratio<1.22 and height_ratio>.78 and height_ratio<1.22
		ok=ok and coverage_ratio>.68 and coverage_ratio<1.32
		print("CRACKSHOT BIKE WHOLE DISTANCE ",factor,": ",sample," normalized ratios ",Vector3(width_ratio,height_ratio,coverage_ratio))
	print("CRACKSHOT BIKE WHOLE DISTANCE: ",ok," near ",near)
	return ok

func _capture_bike_finishes() -> bool:
	var stage := Node3D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.0
	camera.position=Vector3(0,0,4)
	stage.add_child(camera)
	camera.make_current()
	var swatch := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size=Vector2(1.95,1.95)
	swatch.mesh=quad
	stage.add_child(swatch)
	var ok := true
	for path: String in ["res://shaders/motorcycle_pyrite.gdshader","res://shaders/motorcycle_carbon_weave.gdshader",
		"res://shaders/motorcycle_body_finish.gdshader","res://shaders/motorcycle_rosewood.gdshader"]:
		var source := load(path) as Shader
		var shader := Shader.new()
		# Only remove lighting and magnify UVs to reproduce far pixel
		# footprints at the same sample count. Retain all production math.
		var code := source.code.replace("render_mode cull_disabled;","render_mode unshaded, cull_disabled, fog_disabled;")
		code=code.replace("render_mode diffuse_burley, specular_schlick_ggx;","render_mode unshaded, cull_disabled, fog_disabled;")
		var local_finish := path.contains("body_finish") or path.contains("rosewood")
		if local_finish:
			code=code.replace("void vertex() {","uniform float test_uv_repeat = 1.0;\nvoid vertex() {")
			if path.contains("body_finish"):
				code=code.replace("part_normal = NORMAL;","part_metres *= test_uv_repeat;\n\tpart_normal = NORMAL;")
			else:
				# A flat display plane samples the stock's length and width.
				code=code.replace("part_local=VERTEX;","part_local=vec3(VERTEX.x,VERTEX.z,VERTEX.y)*test_uv_repeat;")
				# Remove the fixed-angle reflection from the pigment witness.
				code=code.replace("vec3(.021,.006,.008)*sheen","vec3(0.0)")
		else:
			code=code.replace("void fragment() {","uniform float test_uv_repeat = 1.0;\nvoid vertex() { UV *= test_uv_repeat; }\nvoid fragment() {")
		shader.code=code
		var mat := ShaderMaterial.new()
		mat.shader=shader
		swatch.material_override=mat
		mat.set_shader_parameter(&"test_uv_repeat",1.0)
		var near := await _frame()
		mat.set_shader_parameter(&"test_uv_repeat",256.0 if local_finish else 64.0)
		var distant := await _frame()
		if near==null or distant==null or near.is_empty() or distant.is_empty():
			ok=false
			continue
		var close_stats := _bike_finish_stats(near)
		var far_stats := _bike_finish_stats(distant)
		var delta := absf(close_stats.x-far_stats.x)
		var bound := .035 if path.contains("pyrite") else (.016 if local_finish else .012)
		print("CRACKSHOT BIKE FINISH DISTANCE ",path.get_file(),": ",close_stats," -> ",far_stats," mean delta ",delta)
		ok=ok and close_stats.y>.002 and far_stats.y<.003 and delta<bound
		near.save_png(Out+path.get_file()+"-near.png")
		distant.save_png(Out+path.get_file()+"-far.png")
	stage.free()
	return ok

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("CRACKSHOT SURFACE RENDER FAIL: use a real Compatibility display")
		quit(1)
		return
	Catalog.apply_render_atlases()
	assert(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://"+Out))==OK)
	root.size = Vector2i(720,480)
	var stage := Node3D.new()
	root.add_child(stage)
	var plates := MultiMesh.new()
	plates.transform_format = MultiMesh.TRANSFORM_3D
	plates.use_custom_data = true
	var tile := BoxMesh.new()
	tile.size = Vector3(1.23,1.49,.14)
	plates.mesh=tile
	plates.instance_count=3
	var names: Array[StringName] = [&"meridian_steel",&"solar_cell_grid",&"lava_ember_crust"]
	for i in names.size():
		var id := Catalog.id(names[i])
		assert(id>=0)
		plates.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3((float(i)-1.0)*1.74,0.,0.)))
		plates.set_instance_custom_data(i,Color((float(id)+.5)/128.0,0.,0.,0.))
	var mats := ShaderMaterial.new()
	mats.shader=SurfaceShader
	mats.set_shader_parameter(&"surface_material_scale",.79)
	var card := MultiMeshInstance3D.new()
	card.multimesh=plates
	card.material_override=mats
	stage.add_child(card)
	var cam := Camera3D.new()
	cam.position=Vector3(0.,0.,6.)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size=3.50
	stage.add_child(cam)
	cam.make_current()
	var light := DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-24,-32,0)
	light.light_energy=1.35
	stage.add_child(light)
	var world_settings := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#121c27")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#bec9dd")
	env.ambient_light_energy=.58
	world_settings.environment=env
	stage.add_child(world_settings)
	await process_frame
	var before := await _frame()
	mats.set_shader_parameter(&"surface_instanced_id",true)
	var base_after := await _frame()
	mats.set_shader_parameter(&"surface_emissive",true)
	var lit_after := await _frame()
	if before == null or base_after == null or lit_after == null or before.is_empty() or base_after.is_empty() or lit_after.is_empty():
		fail="missing frame"
	elif before.get_size()!=base_after.get_size() or before.get_size()!=lit_after.get_size():
		fail="camera size changed"
	else:
		var metal := _count(before,base_after,.17)
		var solar := _count(before,base_after,.50)
		var rock := _count(before,base_after,.83)
		var heat := _count(base_after,lit_after,.83)
		var leak := _count(base_after,lit_after,.17)+_count(base_after,lit_after,.50)
		if metal<20 or solar<20 or rock<20 or heat<15 or leak!=0:
			fail="atlas/ID/emission channel did not stay distinct: %s" % str([metal,solar,rock,heat,leak])
		elif before.save_png(Out+"00-fallback.png")!=OK or base_after.save_png(Out+"01-materials.png")!=OK or lit_after.save_png(Out+"02-emission.png")!=OK:
			fail="failed to write shader artifacts"
		else:
			print("CRACKSHOT WORKSHOP SURFACE: metal=",metal," solar=",solar," basalt=",rock," heat=",heat," no glow leak=",leak)
	if fail.is_empty() and not await _capture_studies(plates,mats,cam):
		fail="new material atlas slots or emission bindings failed"
	stage.free()
	if fail.is_empty() and not _verify_exhibit_reflection_transition():
		fail="exhibit mirrors must fade without extending their capture range"
	if fail.is_empty() and not await _capture_bike_finishes():
		fail="motorcycle finish color changes with unresolved texture footprints"
	if fail.is_empty() and not await _capture_whole_bike_distance():
		fail="complete motorcycle silhouette changes unexpectedly with distance"
	if fail.is_empty() and not await _capture_authored_world():
		fail = "existing road or terrain failed the atlas comparison"
	if fail.is_empty():
		print("CRACKSHOT SURFACE RENDER PASS: original terrain, road, packed id and emissive isolation")
	else:
		printerr("CRACKSHOT SURFACE RENDER FAIL: ", fail)
	quit(0 if fail.is_empty() else 1)
