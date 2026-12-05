extends SceneTree
const Mirror := preload("res://scripts/atrium_wall_mirrors.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,message: String) -> void:
	if not ok:
		failures+=1
		printerr("WALL MIRROR FAIL: ",message)

func _run() -> void:
	check(Mirror.capture_msaa(1,false,false)==Viewport.MSAA_2X,"balanced desktop retains two samples")
	check(Mirror.capture_msaa(2,false,false)==Viewport.MSAA_4X,"high desktop uses four samples")
	check(Mirror.capture_msaa(1,true,false)==Viewport.MSAA_4X,"edge smoothing applies to reflections")
	check(Mirror.capture_msaa(2,true,true)==Viewport.MSAA_DISABLED,"web budget unchanged")
	check(Mirror.capture_msaa(0,true,false)==Viewport.MSAA_DISABLED,"off disables samples")
	var mirrors := Mirror.new()
	root.add_child(mirrors)
	mirrors.build()
	check(mirrors._select(Vector3(20,11,-11))==0,"first panel selected")
	check(mirrors._select(Vector3(20,11,11))==1,"second panel selected")
	mirrors._active=0
	check(mirrors._select(Vector3(20,11,.2))==0,"small distance crossover retains active panel")
	check(mirrors._select(Vector3(20,11,3))==1,"meaningfully nearer panel switches")
	check(mirrors._select(Vector3(29,11,0))==-1,"observer behind both panels selects neither")
	check(mirrors._select(Vector3(-100,11,0))==-1,"out of range selects neither")
	mirrors.free()
	if failures==0:
		print("CRACKSHOT WALL MIRROR POLICY PASS")
	quit(int(failures>0))
