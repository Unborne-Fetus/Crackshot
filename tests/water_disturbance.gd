extends SceneTree
## Headless validates gameplay input/expiry. A displayed Compatibility run
## also proves the live production shader visibly changes only nearby water.
const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const Catalog := preload("res://scripts/surface_catalog.gd")
const OUTPUT := "res://build/water-disturbance/"
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("CRACKSHOT WATER DISTURBANCE FAIL: ",description)

func _frame() -> Image:
	for _i in range(4):
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _visible_test(world: Node3D, center: Vector3) -> void:
	_check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))==OK,"capture directory")
	root.size=Vector2i(900,608)
	var camera := Camera3D.new()
	camera.fov=59.0
	camera.far=2800.0
	root.add_child(camera)
	camera.make_current()
	camera.global_position=center+Vector3(.6,6.0,4.1)
	camera.look_at(center)
	for _i in range(14):
		world.update_view(camera.global_position,false)
	world._water_mat.set_shader_parameter(&"water_time",.7)
	world._terrain_mat.set_shader_parameter(&"wet_optics_time",.7)
	# Pin unrelated plants just as the ambient surface waves are pinned.
	# Otherwise reed motion beneath transparent water is counted as a
	# never-expiring contact wake, even after that shader branch is off.
	for mesh: Mesh in world._undergrowth_mesh:
		mesh.surface_get_material(0).set_shader_parameter(&"flora_time",.7)
	for i in range(6,world._growth_mesh.size()):
		world._growth_mesh[i].surface_get_material(0).set_shader_parameter(&"flora_time",.7)
	var wind := await _frame()
	world.update_water_disturbance(.016,center+Vector3(-.2,.4,0.0),false,true)
	world.update_water_disturbance(.016,center+Vector3(0.0,-.1,0.0),false,true)
	world.update_water_disturbance(.66,center+Vector3(0.0,-.1,0.0),false,true)
	var ring := await _frame()
	world.update_water_disturbance(2.0,center,false,false)
	var expired := await _frame()
	var nearby := 0
	var distant := 0
	var settled := 0
	var target := Vector2(wind.get_size())*.5
	for y in range(0,wind.get_height(),4):
		for x in range(0,wind.get_width(),4):
			var old := wind.get_pixel(x,y)
			var current := ring.get_pixel(x,y)
			var stable := expired.get_pixel(x,y)
			var delta := absf(old.r-current.r)+absf(old.g-current.g)+absf(old.b-current.b)
			var restored := absf(old.r-stable.r)+absf(old.g-stable.g)+absf(old.b-stable.b)
			if delta>.025:
				if Vector2(x,y).distance_to(target)<325.0:
					nearby+=1
				else:
					distant+=1
			settled+=int(restored>.025)
	_check(nearby>40 and distant<nearby*.23,"local ring visible, not global agitation: %d near / %d distant" % [nearby,distant])
	_check(settled<maxi(5,nearby/10),"wave fades back to the undisturbed pixels: %d residual samples" % settled)
	for entry: Array in [[wind,"01-undisturbed"],[ring,"02-player-contact"],[expired,"03-settled"]]:
		_check(entry[0].save_png(OUTPUT+entry[1]+".png")==OK,"save %s" % entry[1])
	# A gameplay effect shares the same shader but is driven by an already
	# reported visual contact, not by the player or motorcycle wake.
	_check(world.emit_water_effect_ripple(center),"cosmetic contact reaches the existing water material")
	world.update_water_disturbance(.66,center,false,false)
	var effect := await _frame()
	world.update_water_disturbance(2.0,center,false,false)
	var effect_settled := await _frame()
	var effect_nearby := 0
	var effect_distant := 0
	var effect_residual := 0
	for y in range(0,expired.get_height(),4):
		for x in range(0,expired.get_width(),4):
			var original := expired.get_pixel(x,y)
			var affected := effect.get_pixel(x,y)
			var restored := effect_settled.get_pixel(x,y)
			var change := absf(original.r-affected.r)+absf(original.g-affected.g)+absf(original.b-affected.b)
			if change>.025:
				if Vector2(x,y).distance_to(target)<325.0:
					effect_nearby+=1
				else:
					effect_distant+=1
			effect_residual+=int(absf(original.r-restored.r)+absf(original.g-restored.g)+absf(original.b-restored.b)>.025)
	_check(effect_nearby>40 and effect_distant<effect_nearby*.23,"cosmetic ripple changes local water: %d near / %d distant" % [effect_nearby,effect_distant])
	_check(effect_residual<maxi(5,effect_nearby/10),"cosmetic ripple settles without changing movement wakes")
	_check(effect.save_png(OUTPUT+"04-surface-effect.png")==OK,"save cosmetic surface contact")
	camera.free()

