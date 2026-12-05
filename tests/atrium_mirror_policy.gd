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
	# The active panel remains live while the report UI is visible;
	# the caller continues to enable it without advancing simulation.
	mirrors._active=-1
	mirrors.tick(.05,Vector3(20,11,-11),true)
	check(mirrors._active==0 and is_instance_valid(mirrors._view),"enabled stationary observation activates the wall capture")
	var view := mirrors._view
	mirrors.tick(.05,Vector3(20,11,-11),true)
	check(mirrors._active==0 and mirrors._view==view,"stationary observation retains the single capture target")
	mirrors.tick(.05,Vector3(20,11,-11),false)
	check(mirrors._active==-1 and view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"explicitly disabled capture releases the active panel")
	mirrors.free()
	if failures==0:
		print("CRACKSHOT WALL MIRROR POLICY PASS")
	quit(int(failures>0))
