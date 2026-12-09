extends SceneTree
## CPU: find real steep terrain witnesses and a dry low-elevation control.
## Compatibility: measure the same live streamed terrain with/without tint.
const Arena := preload("res://scripts/arena.gd")
const PARAM := &"upland_province_color"
const LUMA := Vector3(.2126,.7152,.0722)
const WITNESSES := [
	[1,Vector2(-1760,1550)], [2,Vector2(2440,3020)], [3,Vector2(-2220,5800)],
	[4,Vector2(-3620,7500)], [5,Vector2(-2250,9740)],
]
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("BASIN UPLAND PROVINCES FAIL: ",label)

func _frame() -> Image:
	for i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _slope_at(world: Node3D, at: Vector2) -> float:
	var dx: float = (world._rendered_height(at+Vector2(10,0))-world._rendered_height(at-Vector2(10,0)))/20.0
	var dz: float = (world._rendered_height(at+Vector2(0,10))-world._rendered_height(at-Vector2(0,10)))/20.0
	return 1.0-1.0/sqrt(1.0+dx*dx+dz*dz)

func _find_face(world: Node3D, province: int, peak: Vector2) -> Vector2:
	for radius: float in [145.0,195.0,245.0,295.0,345.0,395.0,445.0]:
		for direction in 12:
			var at := peak + Vector2.RIGHT.rotated(direction*TAU/12.0)*radius
			var h: float = world._rendered_height(at)
			if world.biome_at(at)!=province or h<199.0:
				continue
			var key: Vector2i = world._cell(at)
			var soil: Color = world._ground_color(at,h,key)
			if soil.a>.02 or world._trail_distance(at,key)<45.0:
				continue
			# Use a broad patch, not an isolated normal peak. The center of
			# the subsequent render samples lives inside this surveyed patch.
			var supported := true
			for offset: Vector2 in [Vector2.ZERO,Vector2(16,0),Vector2(-16,0),Vector2(0,16),Vector2(0,-16)]:
				if world._rendered_height(at+offset)<185.0 or _slope_at(world,at+offset)<.24:
					supported = false
					break
			if supported:
				return at
	return Vector2(INF,INF)

func _measure(before: Image, after: Image) -> Dictionary:
	var hits := 0
	var rgb := 0.0
	var luma := 0.0
	var warm := 0.0
	var samples := 0
	for y in range(130,350,8):
		for x in range(208,512,8):
			var a := before.get_pixel(x,y).srgb_to_linear()
			var b := after.get_pixel(x,y).srgb_to_linear()
			var d := Vector3(b.r-a.r,b.g-a.g,b.b-a.b)
			hits += int(d.length()>.009)
			rgb += d.length()
			luma += absf(d.dot(LUMA))
			warm += d.x-d.z
			samples += 1
	return {&"hits":hits,&"rgb":rgb/samples,&"luma":luma/samples,&"warm":warm/samples}

func _point_camera(world: Node3D, camera: Camera3D, at: Vector2) -> void:
	var ground: Vector3 = world._world(at,world._rendered_height(at))
	var eye := ground + Vector3.UP*103.0
	for i in 8:
		world.update_view(eye,false)
	camera.global_position = eye
	camera.look_at(ground,Vector3.FORWARD)

func _compare(material: ShaderMaterial) -> Dictionary:
	material.set_shader_parameter(PARAM,0.0)
	var before := await _frame()
	material.set_shader_parameter(PARAM,1.0)
	var after := await _frame()
	if before==null or after==null or before.get_size()!=Vector2i(720,480) or before.get_size()!=after.get_size():
		_check(false,"both live framebuffer captures have the requested dimensions")
		return {&"hits":0,&"rgb":0.0,&"luma":0.0,&"warm":0.0}
	return _measure(before,after)

func _run() -> void:
	root.size = Vector2i(720,480)
	var headless := DisplayServer.get_name()=="headless"
	var level := Arena.new()
	root.add_child(level)
	level.build()
	level.set_physics_process(false)
	level.set_outdoor_view(true)
	level.set_environment_motion_active(false)
	var world: Node3D = level.open_world
	world.set_rain_wetness(0.0)
	var material: ShaderMaterial = world._terrain_mat
	_check(material.get_shader_parameter(&"use_region_surfaces")==true and material.shader.code.contains("uniform float upland_province_color"),
		"the active terrain material includes the new region-scoped pigment")
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 48.0
	camera.far = 550.0
	level.add_child(camera)
	camera.make_current()
	var witness_count := 0
	var distinct := 0
	var warm := 0
	var cool := 0
	for entry: Array in WITNESSES:
		var province: int = entry[0]
		var at := _find_face(world,province,entry[1])
		if not at.is_finite():
			continue
		witness_count += 1
		print("BASIN UPLAND WITNESS: ",province," ",at," elevation ",world._rendered_height(at)," incline ",_slope_at(world,at))
		if headless:
			continue
		_point_camera(world,camera,at)
		var m := await _compare(material)
		print("BASIN UPLAND RENDER: ",province," ",m)
		if m.hits>=110 and m.luma < m.rgb*.55:
			distinct += 1
			if province==4 and m.warm>.002:
				warm += 1
			if province in [2,5] and m.warm<-.002:
				cool += 1
	var low := Vector2(-410,310)
	_check(world._rendered_height(low)<35.0,"control is below pigment-bearing faces")
	_check(witness_count>=3,"at least three provinces supply real dry, steep upland witnesses")
	if not headless:
		_check(RenderingServer.shader_get_parameter_default(material.shader.get_rid(),PARAM)==1.0,
			"the pigment is enabled by default on the real material")
		_point_camera(world,camera,low)
		var control := await _compare(material)
		_check(control.hits==0 and control.rgb<.001,"the lowlands remain unchanged")
		_check(distinct>=3 and warm>=1 and cool>=1,"high cliffs have visible warm and cool province color without a luma jump")
	else:
		print("BASIN UPLAND PROVINCES: geometry/schema only; color A/B needs Compatibility display")
	level.free()
	if failures==0:
		print("CRACKSHOT BASIN UPLAND PROVINCES PASS")
	quit(int(failures>0))
