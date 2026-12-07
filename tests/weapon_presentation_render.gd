extends SceneTree
const Game := preload("res://main.tscn")
const Room := preload("res://scripts/workshop_model_room.gd")
const OUT := "res://build/model-render/"
var failures:=0
var _profile_enabled:=OS.get_environment("CRACKSHOT_PROFILE_PRESENTATION")=="1"

func _profile(label:String,began:int)->void:
	if _profile_enabled:
		print("CRACKSHOT PRESENTATION TIME ",label," ",Time.get_ticks_usec()-began," us")

func _initialize()->void:
	call_deferred("_run")

func _verify(ok:bool,label:String)->void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT WEAPON PRESENTATION FAIL: ",label)

func _frames(count:int)->void:
	for i in count:
		await process_frame

func _shot(label:String)->void:
	if DisplayServer.get_name()=="headless":
		return
	var before_draw:=Time.get_ticks_usec()
	for i in 2:
		await RenderingServer.frame_post_draw
	_profile(label+" / wait for rendered frames",before_draw)
	var before_image:=Time.get_ticks_usec()
	var image:=root.get_texture().get_image()
	_verify(image!=null and not image.is_empty(),"framebuffer exists")
	if image!=null and not image.is_empty():
		_verify(image.save_png(OUT+label+".png")==OK,"capture "+label)
	_profile(label+" / readback and PNG",before_image)

