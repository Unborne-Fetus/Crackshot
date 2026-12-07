extends SceneTree
const Game := preload("res://main.tscn")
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
		# This observer is within 4m of the glass but farther than 4m
		# from its center. The detail tier must follow the visible pane.
		var edge_eye:=panel.to_global(Vector3(Mirror.PANEL_SIZE.x*.5-.04,0,3.7))
		check(edge_eye.distance_to(panel.global_position)>Mirror.DETAIL_ENTER_DISTANCE and Mirror._distance_to_panel(panel,edge_eye)<Mirror.DETAIL_ENTER_DISTANCE,"edge approach reproduces the center-distance mismatch")
		mirrors.tick(.1,edge_eye,true)
		check(mirrors._active==0 and mirrors._close_detail and view.size==Vector2i(2560,1280),"edge approach gets the full close-detail capture")
		var outside_eye:=panel.to_global(Vector3(Mirror.PANEL_SIZE.x*.5+4.0,0,3.0))
		check(absf(Mirror._distance_to_panel(panel,outside_eye)-5.0)<.001,"distance to bounded pane respects its finite extent")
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
	await _held_clearance_replay()
	if failures==0:
		print("CRACKSHOT WALL MIRROR POLICY PASS")
	quit(int(failures>0))

func _held_clearance_replay() -> void:
	var game = Game.instantiate()
	game.campaign_save_path="user://mirror-regression-%s.cfg"%OS.get_process_id()
	game.reward_save_path="user://mirror-regression-%s.rewards"%OS.get_process_id()
	root.add_child(game)
	await process_frame
	game._start(false)
	game._apply_capture_state(1.0,true)
	game.set_process(false)
	game.player.set_physics_process(false)
	game.arena.set_physics_process(false)
	var player: Node3D=game.player
	var eyes: Camera3D=player.camera
	var carried: Node3D=game.arsenal
	var actual: Node3D=game._crew_quarters()._wall_mirrors
	var pane: MeshInstance3D=actual._panels[1]
	var mark := Vector3(-16.18,121.95,-5272.83)
	player.relocate_player(mark)
	player._apply_look_angles(Vector2(-deg_to_rad(70.6),0.0))
	game._sync_zone()
	game._process(.016)
	check(carried.atrium_held_barrier==actual,"normal Atrium update wires the live mounted pane to the held view")
	actual.tick(.03,eyes.global_position,true,-eyes.global_basis.z)
	check(actual._active==1 and actual._camera.get_cull_mask_value(Mirror.HELD_VIEW_LAYER),"live pane reflects the actual held geometry")
	check(not actual._camera.get_cull_mask_value(Mirror.REFLECTION_LAYER),"reflection never draws recursive panels or motorcycle glass")
	# The missing-gear report was recorded at a second mark beside this
	# pane, not the close-plane penetration mark below.
	var visibility_mark := Vector3(-15.62,121.95,-5271.97)
	player.relocate_player(visibility_mark)
	eyes.look_at(pane.global_position,Vector3.UP)
	actual.tick(.05,eyes.global_position,true,-eyes.global_basis.z)
	check(actual._active==1,"missing-gear report activates the live pane")
	for role in carried.WEAPONS.size():
		carried.select_weapon(role)
		carried._equip_remaining=0.0
		for i in 26: carried._process(1./60.)
		actual.tick(.05,eyes.global_position,true,-eyes.global_basis.z)
		check(_find_reflected_mesh(actual._camera,carried._models[role]),"held role %d occupies the live mirror frustum"%role)
	check(actual._camera.get_cull_mask_value(player.LOWER_SUIT.REFLECTION_HEAD_LAYER),"real reflected head remains visible")
	var baseline_crossed := 0
	var closest := INF
	for degrees: float in [55.0,70.6,85.0]:
		player.relocate_player(mark)
		player._apply_look_angles(Vector2(-deg_to_rad(degrees),0.0))
		for role in carried.WEAPONS.size():
			carried.select_weapon(role)
			carried._equip_remaining=0.0
			carried.atrium_held_barrier=null
			for i in 16: carried._process(1./60.)
			var collection: Node3D=carried._view
			var standard_root := collection.global_position
			var standard_pixel := eyes.unproject_position(standard_root)
			if _pane_nearest_depth(pane,collection)<0.0: baseline_crossed+=1
			carried.atrium_held_barrier=actual
			carried._process(1./60.)
			var border := _pane_nearest_depth(pane,collection)
			closest=minf(closest,border)
			check(border>=Mirror.HELD_CLEARANCE-.0015,"held role %d clears the real plane at heading %.1f"%[role,degrees])
			check(eyes.unproject_position(collection.global_position).distance_to(standard_pixel)<2.0,"depth correction does not move the aiming silhouette")
			for visual: VisualInstance3D in collection.find_children("*","VisualInstance3D",true,false):
				if visual.is_visible_in_tree() and visual.layers!=0:
					check(visual.get_layer_mask_value(Mirror.HELD_VIEW_LAYER),"camera-local geometry is classified independently")
			for i in 5: carried._process(1./60.)
			check(_pane_nearest_depth(pane,collection)>=Mirror.HELD_CLEARANCE-.0015,"no correction overshoot during consecutive animation frames")
	check(baseline_crossed>0,"original geometry actually penetrates the reported plane")
	player.relocate_player(mark + pane.global_basis.z*4.0)
	carried._process(1./60.)
	check(carried._view.scale.is_equal_approx(Vector3.ONE),"ordinary view scale restores immediately out of the pane's reach")
	print("MIRROR HELD PROBE: %d originally breaching poses; adjusted minimum clearance %.3f m"%[baseline_crossed,closest])
	game.free()

func _find_reflected_mesh(camera: Camera3D,held: Node3D) -> bool:
	for piece: MeshInstance3D in held.find_children("*","MeshInstance3D",true,false):
		if piece.is_visible_in_tree() and (piece.layers & camera.cull_mask)!=0 and piece.mesh!=null:
			if camera.is_position_in_frustum(piece.to_global(piece.get_aabb().get_center())):
				return true
	return false

func _pane_nearest_depth(panel: MeshInstance3D, held: Node3D) -> float:
	var depth := INF
	var frame := panel.global_transform.affine_inverse()
	for part: VisualInstance3D in held.find_children("*","VisualInstance3D",true,false):
		if not part.is_visible_in_tree(): continue
		var box: AABB = (frame*part.global_transform)*part.get_aabb()
		if box.end.x>=-Mirror.PANEL_SIZE.x*.5 and box.position.x<=Mirror.PANEL_SIZE.x*.5 and box.end.y>=-Mirror.PANEL_SIZE.y*.5 and box.position.y<=Mirror.PANEL_SIZE.y*.5:
			depth=minf(depth,box.position.z)
	return depth
