extends SceneTree
## Native Compatibility renderer: replay the same highway run with exact
## per-frame captures (reference only), the previous bounded capture pose
## and the production look-ahead, isolating lag from real scenery motion.
const Bike := preload("res://scripts/motorcycle_presentation.gd")

class FixedBike extends Bike:
	func _mirror_capture_lead(_at: Vector3,_rear: Vector3,_delta: float) -> Vector3:
		return Vector3.ZERO

var _camera: Camera3D
var _requests: Array[int] = []

func _initialize() -> void:
	call_deferred(&"_run")

func _frame() -> void:
	await process_frame
	await RenderingServer.frame_post_draw

func _road() -> void:
	var plate := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(140,.10,480)
	plate.mesh = box
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """shader_type spatial; render_mode unshaded;
	void fragment() {
		vec2 at=UV*vec2(140.,480.);
		float fleck=smoothstep(.17,.27,abs(sin(at.x*1.69+at.y*2.8)));
		float rhythm=smoothstep(.63,.98,cos(at.y*1.10+.25*at.x));
		float strip=smoothstep(.79,.98,abs(sin(at.x*1.4)));
		ALBEDO=vec3(.21,.25,.29)+vec3(.33,.13,.085)*rhythm+vec3(.2,.23,.15)*strip+fleck*.04;
	}"""
	mat.shader = shader
	plate.material_override = mat
	plate.position = Vector3(0,-.05,0)
	root.add_child(plate)

func _crop() -> Image:
	var whole := root.get_texture().get_image()
	var center := whole.get_size()/2
	return whole.get_region(Rect2i(center-Vector2i(25,9),Vector2i(50,19)))

func _difference(a: Image,b: Image) -> float:
	var accumulated := 0.0
	for y in a.get_height():
		for x in a.get_width():
			var p := a.get_pixel(x,y)
			var q := b.get_pixel(x,y)
			accumulated += absf(p.r-q.r)+absf(p.g-q.g)+absf(p.b-q.b)
	return accumulated/float(3*a.get_width()*a.get_height())

func _motion_error(a: Image,b: Image,p: Image,q: Image) -> float:
	var accumulated := 0.
	for y in a.get_height():
		for x in a.get_width():
			var delta := a.get_pixel(x,y)-b.get_pixel(x,y)-p.get_pixel(x,y)+q.get_pixel(x,y)
			accumulated+=absf(delta.r)+absf(delta.g)+absf(delta.b)
	return accumulated/float(3*a.get_width()*a.get_height())

func _frames(kind: int, mode: int) -> Array[Image]:
	var bike := Bike.new() if kind==2 else FixedBike.new()
	root.add_child(bike)
	bike.set_mirror_quality(mode)
	bike.set_mounted(true,false)
	var glass := bike._mirrors[0].material_override as ShaderMaterial
	var frames: Array[Image] = []
	var dt := 1./60.
	var requests := 0
	for i in 30:
		bike.position.z=-float(i)*62.*dt
		var at: Vector3 = bike._mirrors[0].global_position
		_camera.position = at+Vector3(.08,.14,1.62)
		_camera.look_at(at)
		if kind==0:
			bike._mirror_countdown=0.
		bike.update_ride(dt,62./73.,0,0,false,true)
		requests += int(is_zero_approx(bike._mirror_request_age))
		if kind==0:
			glass.set_shader_parameter("previous_weight",0.0)
		await _frame()
		frames.append(_crop())
	_requests.append(requests)
	bike.queue_free()
	await _frame()
	return frames

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		printerr("MIRROR HIGH-SPEED RENDER requires a display")
		quit(1)
		return
	root.size=Vector2i(640,360)
	_road()
	_camera = Camera3D.new()
	_camera.fov = 31.0
	_camera.cull_mask=1<<(Bike.MOTION_LAYER-1)
	root.add_child(_camera)
	_camera.make_current()
	var failures := 0
	for mode: int in [1,2]:
		_requests.clear()
		var exact := await _frames(0,mode)
		var old := await _frames(1,mode)
		var new := await _frames(2,mode)
		var old_error := 0.
		var new_error := 0.
		var old_motion := 0.
		var new_motion := 0.
		for i in range(6,old.size()):
			old_motion+=_motion_error(old[i],old[i-1],exact[i],exact[i-1])
			new_motion+=_motion_error(new[i],new[i-1],exact[i],exact[i-1])
			old_error+=_difference(old[i],exact[i])
			new_error+=_difference(new[i],exact[i])
		print("MIRROR LEAD preset=%d pixel error %.4f -> %.4f; motion error %.4f -> %.4f; requests %s" %
			[mode,old_error,new_error,old_motion,new_motion,_requests])
		if old_error<.25 or new_error>old_error*.9 or new_motion>old_motion*.96 or _requests[1]>=_requests[0] or _requests[1]!=_requests[2]:
			failures+=1
	quit(int(failures>0))
