extends SceneTree

const Actor := preload("res://scripts/basin_fauna_actor.gd")
const CAMERA_AT := Vector3(4.2,4.9,-4.6)
const MEMBRANE_INDICES := 210
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("LUMAWING VEINS FAIL: ",what)

func _frame() -> Image:
	for i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _run() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#253741")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#bdcbdc")
	environment.ambient_light_energy = .81
	var world := WorldEnvironment.new()
	world.environment = environment
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.09
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-63,-28,0)
	var player := Node3D.new()
	root.add_child(player)
	var fauna := Actor.new()
	fauna.configure(2,Vector3.ZERO,player)
	root.add_child(fauna)
	fauna.set_simulating(false)
	var camera := Camera3D.new()
	camera.position = CAMERA_AT
	camera.fov = 46
	root.add_child(camera)
	camera.look_at(Vector3(0,.67,0))
	camera.make_current()
	_check(fauna.is_in_group(&"basin_fauna") and fauna._limbs.size()==4,"real gameplay actor uses the four animated limbs")
	for limb: MeshInstance3D in fauna._limbs:
		var mesh := limb.mesh
		var data := mesh.surface_get_arrays(0)
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		_check(mesh.get_surface_count()==1 and indices.size()==MEMBRANE_INDICES+264,
			"retain one draw per wing; 88 rib triangles replace the old 192")
		# All seven paths end on the authored wing outline, remain in
		# original wing extents, and articulate with their owning wing.
		if indices.size() > MEMBRANE_INDICES:
			var envelope := AABB(points[indices[0]],Vector3.ZERO)
			for index in range(1,MEMBRANE_INDICES):
				envelope=envelope.expand(points[indices[index]])
			envelope=envelope.grow(.027)
			for index in range(MEMBRANE_INDICES,indices.size()):
				_check(envelope.has_point(points[indices[index]]),"ribs inside the existing wing envelope")
	var rotated: Vector3 = fauna._limbs[0].rotation
	fauna.preview_idle(.17)
	_check(fauna._limbs[0].rotation.distance_to(rotated)>.05,"the revised mesh still participates in normal idle animation")
	for limb: MeshInstance3D in fauna._limbs:
		limb.rotation=Vector3.ZERO
	if DisplayServer.get_name()!="headless":
		var original_path := OS.get_environment("LUMAWING_PREVIOUS_ART")
		var evidence := OS.get_environment("LUMAWING_CAPTURE_DIR")
		if not original_path.is_empty() and not evidence.is_empty():
			var original := (load(original_path) as Script).call(&"build",2) as Dictionary
			var current: Array[Mesh] = []
			for limb: MeshInstance3D in fauna._limbs:
				current.append(limb.mesh)
			for distance_factor: float in [1.0,.54]:
				camera.position = CAMERA_AT*distance_factor
				camera.look_at(Vector3(0,.67,0))
				var patched := await _frame()
				for i in 4:
					fauna._limbs[i].mesh=original.limbs[i][0]
				var before := await _frame()
				for i in 4:
					fauna._limbs[i].mesh=current[i]
				var control := await _frame()
				var changed := _difference(patched,before)
				var drift := _difference(patched,control)
				var distance := camera.position.distance_to(Vector3(0,.67,0))
				print("LUMAWING at %.1f m: changed pixels=%d, control drift=%d"%[distance,changed,drift])
				_check(changed>130 and changed<16000 and drift<=3,"branching relief reads at gameplay distance; background unchanged")
				var view := "gameplay" if distance_factor==1.0 else "close"
				before.save_png(evidence.path_join("lumawing-"+view+"-before.png"))
				patched.save_png(evidence.path_join("lumawing-"+view+"-after.png"))
	if failures==0:
		print("CRACKSHOT LUMAWING VEINS PASS")
	quit(mini(1,failures))

func _difference(a: Image,b: Image) -> int:
	var changed := 0
	for y in a.get_height():
		for x in a.get_width():
			var delta := a.get_pixel(x,y)-b.get_pixel(x,y)
			changed += int(absf(delta.r)+absf(delta.g)+absf(delta.b)>.059)
	return changed
