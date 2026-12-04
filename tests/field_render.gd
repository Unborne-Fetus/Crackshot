extends SceneTree
## Non-headless Compatibility renderer check. These are actual in-engine frames,
## not golden images; CI checks that the scene draws and uploads them for review.
const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const Bore := preload("res://scripts/frontier_tunnels.gd")
const Fauna := preload("res://scripts/basin_fauna_actor.gd")
const Guard := preload("res://scripts/enemy.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _capture(camera: Camera3D, at: Vector3, target: Vector3, fixture: String) -> void:
	camera.global_position = at
	camera.look_at(target)
	for i in 5:
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame == null or frame.is_empty():
		failures += 1
		printerr("FIELD RENDER FAIL: missing ",fixture," frame")
		return
	var shades := {}
	for y in range(8,frame.get_height()-8,9):
		for x in range(8,frame.get_width()-8,11):
			var c := frame.get_pixel(x,y)
			shades[Vector3i(int(c.r*32.0),int(c.g*32.0),int(c.b*32.0))] = true
	if shades.size() < 35:
		failures += 1
		printerr("FIELD RENDER FAIL: flat or missing surfaces in ",fixture," (",shades.size(),")")
	if frame.save_png("build/field-render/"+fixture+".png") != OK:
		failures += 1

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/field-render"))
	var level := Arena.new()
	root.add_child(level)
	level.build()
	level.set_outdoor_view(true)
	var world: Node3D = level.open_world
	var camera := Camera3D.new()
	camera.fov = 66.0
	camera.far = 3800.0
	root.add_child(camera)
	camera.make_current()
	var arch: Vector2 = World.HUB_MAP+World.EROSION_LANDMARKS[0][0]
	var lookout: Vector2 = arch-Vector2(139,209)
	var ridge := 0.0
	for i in 12:
		ridge=maxf(ridge,world.height_at(lookout.lerp(arch,float(i)/12.0)))
	var survey: Vector3 = world._world(lookout,ridge+65.0)
	for i in 15:
		world.update_view(survey,false)
	await _capture(camera,survey,world._world(arch,world.height_at(arch)+65.0),"01-basin-lookout")
	var site: Vector2 = World.POIS[0][1]
	var city_view: Vector3 = world._world(site+Vector2(91.0,-238.0),world.height_at(site)+141.0)
	for i in 9:
		world.update_view(city_view,false)
	await _capture(camera,city_view,world._world(site,world.height_at(site)+31.0),"02-outpost")
	var run: Dictionary = world._tunnels[0]
	var lo: float = run.roof_first
	var distance := lerpf(lo,float(run.roof_last),.24)
	var entry: Vector2 = run.a+run.dir*distance
	var underground: Vector3 = world._world(entry,Bore.deck(run,distance)+1.6)
	for i in 10:
		world.update_view(underground,false)
	await _capture(camera,underground,world._world(entry+run.dir*40.0,Bore.deck(run,distance+40.0)+2.8),"03-transit-bore")
	# Isolate actors on existing terrain so the capture shows the real game meshes and shaders.
	var point: Vector2 = World.HUB_MAP + Vector2(82.0,247.0)
	var platform_y: float = world.height_at(point)
	for ix in [-16.0,0.0,16.0]:
		for iy in [-16.0,0.0,16.0]:
			platform_y = maxf(platform_y,world.height_at(point+Vector2(ix,iy)))
	var tape: Vector3 = world._world(point,platform_y+12.0)
	for i in 10:
		world.update_view(tape,false)
	var platform := MeshInstance3D.new()
	var deck := BoxMesh.new()
	deck.size = Vector3(11.5,.4,7.2)
	var matte := StandardMaterial3D.new()
	matte.albedo_color = Color("#564f44")
	deck.material = matte
	platform.mesh = deck
	platform.position = tape+Vector3(0,-.20,1.55)
	world.add_child(platform)
	var facing := Vector3(0,0,-1)
	for kind in 3:
		var actor := Fauna.new()
		actor.position = tape + Vector3(-3.4+kind*3.2,0.08,0)
		actor.configure(kind,actor.position,null)
		world.add_child(actor)
		actor.rotation.y = .46
		actor.set_physics_process(false)
		var guard := Guard.new()
		guard.exterior_creature = true
		guard.remnant_archetype = kind
		guard.set_meta(&"encounter_id","17001:%d"%kind)
		guard.position = tape + Vector3(-3.4+kind*3.2,0.08,2.85)
		world.add_child(guard)
		guard.rotation.y = .28
		guard.set_physics_process(false)
	await _capture(camera,tape+facing*12.2+Vector3.UP*3.2,tape+Vector3.UP*1.53,"04-fauna-and-remnants")
	var patch := World.HUB_MAP+Vector2(-251.0,233.0)
	var foot: Vector3 = world._world(patch,world.height_at(patch))
	for i in 12:
		world.update_view(foot,false)
	var next := patch + Vector2(-3.0,6.5)
	var low_view: Vector3 = foot+Vector3.UP*2.45
	var nearby: Vector3 = world._world(next,world._rendered_height(next)+.07)
	await _capture(camera,low_view,nearby,"05-basalt-and-grit")
	var clear_view := survey+Vector3.UP*276.0
	camera.fov = 49.0
	await _capture(camera,clear_view,clear_view+Vector3(0.40,0.37,-0.82)*500.0,"06-ringed-sky")
	if failures==0:
		print("CRACKSHOT FIELD RENDER PASS: compatibility surface compilation and six in-engine frames")
	quit(0 if failures==0 else 1)
