extends SceneTree
## Run with a display (e.g. xvfb-run), never --headless: validates the
## Compatibility renderer's actual pixels, not just shader uniform state.
const Bike := preload("res://scripts/motorcycle_presentation.gd")

var _bike: Node3D
var _glass: ShaderMaterial
var _camera: Camera3D

func _initialize() -> void:
	call_deferred(&"_run")

func _frame() -> void:
	await process_frame
	await RenderingServer.frame_post_draw

func _add_strip(pos: Vector3, size_: Vector3, color: Color, angle: float) -> void:
	var plate := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size_
	plate.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	plate.material_override = mat
	plate.position = pos
	plate.rotation.z = angle
	root.add_child(plate)

func _crop() -> Image:
	var whole := root.get_texture().get_image()
	var center := whole.get_size()/2
	return whole.get_region(Rect2i(center-Vector2i(26,11),Vector2i(52,22)))

func _difference(a: Image,b: Image) -> float:
	var accumulated := 0.0
	for y in a.get_height():
		for x in a.get_width():
			var p := a.get_pixel(x,y)
			var q := b.get_pixel(x,y)
			accumulated += absf(p.r-q.r)+absf(p.g-q.g)+absf(p.b-q.b)
	return accumulated/float(3*a.get_width()*a.get_height())

func _high_frequency(image: Image) -> float:
	var energy := 0.0
	for y in range(1,image.get_height()-1):
		for x in range(1,image.get_width()-1):
			var center := image.get_pixel(x,y).get_luminance()
			var left := image.get_pixel(x-1,y).get_luminance()
			var right := image.get_pixel(x+1,y).get_luminance()
			var above := image.get_pixel(x,y-1).get_luminance()
			var below := image.get_pixel(x,y+1).get_luminance()
			energy += absf(center-(left+right+above+below)*.25)
	return energy

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("MIRROR RENDER requires a display")
		quit(1)
		return
	root.size=Vector2i(640,360)
	_add_strip(Vector3(0,1.8,13),Vector3(30,9,.12),Color(.025,.025,.025),0.0)
	for i in 14:
		_add_strip(Vector3(-13.5+float(i)*1.10,1.7,9+float(i%3)*.32),
			Vector3(.24,6.0,.12),Color(.97,.95,.91),.31)
	_bike = Bike.new()
	root.add_child(_bike)
	_bike.set_mounted(true,false)
	_glass = _bike._mirrors[0].material_override as ShaderMaterial
	_camera = Camera3D.new()
	_camera.fov = 31.0
	_camera.cull_mask = 1<<(Bike.MOTION_LAYER-1)
	root.add_child(_camera)
	_camera.make_current()
	var fails := 0
	for preset: int in [1,2]:
		_bike.position=Vector3.ZERO
		_bike.set_mirror_quality(preset)
		_bike._idle_rear_view()
		var at: Vector3 = _bike._mirrors[0].global_position
		_camera.position = at+Vector3(.08,.14,1.62)
		_camera.look_at(at)
		_bike.update_ride(.016,0,0,0,false,true)
		await _frame()
		var filtered := _crop()
		_glass.set_shader_parameter("filter_rear_edges",false)
		await _frame()
		var bilinear := _crop()
		_glass.set_shader_parameter("filter_rear_edges",true)
		var edge_delta := _difference(filtered,bilinear)
		var energy_ratio := _high_frequency(filtered)/maxf(.001,_high_frequency(bilinear))
		# Simulate the final pose just before the request is due. Hold the
		# same pose at the handoff, then compare real output with vs without
		# history so changes from the cockpit or screen cannot skew it.
		_bike.position.z=-3.1
		_camera.position.z-=3.1
		_bike.update_ride(.016,0,0,0,false,true)
		await _frame()
		var last := _crop()
		_bike._mirror_countdown=0.0
		_bike.update_ride(.016,0,0,0,false,true)
		await _frame()
		var handoff := _crop()
		_glass.set_shader_parameter("previous_weight",0.0)
		await _frame()
		var snap := _crop()
		var blend_delta := _difference(last,handoff)
		var snap_delta := _difference(last,snap)
		print("MIRROR RENDER preset=%s filter_delta=%.5f edge_energy_ratio=%.4f reset_snap=%.5f handoff=%.5f" %
			[preset,edge_delta,energy_ratio,snap_delta,blend_delta])
		if edge_delta<=.0005 or energy_ratio>=.98 or snap_delta<=.01 or blend_delta>=snap_delta*.25:
			fails+=1
	quit(int(fails>0))