func _run()->void:
	var args:=OS.get_cmdline_user_args()
	var fixture:=""
	if not args.is_empty():
		if args.size()!=1 or args[0] not in ["--fixture=held","--fixture=workshop"]:
			printerr("CRACKSHOT WEAPON PRESENTATION FAIL: expected no fixture or exactly one --fixture=held|workshop")
			quit(2)
			return
		fixture=args[0].trim_prefix("--fixture=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var before_game:=Time.get_ticks_usec()
	var game:=Game.instantiate()
	game.campaign_save_path="user://weapon_visual_preview.cfg"
	game.reward_save_path="user://weapon_visual_preview_rewards.cfg"
	root.add_child(game)
	game._start(false)
	_profile("game instantiate and start",before_game)
	var before_settle:=Time.get_ticks_usec()
	# This settling window does not inspect or capture a framebuffer. Keep
	# normal process/physics work and restore the renderer before fixtures.
	var renderer_was_enabled:=RenderingServer.render_loop_enabled
	var skip_startup_draws:=renderer_was_enabled and DisplayServer.get_name()!="headless" \
		and OS.get_environment("CRACKSHOT_SKIP_UNASSERTED_WARMUP_DRAWS")=="1"
	if skip_startup_draws:
		RenderingServer.render_loop_enabled=false
		_verify(not RenderingServer.render_loop_enabled,"unasserted startup draws are paused")
	await _frames(32)
	if skip_startup_draws:
		var pause_was_retained:=not RenderingServer.render_loop_enabled
		RenderingServer.render_loop_enabled=renderer_was_enabled
		_verify(pause_was_retained and RenderingServer.render_loop_enabled,
			"startup render pause stayed scoped; renderer restored before captures")
		if not RenderingServer.render_loop_enabled:
			quit(1)
			return
	_profile("32 startup ticks",before_settle)
	var weapon: Node3D = game.arsenal
	var person:CharacterBody3D=game.player
	person.set_physics_process(false)
	weapon.set_process(false)
	weapon.set_physics_process(false)
	var view:Camera3D=person.camera
	if fixture!="workshop":
		await _capture_held(game.arena,view,weapon)
	if fixture!="held":
		await _capture_workshop(game,person,view)
	if failures==0:
		print("CRACKSHOT WEAPON PRESENTATION PASS")
	quit(int(failures>0))

func _verify_gridline_draws(rig:Dictionary,view:Camera3D,super_form:bool,label:String)->void:
	var approved: MeshInstance3D = rig.concept_super if super_form else rig.concept_base
	var alternate: MeshInstance3D = rig.concept_base if super_form else rig.concept_super
	_verify(approved.is_visible_in_tree() and (approved.layers & view.cull_mask)!=0
		and not alternate.is_visible_in_tree(),label+": only the selected approved shell is drawable")
	var old_meshes := 0
	var drawable_legacy := 0
	for part: GeometryInstance3D in rig.chassis.find_children("*","GeometryInstance3D",true,false):
		if part == approved or part == alternate:
			continue
		old_meshes+=1
		if part.layers!=0:
			drawable_legacy+=1
	_verify(old_meshes>0 and drawable_legacy==0,
		label+": %d of %d superseded meshes regained a render layer"%[drawable_legacy,old_meshes])

func _capture_held(arena:Node3D,view:Camera3D,weapon:Node3D)->void:
	view.global_position=arena.hall_room.to_global(Vector3(-1.7,2.12,8.6))
	view.look_at(arena.hall_room.to_global(Vector3(-3.1,2.22,-9.0)))
	for slot in [0,1]:
		weapon.select_weapon(slot)
		for i in range(45):
			weapon._process(1.0/60.0)
		weapon._view.position=Vector3(.045,-.151,-.69)
		weapon._view.rotation=Vector3(.14,.80,-.24)
		var rig:Dictionary=weapon._viewmodel_rigs[slot]
		if slot==0:
			var shell:=rig.chassis.get_node("ApprovedBreakbeamExterior") as MeshInstance3D
			_verify(shell.is_visible_in_tree() and shell.mesh.get_surface_count()==4,"Breakbeam uses the painted upload exterior")
			var palette: StandardMaterial3D = shell.mesh.surface_get_material(0)
			_verify(palette != null and palette.albedo_texture != null and palette.metallic_texture != null,
				"real held exterior uses the uploaded color and metalness maps")
		else:
			var base:MeshInstance3D=rig.concept_base
			var cover:ShaderMaterial=base.get_surface_override_material(0)
			_verify(base.is_visible_in_tree() and not rig.concept_super.visible,"Gridline starts in concept base form")
			_verify(base.mesh.get_surface_count()>=7 and cover.shader==preload("res://shaders/gridline_approved.gdshader") and not cover.get_shader_parameter(&"super_shell"),"base uses loaded approved art")
			_verify_gridline_draws(rig,view,false,"standard")
		await _shot("0%d-held-base"%slot)
		if slot==0:
			weapon.super_charge=100
			_verify(weapon.activate_super(),"real Breakbeam Super activates")
			for i in range(100):
				weapon._process(1.0/60.0)
			weapon._view.position=Vector3(.045,-.151,-.69)
			weapon._view.rotation=Vector3(.14,.80,-.24)
			_verify(rig.carbon_collar.is_visible_in_tree() and rig.extension.is_visible_in_tree()
				and rig.carbon_collar.position.is_equal_approx(rig.carbon_collar_seat),"active collar seats on an intact front")
			await _shot("02-held-breakbeam-super")
			weapon.tick_timers(weapon.SUPER_DURATION+.1)
			for i in range(60):
				weapon._process(1.0/60.0)

	var grid:Dictionary=weapon._viewmodel_rigs[1]
	weapon.super_charge=100
	_verify(weapon.activate_super(),"real Gridline Super activates")
	for i in range(95):
		weapon._process(1.0/60.0)
	weapon._view.position=Vector3(.045,-.151,-.69)
	weapon._view.rotation=Vector3(.14,.80,-.24)
	var liquid:ShaderMaterial=grid.gridline_super_liquid
	_verify(grid.concept_super.is_visible_in_tree() and not grid.concept_base.visible,"Gridline Super swaps only the cosmetic shell")
	var first_fill:float=liquid.get_shader_parameter(&"reservoir")
	weapon.tick_timers(weapon.SUPER_DURATION*.38)
	weapon._process(1.0/60.0)
	_verify(float(liquid.get_shader_parameter(&"reservoir"))<first_fill-.30,"projected Super coolant follows the authentic timer")
	weapon._view.position=Vector3(.045,-.151,-.69)
	weapon._view.rotation=Vector3(.14,.80,-.24)
	_verify_gridline_draws(grid,view,true,"Super")
	await _shot("02-held-gridline-super")
	weapon.tick_timers(weapon.SUPER_DURATION+.1)
	for i in 60:
		weapon._process(1.0/60.0)
	_verify_gridline_draws(grid,view,false,"after Super expires")
	weapon.select_weapon(3)
	for i in range(60):
		weapon._process(1.0/60.0)
	weapon._view.position=Vector3(.045,-.151,-.69)
	weapon._view.rotation=Vector3(.14,.80,-.24)
	var rifle: Dictionary=weapon._viewmodel_rigs[3]
	var finish := rifle.chassis.get_node_or_null("CrimsonJasperExterior") as Node3D
	_verify(finish!=null and finish.is_visible_in_tree(),"actual held sniper displays the jasper exterior")
	_verify(rifle.feed.has_node("ForgedCarbonDisplay"),"actual held sniper retains the attached cosmetic magazine")
	await _shot("05-held-jasper-sniper")
	weapon.select_weapon(2)
	for i in 45:
		weapon.tick_timers(1.0/60.0)
		weapon._process(1.0/60.0)
	var navy: Dictionary = weapon._viewmodel_rigs[2]
	_verify(navy.chassis.has_node("ColtNavyExterior"),"actual held handgun uses the supplied Colt Navy")
	await _shot("06-held-colt-navy")
	weapon.aiming = true
	for i in 40:
		weapon._process(1.0/60.0)
	await _shot("07-aimed-colt-navy")
	weapon.aiming = false
	_verify(weapon.inspect_weapon(),"Colt retains its real inspection input")
	for i in 21:
		weapon._process(1.0/60.0)
	await _shot("08-inspect-colt-navy")
	for i in 100:
		weapon._process(1.0/60.0)
	weapon.magazines[2] -= 3
	_verify(weapon.reload_weapon(),"Colt starts the two-second reload")
	var duration: float = weapon.WEAPONS[2].reload
	weapon.tick_timers(duration*.31)
	weapon._process(.01)
	_verify(navy.seated_visual.is_visible_in_tree(),"six seated game rounds are shown before the drop")
	await _shot("09-reload-colt-navy")
	weapon.tick_timers(duration*.14)
	weapon._process(.01)
	_verify(not navy.seated_visual.visible and weapon._sidearm_cases.size() == 6,
		"drop clears the display and shows six world-space cases")
	for entry in weapon._sidearm_cases:
		var casing := entry.node as MeshInstance3D
		_verify(casing.has_node("Rim") and casing.has_node("DarkInset"),
			"ejected decorative case has a distinct rim and dark inset")

	await _shot("09b-reload-case-drop")
	weapon.tick_timers(duration*.232)
	weapon._process(.01)
	_verify(navy.seated_visual.is_visible_in_tree() and navy.offhand.is_visible_in_tree() and not navy.refill_visual.visible,
		"refill finishes against the cylinder and leaves the seated display visible")
	await _shot("09c-reload-refilled")
	weapon.tick_timers(float(weapon.WEAPONS[2].reload))
	for i in 40:
		weapon._process(1.0/60.0)
	weapon.super_charge = 100
	_verify(weapon.activate_super(),"Colt activates the time-stop super")
	for i in 100:
		weapon._process(1.0/60.0)
	_verify(weapon.sidearm_time_stop_active() and not navy.secondary.visible and navy.chassis.has_node("ColtNavyExterior"),"time stop preserves the supplied art and a single held sidearm")
	await _shot("10-time-stop-colt-navy")

func _capture_workshop(game:Node,person:CharacterBody3D,view:Camera3D)->void:
	game.playing=false
	var before_enter:=Time.get_ticks_usec()
	game._enter_surface_workshop(true)
	_profile("enter Workshop",before_enter)
	var before_settle:=Time.get_ticks_usec()
	await _frames(6)
	_profile("6 Workshop ticks",before_settle)
	var cases:Node3D=game._surface_workshop
	var studio: Node3D = cases.get_node("SharedWeaponDisplayLighting")
	_verify(studio.get_child_count()==2,"two shared Workshop lights for all weapon exhibits")
	for id: String in ["arsenal_0","arsenal_1","arsenal_2","arsenal_3"]:
		var index:int=cases._factory.catalog.find_custom(func(row:Dictionary)->bool: return row.id==id)
		_verify(index>=0,"workshop includes "+id)
		if index<0:
			continue
		var probe:Vector3=cases.inspect_position(index)
		var aim:Vector3=cases._mounts[index].global_position+Vector3.UP*.24
		person.relocate_player(probe)
		view.global_position=probe+Vector3.UP*1.08
		view.look_at(aim)
		var before_stream:=Time.get_ticks_usec()
		for i in 4:
			cases.update_case(view.global_position, -view.global_basis.z)
		_profile(id+" / exhibit stream",before_stream)
		_verify(cases._payloads.has(index) and not cases._static_specimens[index].visible,"real exhibit has streamed in")
		if not cases._payloads.has(index):
			continue
		var specimen:Node3D=cases._payloads[index]
		var visible_shells := 0
		for part: MeshInstance3D in specimen.find_children("*","MeshInstance3D",true,false):
			if part.is_visible_in_tree() and part.layers!=0:
				visible_shells+=1
				_verify((part.layers & Room.WEAPON_DISPLAY_MASK)!=0,"each visible "+id+" mesh receives the shared light")
		_verify(visible_shells>0 and (cases._static_specimens[index].layers & Room.WEAPON_DISPLAY_MASK)!=0
			and specimen.find_children("*","Light3D",true,false).is_empty(),"no dedicated lights; same setup for live and distant "+id)
		if id=="arsenal_0":
			_verify(specimen.find_child("ApprovedBreakbeamExterior",true,false)!=null,"display keeps the approved Breakbeam art")
		elif id=="arsenal_1":
			_verify(not specimen.find_children("GridlineConceptBase","MeshInstance3D",true,false).is_empty(),"actual Gridline exhibit shares the approved art")
		elif id=="arsenal_2":
			_verify(specimen.find_child("ColtNavyExterior",true,false)!=null,"actual handgun exhibit shares the supplied Colt Navy")
		else:
			_verify(specimen.find_child("CrimsonJasperExterior",true,false)!=null,"actual sniper exhibit uses the jasper exterior")
		await _shot("03-workshop-"+id)
		if id=="arsenal_3":
			continue
		var cover_name := "ApprovedBreakbeamExterior" if id=="arsenal_0" else "GridlineConceptBase"
		var nearby := specimen.find_children(cover_name,"MeshInstance3D",true,false)
		if not nearby.is_empty():
			var piece: MeshInstance3D=nearby[0]
			var focus:=piece.to_global(piece.mesh.get_aabb().get_center())
			var basis:=piece.global_basis.orthonormalized()
			var span:=maxf(.34,(piece.global_basis*Vector3(0,0,piece.mesh.get_aabb().size.z)).length())
			var proof_camera:=Camera3D.new()
			root.add_child(proof_camera)
			proof_camera.global_position=focus+(basis.x*.96+basis.y*.09)*span*1.38
			proof_camera.look_at(focus,basis.y)
			proof_camera.make_current()
			await _shot("04-workshop-close-"+id)
			proof_camera.free()
			view.make_current()
