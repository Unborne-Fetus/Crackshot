extends SceneTree
## Real Compatibility renderer witness, isolated from terrain and gameplay.
const Weather := preload("res://scripts/basin_weather.gd")
const OUT := "res://build/basin-rain-render/"
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures+=1
		printerr("BASIN RAIN FAIL: ",label)

func _capture() -> Image:
	for i in 4:
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _changed(a: Image,b: Image) -> int:
	var count := 0
	for y in range(8,a.get_height()-8,2):
		for x in range(8,a.get_width()-8,2):
			var c := a.get_pixel(x,y)
			var d := b.get_pixel(x,y)
			if absf(c.r-d.r)+absf(c.g-d.g)+absf(c.b-d.b)>.035:
				count+=1
	return count

func _run() -> void:
	if DisplayServer.get_name()=="headless":
		check(false,"requires a real renderer")
		quit(1)
		return
	var bake := Weather.RainBake.new()
	var complete := false
	for slice in 64:
		if bake.advance(4096):
			complete=true
			break
	var rain_clip := bake.clip()
	check(complete and rain_clip.loop_mode==AudioStreamWAV.LOOP_FORWARD and rain_clip.loop_end==Weather.RainBake.COUNT and rain_clip.data.size()==Weather.RainBake.COUNT*2,"original rain ambience is a bounded seven-second loop")
	check(abs(rain_clip.data.decode_s16(0)-rain_clip.data.decode_s16(rain_clip.data.size()-2))<18000,"rain loop has a blended boundary")
	var env := WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#16212b")
	root.add_child(env)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(0,2,0)
	camera.fov=76.0
	camera.make_current()
	var weather := Weather.new()
	root.add_child(weather)
	weather.hide()
	var clear := await _capture()
	weather.tick(2.,camera.position,0.,true,true)
	var rain := await _capture()
	weather.tick(.41,camera.position,0.,true,true)
	var moved := await _capture()
	weather.tick(.5,camera.position,0.,true,false,true)
	var frozen := await _capture()
	weather.tick(2.,camera.position,0.,false,true)
	var inside := await _capture()
	var count := _changed(clear,rain)
	var moving := _changed(rain,moved)
	var paused := _changed(moved,frozen)
	var indoor := _changed(clear,inside)
	weather.tick(2.,camera.position,0.,true,true)
	check(weather.intensity>.95 and weather.visible,"forced rain is active before party")
	weather.tick(.05,camera.position,0.,true,true,false,true)
	var party_clear := await _capture()
	check(weather.intensity==0.0 and not weather.visible and _changed(clear,party_clear)<=2,"party overrides even forced rain on the actual renderer")
	weather.tick(2.,camera.position,0.,true,true,false,false)
	check(weather.intensity>.95 and weather.visible,"storm can resume after party")
	var wet_before: float = weather.ground_wetness
	weather.tick(.2,camera.position,0.,true,true,false,false,true)
	var protected := await _capture()
	check(weather.intensity>.95 and weather.ground_wetness>=wet_before and _changed(clear,protected)<=2,
		"solid cover removes every local streak without drying or clearing the outdoor shower")
	weather.tick(.2,camera.position,0.,true,true)
	var resumed := await _capture()
	check(weather.visible and _changed(clear,resumed)>=12,"leaving cover restores visible rain without waiting for a new storm")
	print("BASIN RAIN PIXELS: visible=%d moving=%d frozen=%d indoors=%d"%[count,moving,paused,indoor])
	check(count>=12 and moving>=12,"visible rain moves on the real renderer")
	check(paused<=2 and indoor<=2,"paused image stays still and indoor rain disappears")
	check(weather.find_children("*","MeshInstance3D",true,false).size()==1,"rain reuses a single mesh")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for entry: Array in [["01-clear",clear],["02-rain",rain],["03-motion",moved]]:
		check(entry[1].save_png(OUT+entry[0]+".png")==OK,"render evidence saved")
	if failures==0:
		print("CRACKSHOT BASIN RAIN RENDER PASS")
	quit(int(failures>0))
