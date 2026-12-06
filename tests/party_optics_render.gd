extends SceneTree
## Isolated real-renderer witness for the actual searchlight shader.
const BEAM := preload("res://assets/party_searchlight.gdshader")
const OUT := "res://build/party-optics/"
var failures := 0
var viewport: SubViewport

func _initialize() -> void:
	call_deferred("_run")

func check(ok:bool, reason:String) -> void:
	if not ok:
		failures+=1
		printerr("PARTY OPTICS FAIL: ",reason)

func capture() -> Image:
	for i in 5:
		await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()

func sample(image:Image,control:Image,point:Vector2) -> float:
	var sum:=0.0
	var center:=Vector2i(point)
	for y in range(center.y-3,center.y+4):
		for x in range(center.x-3,center.x+4):
			sum+=image.get_pixel(x,y).get_luminance()-control.get_pixel(x,y).get_luminance()
	return sum/49.0

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		check(false,"requires Compatibility renderer")
		quit(1)
		return
	viewport=SubViewport.new()
	viewport.size=Vector2i(960,540)
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color.BLACK
	viewport.add_child(env)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=650.0
	camera.far=2000.0
	viewport.add_child(camera)
	camera.position=Vector3(0,0,800)
	camera.look_at(Vector3.ZERO)
	camera.make_current()
	var beam:=MeshInstance3D.new()
	var cylinder:=CylinderMesh.new()
	cylinder.height=580.0
	cylinder.top_radius=75.0
	cylinder.bottom_radius=.85
	cylinder.radial_segments=24
	cylinder.cap_top=false
	cylinder.cap_bottom=false
	beam.mesh=cylinder
	var material:=ShaderMaterial.new()
	material.shader=BEAM
	material.set_shader_parameter(&"beam_tint",Color.WHITE)
	beam.material_override=material
	viewport.add_child(beam)
	beam.hide()
	var control:=await capture()
	beam.show()
	var lit:=await capture()
	check(lit!=null and control!=null and not lit.is_empty() and lit.get_size()==control.get_size() and lit.get_size()==viewport.size,"control and beam images are valid")
	if failures>0:
		quit(1)
		return
	var levels:=PackedFloat32Array()
	for t:float in [.15,.45,.70,.90,.975]:
		var at:=camera.unproject_position(Vector3(0,580.0*(t-.5),0))
		print("PARTY OPTICS sample coordinate: ",at)
		levels.append(sample(lit,control,at))
	print("PARTY OPTICS brightness samples: ",levels)
	check(levels[0]>.025,"near beam is visibly brighter than background")
	check(levels[0]>levels[1] and levels[1]>levels[2] and levels[2]>levels[3],"progressively dimmer beam")
	check(levels[4]<levels[0]*.16,"far end nearly disappears")
	check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))==OK,"capture directory")
	check(lit.save_png(OUT+"01-searchlight.png")==OK and control.save_png(OUT+"02-control.png")==OK,"write real renderer witness")
	if failures==0:
		print("CRACKSHOT PARTY OPTICS PASS")
	quit(int(failures>0))