func _run() -> void:
	Catalog.apply_render_atlases()
	var level := Arena.new()
	root.add_child(level)
	level.build()
	level.set_physics_process(false)
	level.set_outdoor_view(true)
	var world: Node3D = level.open_world
	var at: Vector3 = world._world(Vector2(1180,374), World.WATER_LEVEL)
	var foot := at-Vector3.UP*.1
	_check(world.water_disturbance_contact_at(foot),"genuine shallow bed contact")
	_check(not world.water_disturbance_contact_at(at+Vector3.UP*2.0),"overflight/bridge does not touch water")
	var dry: Vector3=world._world(Vector2(1180,250),World.WATER_LEVEL)
	_check(not world.water_disturbance_contact_at(dry),"dry ground at waterline does not produce waves")
	var wake: RefCounted=world._water_disturbance
	world.update_water_disturbance(.016,at+Vector3.UP*.25,false,true)
	world.update_water_disturbance(.016,foot,false,true)
	_check(wake._cursor==1 and wake._events[0].w>.6,"player entry makes a strong wave impulse")
	var first: Vector4=wake._events[0]
	var submitted: float=wake._submitted_at
	world.update_water_disturbance(1.0/60.0,foot,false,true)
	_check(wake._submitted_at>submitted,"active ring clock advances at a 60 Hz interval without spawning another event")
	for _i in range(20):
		world.update_water_disturbance(.05,foot,false,true)
	_check(wake._cursor==1 and wake._events[0]==first,"standing still does not spawn repetitive ripples")
	world.update_water_disturbance(.05,foot+Vector3(1.6,0.0,0.0),true,true)
	_check(wake._cursor==2 and wake._events[1].w>1.2,"moving motorcycle makes stronger riding disturbance")
	_check(int(wake._events.size())==6,"constant ring buffer capacity")
	world.update_water_disturbance(2.0,foot,false,false)
	_check(wake._clock>=wake._submitted_at and wake._until<0.0,"shader simulation settles and stops uploading")
	# A slow step of 18 cm/s at 60 Hz used to be discarded by the fixed
	# per-frame displacement threshold. It must register once on entry.
	var slow_cursor:int=wake._cursor
	world.update_water_disturbance(1.0/60.0,foot,false,true)
	var slow_foot:=foot+Vector3(.003,0,0)
	world.update_water_disturbance(1.0/60.0,slow_foot,false,true)
	_check(wake._cursor==posmod(slow_cursor+1,6),"slow wet steps register at normal frame cadence")
	var after_slow:int=wake._cursor
	# Exit and re-enter the same wet patch before the original cooldown.
	world.update_water_disturbance(.03,slow_foot+Vector3.UP*.35,false,true)
	world.update_water_disturbance(.03,slow_foot,false,true)
	_check(wake._cursor==after_slow and wake._entry_pending,"re-entry respects the original cooldown without losing contact")
	world.update_water_disturbance(.35,slow_foot,false,true)
	_check(wake._cursor==after_slow,"queued contact does not emit while stationary")
	world.update_water_disturbance(.05,slow_foot+Vector3(.01,0,0),false,true)
	_check(wake._cursor==posmod(after_slow+1,6) and not wake._entry_pending,"next moving sample emits the deferred entry once")
	slow_foot+=Vector3(.01,0,0)
	after_slow=wake._cursor
	for i in 20:
		world.update_water_disturbance(.05,slow_foot,false,true)
	_check(wake._cursor==after_slow,"slow-step correction does not emit while stationary")
	var valid_clock:float=wake._clock
	world.update_water_disturbance(NAN,slow_foot,false,true)
	_check(is_equal_approx(wake._clock,valid_clock),"invalid delta does not corrupt water animation time")
	world.update_water_disturbance(2.0,foot,false,false)
	if DisplayServer.get_name()!="headless":
		await _visible_test(world,at)
	if failures==0:
		print("CRACKSHOT WATER DISTURBANCE PASS: ", "contact and expiry" if DisplayServer.get_name()=="headless" else "contact, local visible ripples and expiry")
	level.free()
	quit(0 if failures==0 else 1)
