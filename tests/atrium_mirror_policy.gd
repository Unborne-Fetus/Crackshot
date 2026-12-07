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
	mirrors._active=-1
	check(mirrors._select(Vector3(20,11,-11),Vector3.RIGHT)==0,"forward-facing mirror remains eligible")
	check(mirrors._select(Vector3(20,11,-11),Vector3.LEFT)==-1,"both fully behind camera do not request capture")
	check(mirrors._select(Vector3(20,11,0),Vector3.BACK)==1,"farther visible panel is preferred over a behind-camera panel")
	mirrors._active=0
	check(mirrors._select(Vector3(20,11,0),Vector3.BACK)==1,"hysteresis cannot retain a behind-camera panel")
	check(mirrors._select(Vector3(26,11,-11),Vector3.LEFT)==0,"conservative near-field bound preserves edge visibility")
	# The active panel remains live while the report UI is visible;
	# the caller continues to enable it without advancing simulation.
	mirrors._active=-1
	mirrors.tick(.05,Vector3(20,11,-11),true)
	check(mirrors._active==0 and is_instance_valid(mirrors._view),"enabled stationary observation activates the wall capture")
	var view := mirrors._view
	mirrors.tick(.05,Vector3(20,11,-11),true)
	check(mirrors._active==0 and mirrors._view==view,"stationary observation retains the single capture target")
	mirrors.tick(.05,Vector3(20,11,-11),true,Vector3.LEFT)
	check(mirrors._active==-1 and view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"looking away disables the capture without reallocating")
	mirrors.tick(.05,Vector3(20,11,-11),true,Vector3.RIGHT)
	check(mirrors._active==0 and mirrors._view==view,"looking back reactivates the same reflection target")
	# Exercise distance and quality changes on the actual capture,
	# rather than checking only the static quality lookup.
	var panel: MeshInstance3D = mirrors._panels[0]
	var normal := panel.global_basis.z
	var near_eye := panel.global_position+normal*.5
	var far_eye := panel.global_position+normal*75.0
	mirrors.set_quality(2,true)
	mirrors.tick(.1,near_eye,true)
	var capture_size: Vector2i = view.size
	check(mirrors._camera.global_position.is_equal_approx(panel.global_position-normal*.5),"near reflection uses the reflected eye")
	check(capture_size==mirrors._capture_size(),"near capture retains selected pixel resolution")
	if not OS.has_feature("web"):
		check(capture_size==Vector2i(2560,1280) and mirrors._close_detail,"close mirror receives a higher-resolution desktop capture")
	mirrors.tick(.1,panel.global_position+normal*4.8,true)
	check(view.size==capture_size,"hysteresis keeps close detail through small movement")
	check(view.msaa_3d==Mirror.capture_msaa(2,true,OS.has_feature("web")),"active viewport honors selected edge smoothing")
	mirrors.tick(.1,far_eye,true)
	check(mirrors._view==view,"distance never recreates the shared capture")
	if not OS.has_feature("web"):
		check(view.size==Vector2i(1536,768) and not mirrors._close_detail,"far mirror restores normal desktop resolution")
		mirrors.tick(.1,panel.global_position+normal*4.8,true)
		check(view.size==Vector2i(1536,768),"approach hysteresis avoids resizing until entering the close tier")
		mirrors.tick(.1,far_eye,true)
	check(mirrors._camera.global_position.is_equal_approx(panel.global_position-normal*75.0),"far reflection uses the reflected eye")
	check(mirrors._camera.projection==Camera3D.PROJECTION_FRUSTUM and not mirrors._camera.get_cull_mask_value(Mirror.REFLECTION_LAYER),"frustum capture excludes recursive glass")
	mirrors.set_quality(1,false)
	mirrors.tick(.1,near_eye,true)
	check(view.size==mirrors._capture_size() and mirrors._view==view,"quality change reuses the existing viewport")
	if not OS.has_feature("web"):
		check(view.size==Vector2i(1920,960),"balanced close capture increases resolution without enabling high quality")
	mirrors.set_quality(0,true)
	mirrors.tick(.1,near_eye,true)
	check(mirrors._active==-1 and view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"quality Off wins over an enabled caller")
	mirrors.set_quality(1,false)
	mirrors.tick(.1,near_eye,true)
	check(mirrors._active==0 and mirrors._view==view,"re-enabled mirror reuses its target")
	mirrors.tick(.05,near_eye,false)
	check(mirrors._active==-1 and view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"explicitly disabled capture releases the active panel")
	mirrors.free()
	if failures==0:
		print("CRACKSHOT WALL MIRROR POLICY PASS")
	quit(int(failures>0))
