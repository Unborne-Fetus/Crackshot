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
	var survey := world._world(arch-Vector2(128,165),94.0) as Vector3
	for i in 10:
		world.update_view(survey,false)
	await _capture(camera,survey,world._world(arch,72.0),"01-basin-lookout")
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
	var tape: Vector3 = world._world(point,world.height_at(point))
	for i in 10:
		world.update_view(tape,false)
	var facing := Vector3(0,0,-1)
	for kind in 3:
		var actor := Fauna.new()
		actor.position = tape + Vector3(-3.4+kind*3.2,0.43,0)
		actor.configure(kind,actor.position,null)
		world.add_child(actor)
		actor.rotation.y = 2.53
		actor.set_physics_process(false)
		var guard := Guard.new()
		guard.exterior_creature = true
		guard.remnant_archetype = kind
		guard.set_meta(&"encounter_id","17001:%d"%kind)
		guard.position = tape + Vector3(-3.4+kind*3.2,0.65,3.1)
		world.add_child(guard)
		guard.rotation.y = 2.82
		guard.set_physics_process(false)
	await _capture(camera,tape+facing*12.2+Vector3.UP*3.2,tape+Vector3.UP*1.53,"04-fauna-and-remnants")
	if failures==0:
		print("CRACKSHOT FIELD RENDER PASS: compatibility surface compilation and four in-engine frames")
	quit(0 if failures==0 else 1)
