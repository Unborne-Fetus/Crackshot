extends SceneTree
## GPU A/B on the live Basin. Compare dry provinces at distance and prove
## the same material does not move their foreground colors.
const Arena := preload("res://scripts/arena.gd")
const PARAM := &"horizon_province_color"
const LUMA := Vector3(.2126,.7152,.0722)
const MIDPOINTS := [
	Vector2(-410,310),Vector2(820,1555),Vector2(3090,3520),
	Vector2(1290,5080),Vector2(1930,7410),Vector2(220,9150)
]
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _frame() -> Image:
	for i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _plot(world: Node3D, province: int) -> Vector2:
	var midpoint: Vector2 = MIDPOINTS[province]
	for radius: int in [0,110,220,330,440]:
		for direction: int in 8:
			var at := midpoint + Vector2.RIGHT.rotated(direction * TAU / 8.0) * radius
			var h: float = world._rendered_height(at)
			if world.biome_at(at)!=province or h<5.0 or h>77.0:
				continue
			var key: Vector2i = world._cell(at)
			var soil: Color = world._ground_color(at,h,key)
			if soil.a>.02 or world._trail_distance(at,key)<26.0:
				continue
			var flat := true
			for step: Vector2 in [Vector2(20,0),Vector2(-20,0),Vector2(0,20),Vector2(0,-20)]:
				if absf(world._rendered_height(at+step)-h)>8.0:
					flat = false
			if flat:
				return at
	return Vector2(INF,INF)

func _measure(before: Image, after: Image) -> Dictionary:
	var hits := 0
	var count := 0
	var rgb := 0.0
	var luma := 0.0
	var warm := 0.0
	for y in range(80,400,9):
		for x in range(95,625,9):
			var a := before.get_pixel(x,y).srgb_to_linear()
			var b := after.get_pixel(x,y).srgb_to_linear()
			var delta := Vector3(b.r-a.r,b.g-a.g,b.b-a.b)
			hits += int(delta.length()>.011)
			rgb += delta.length()
			luma += absf(delta.dot(LUMA))
			warm += delta.x-delta.z
			count += 1
	return {&"hits":hits,&"rgb":rgb/count,&"luma":luma/count,&"warm":warm/count}

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("BASIN HORIZON PROVINCES FAIL: ",label)

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		_check(false,"requires the Compatibility renderer")
		quit(1)
		return
	root.size = Vector2i(720,480)
	var level := Arena.new()
	root.add_child(level)
	level.build()
	level.set_physics_process(false)
	level.set_outdoor_view(true)
	level.set_environment_motion_active(false)
	var world: Node3D = level.open_world
	world.set_rain_wetness(0.0)
	var material: ShaderMaterial = world._terrain_mat
	_check(RenderingServer.shader_get_parameter_default(material.shader.get_rid(),PARAM)==1.0,
		"province color is on by default")
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 56.0
	camera.far = 1200.0
	level.add_child(camera)
	camera.make_current()
	var dump := OS.get_environment("BASIN_PALETTE_CAPTURE_DIR")
	var distinct := 0
	var warm := 0
	var cool := 0
	var near_witness := false
	for province: int in MIDPOINTS.size():
		var at := _plot(world,province)
		if not at.is_finite():
			continue
		var ground: Vector3 = world._world(at,world._rendered_height(at))
		var eye := ground + Vector3.UP * 310.0
		for i in 8:
			world.update_view(eye,false)
		camera.global_position = eye
		camera.look_at(ground,Vector3.FORWARD)
		material.set_shader_parameter(PARAM,0.0)
		var before := await _frame()
		material.set_shader_parameter(PARAM,1.0)
		var after := await _frame()
		var m := _measure(before,after)
		print("BASIN HORIZON PROVINCES: ",province," at ",at," samples ",m)
		if m.hits>=70 and m.luma < m.rgb*.52:
			distinct += 1
			if province in [0,4] and m.warm>.002:
				warm += 1
			if province in [2,3,5] and m.warm<-.002:
				cool += 1
		if not near_witness and m.hits>=70:
			camera.global_position = ground + Vector3.UP * 45.0
			camera.look_at(ground,Vector3.FORWARD)
			material.set_shader_parameter(PARAM,0.0)
			var close_before := await _frame()
			material.set_shader_parameter(PARAM,1.0)
			var close_after := await _frame()
			var close := _measure(close_before,close_after)
			_check(close.rgb<.0015,"the same terrain stays unchanged close to the camera")
			near_witness = true
		if dump!="":
			before.save_png(dump.path_join("horizon-province-%d-before.png"%province))
			after.save_png(dump.path_join("horizon-province-%d-after.png"%province))
	level.free()
	_check(distinct>=3 and warm>=1 and cool>=1 and near_witness,
		"at least three dry provinces visibly diverge, with both warm and cool readings")
	if failures==0:
		print("CRACKSHOT BASIN HORIZON PROVINCES PASS")
	quit(int(failures>0))
