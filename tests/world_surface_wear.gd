extends SceneTree
const RAMP_BASE := preload("res://scripts/meridian_base.gd")
## Headless: test real-game assets, campaign save/reload and age progression.
## Display: also capture three same-camera before/after levels in Compatibility.
const Game = preload("res://main.tscn")
const Wear = preload("res://scripts/surface_age.gd")
const Save = preload("res://scripts/campaign_save.gd")
var SavePath := "user://qa_surface_weather_%d.cfg" % Time.get_ticks_usec()

func _aim_at(game: Node, point: Vector3) -> void:
	var direction: Vector3 = (point-game.player.camera.global_position).normalized()
	game.player.rotation.y=atan2(-direction.x,-direction.z)
	game.player._pitch=asin(direction.y)
	game.player._head.rotation.x=game.player._pitch
	game.player._reset_view_samples()
	game.player._render_view()

func _initialize() -> void:
	call_deferred("_run")

func _setup() -> Node3D:
	var game := Game.instantiate() as Node3D
	game.campaign_save_path = SavePath
	game.reward_save_path = SavePath+".rewards"
	root.add_child(game)
	return game

func _frame(cam: Camera3D, base: Node3D, start: Vector3, target: Vector3, name: String) -> Image:
	cam.global_position = base.to_global(start)
	cam.look_at(base.to_global(target))
	for i in range(5):
		await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	assert(img != null and not img.is_empty())
	assert(img.save_png("user://surface_wear_"+name+".png")==OK)
	return img

func _run() -> void:
	assert(Save.clear([SavePath,SavePath+".rewards"]))
	var t := Wear.new()
	t.restore(INF)
	assert(t.checkpoint()==0)
	for i in range(24):
		t.advance(.25,false)
	assert(t.factor()==0 and t.checkpoint()==0)
	t.advance(100.,true)
	assert(is_equal_approx(t.seconds,.25))
	for i in range(19):
		t.advance(.25,true)
	assert(t.checkpoint()==5 and is_equal_approx(t.factor(),5./2700.))
	t.restore(1e12)
	assert(t.factor()==1. and t.hub_checkpoint()==2700)
	t.preview_hub_polish(.25)
	assert(is_equal_approx(t.hub_visual_factor(),.75) and t.hub_checkpoint()==2700)
	# Invalid preview values cannot poison the shader age or saved clock.
	for invalid: float in [NAN,INF,-INF]:
		t.preview_hub_polish(invalid)
		assert(is_equal_approx(t.hub_visual_factor(),.75))
		assert(t.hub_checkpoint()==2700 and t.factor()==1.0)
	t.preview_hub_polish(-2.0)
	assert(t.hub_visual_factor()==1.0)
	t.preview_hub_polish(2.0)
	assert(t.hub_visual_factor()==0.0 and t.hub_checkpoint()==2700)
	t.set_enabled(false)
	t.preview_hub_polish(.25)
	assert(t.hub_visual_factor()==0.0 and t.factor()==0.0)
	t.set_enabled(true)
	assert(is_equal_approx(t.hub_visual_factor(),.75) and t.factor()==1.0)
	t.preview_hub_polish(.5)
	t.advance(.25,true)
	assert(is_equal_approx(t.hub_visual_factor(),.5) and t.factor()==1.)
	t.preview_hub_polish(0)
	assert(t.hub_visual_factor()==1.0 and t.hub_checkpoint()==2700)
	t.polish_hub()
	assert(t.factor()==1. and t.hub_checkpoint()==0)
	for i in range(20):
		t.advance(.25,true)
	assert(t.factor()==1. and t.hub_checkpoint()==5)
	t.restore(2700,2700)
	for i in 20:
		t.advance(.25,true,1.0)
	assert(t.hub_checkpoint()==2660 and t.checkpoint()==2700,"full rain washes saturated hub wear only")
	t.advance(.25,false,1.0)
	assert(t.hub_checkpoint()==2660,"paused rain cannot advance wear")
	t.set_enabled(false)
	t.advance(.25,true,1.0)
	t.set_enabled(true)
	assert(t.hub_checkpoint()==2660,"disabled wear cannot be changed by rain")
	t.restore(1200,2)
	t.advance(100.,true,1.0)
	assert(t.hub_checkpoint()==0 and is_equal_approx(t.seconds,1200.25),"wash cannot underflow; long frames remain bounded")
	t.restore(1200,100)
	t.advance(.25,true,NAN)
	assert(is_equal_approx(t.hub_seconds,100.25),"invalid rain is treated as dry weather")
	t.restore(1200,100)
	t.preview_hub_polish(.25)
	t.advance(.25,true,1.0)
	assert(t.hub_checkpoint()==98 and is_equal_approx(t._hub_polish_preview,.25),"rain preserves in-progress polish preview")
	var game := _setup()
	await process_frame
	assert(game._surface_age.checkpoint()==0)
	var base: Node3D = game.arena.open_world.base
	var rail: ShaderMaterial = base._materials[&"exposed_rail"]
	assert(rail.get_shader_parameter(&"exposed_bare_metal")==true)
	assert(is_equal_approx(float(rail.get_shader_parameter(&"finish_roughness")),.16))
	assert(is_equal_approx(float(rail.get_shader_parameter(&"finish_metallic")),.96))
	for slot in [&"trim",&"deck",&"cladding"]:
		assert(base._materials[slot]!=rail)
		assert(base._materials[slot].get_shader_parameter(&"exposed_bare_metal")!=true)
	var station:Node3D=base._new_hub
	var ramp_rails:=0
	var ramp_joins:=0
	var engine_rims:=0
	for piece:Node in station.find_children("*","MeshInstance3D",true,false):
		if str(piece.name).begins_with("RoadGuard"):
			if str(piece.name).begins_with("RoadGuardJoin"):
				assert(piece.material_override==station.get_node("StarboardKeel/RecessedDeckRim").material_override,"short uphill returns share the adjacent charcoal hull finish")
				ramp_joins+=1
			else:
				var ramp_finish := piece.material_override as ShaderMaterial
				assert(ramp_finish != null and ramp_finish.shader==rail.shader
					and ramp_finish.get_shader_parameter(&"exposed_bare_metal")==true
					and is_equal_approx(float(ramp_finish.get_shader_parameter(&"finish_roughness")),.16)
					and is_equal_approx(float(ramp_finish.get_shader_parameter(&"finish_metallic")),.96)
					and is_equal_approx(float(ramp_finish.get_shader_parameter(&"station_arrival_rail_end")),piece.get_aabb().size.y*.5),
					"uphill taper preserves the real wear-aware exposed base of each rail")
				ramp_rails+=1
		if str(piece.name).begins_with("ThrusterCore"):
			assert(piece.material_override==rail,"each aft keel core uses wear-aware glossy finish")
			engine_rims+=1
	assert(ramp_rails==2 and ramp_joins==2 and engine_rims==8,"two ramp rails, two bow connections and eight engine rims retain their authored finish")
	if DisplayServer.get_name()!="headless":
		game.set_process(false)
		var camera := Camera3D.new()
		root.add_child(camera)
		camera.make_current()
		var cases := [
			[station.position+Vector3(93.0,-2.5,119.0),station.position+Vector3(96.50,-2.9,120.5),"ramp"],
			[station.position+Vector3(91,-.2,29),station.position+Vector3(91,.77,22),"engine"],
			[Vector3(-3.4,1.3,58.3),Vector3(0.8,0.1,65.8),"road"]
		]
		for case: Array in cases:
			game.arena.set_outdoor_view(true)
			game._surface_age.restore(0)
			var fresh := await _frame(camera,base,case[0],case[1],case[2]+"_new")
			game.arena.set_outdoor_view(true)
			game._surface_age.restore(2700)
			var aged := await _frame(camera,base,case[0],case[1],case[2]+"_aged")
			assert(fresh.get_size()==aged.get_size())
			var counts := 0
			for y in range(int(fresh.get_height()/3.0), int(fresh.get_height()*2.0/3.0), 4):
				for x in range(int(fresh.get_width()/3.0), int(fresh.get_width()*2.0/3.0), 4):
					var df := fresh.get_pixel(x,y)-aged.get_pixel(x,y)
					counts += int(absf(df.r)+absf(df.g)+absf(df.b)>.05)
			assert(counts>10, "weathered and fresh materials must visibly differ in "+case[2])
			print("WORLD SURFACE WEAR RENDER ",case[2],": ",counts," changed crop samples")
		camera.free()
		game.set_process(true)
	game._surface_age.restore(1418)
	game._start(false)
	game.player.relocate_player(game.arena.spawn_point)
	for i in range(36):
		await physics_frame
	game._sync_zone()
	game.playing = true
	game.player.active = true
	game.capture_confirmed = true
	assert(game._can_polish_hub(),"must be on the actual Meridian floor")
	assert(game._gear_name(&"")=="Hub Cleaning Spray" and game.arsenal.slot==0)
	var event := InputEventAction.new()
	event.action = &"reward_use"
	event.pressed = true
	game._input(event)
	var before_cleaning: float = game._surface_age.hub_visual_factor()
	game.player._pitch = 0.0
	game.player._head.rotation.x = 0.0
	game.player._render_view()
	game._tick_hub_polisher(.25,true)
	assert(game._surface_age.hub_visual_factor()==before_cleaning and not game.arsenal.input_suspended)
	game.player._apply_look_angles(Vector2(0,deg_to_rad(71.0)))
	game.player._render_view()
	assert(game._polisher_contacts(0).size()==2,"reachable deck supports both contacts")
	game._tick_hub_polisher(.25,true)
	var first_pass: float = game._surface_age.hub_visual_factor()
	game._tick_hub_polisher(.25,true)
	var second_pass: float = game._surface_age.hub_visual_factor()
	assert(0.0<second_pass and second_pass<first_pass and first_pass<before_cleaning)
	assert(game.arsenal.input_suspended and game._polisher.visible)
	event.pressed = false
	game._input(event)
	game._tick_hub_polisher(.25,true)
	assert(not game.arsenal.input_suspended and not game._polisher.visible)
	assert(game._surface_age.hub_checkpoint()>=1418)
	event.pressed = true
	var old_zone: int = game.current_range
	game.current_range = game.arena.RangeId.WORLD
	game._input(event)
	for i in range(8):
		game._tick_hub_polisher(.25,true)
	assert(game._surface_age.hub_checkpoint()>=1418 and not game.arsenal.input_suspended)
	game.current_range = old_zone
	game._input(event)
	for i in range(8):
		game._tick_hub_polisher(.25,true)
	assert(game._surface_age.hub_checkpoint()==0 and game._surface_age.checkpoint()>=1418)
	assert(game.arsenal.input_suspended and game._polisher.visible and game._polish_finished,"completed tools keep moving while held")
	for i in 8:
		game._tick_hub_polisher(.25,true)
	assert(game._polisher.visible and game._surface_age.hub_checkpoint()==0,"cleaning continues without repeatedly resetting the checkpoint")
	event.pressed=false
	game._input(event)
	game._tick_hub_polisher(.25,true)
	event.pressed=true
	assert(not game.arsenal.input_suspended and game.arsenal.slot==0)
	var checkpoint := Save.read(SavePath)
	assert(checkpoint.surface_age_seconds>=1418 and checkpoint.surface_hub_age_seconds==0)
	game.free()
	await process_frame
	game = _setup()
	await process_frame
	assert(game._surface_age.checkpoint()==checkpoint.surface_age_seconds)
	assert(game._surface_age.hub_checkpoint()==0)
	assert(Save.read(SavePath).position==checkpoint.position)
	# Test the exact reported ramp, grounded hit normal, and real tool tip.
	base=game.arena.open_world.base
	station=base._new_hub
	game._start(false)
	game.player.relocate_player(base.to_global(base.north_ramp_at(34.)+Vector3.UP*.055))
	game.player.rotation.y=0.0
	game.player._pitch=deg_to_rad(-75.0)
	game.player._head.rotation.x=game.player._pitch
	for i in range(12):
		await physics_frame
	game._sync_zone()
	game.capture_confirmed=true
	_aim_at(game,base.to_global(base.north_ramp_at(33.18)))
	game.player._render_view()
	assert(game.player.is_on_floor())
	var contacts: Array[Dictionary] = game._polisher_contacts(0.0)
	assert(contacts.size()==2 and absf(contacts[0].normal.z)>.20 and absf(contacts[1].normal.z)>.20)
	game._input(event)
	game._tick_hub_polisher(.25,true)
	var polisher:Node3D=game._polisher
	assert(polisher.visible and polisher.get_node("CleaningSprayBottle")!=null and polisher.get_node_or_null("RotatingBrush")==null)
	var nozzle: Vector3 = polisher.to_global(game.HUB_POLISHER.NOZZLE)
	assert(nozzle.distance_to(contacts[0].position)>.15 and nozzle.distance_to(contacts[0].position)<.27,"spray has clearance from the actual surface")
	var mist := polisher.get_node("CleaningMist") as MultiMeshInstance3D
	assert(mist.multimesh.instance_count==64 and mist.multimesh.use_colors and mist.multimesh.mesh is QuadMesh,"soft mist uses one bounded billboard batch")
	var droplet_atlas:Image=mist.multimesh.mesh.material.albedo_texture.get_image()
	assert(droplet_atlas.get_size()==Vector2i(64,64) and droplet_atlas.has_mipmaps(),
		"the current 64px mist texture keeps its mip chain")
	assert(droplet_atlas.get_pixel(32,32).a>0.95 and droplet_atlas.get_pixel(16,32).a>0.15
		and droplet_atlas.get_pixel(16,32).a<0.40 and droplet_atlas.get_pixel(0,0).a<0.01,
		"droplets use the authored soft radial falloff, not an opaque square")
	assert((polisher.get_node("ClothContact") as Node3D).global_position.distance_to(contacts[1].position)<.003)
	assert(polisher.get_node("PolisherRightGlove").is_visible_in_tree())
	assert(polisher.get_node("ClothContact/ClothLeftGlove").is_visible_in_tree())
	_aim_at(game,game.player.camera.global_position+Vector3.UP*4.0+Vector3.FORWARD*3.0)
	game.player._render_view()
	game._tick_hub_polisher(.25,true)
	assert(not polisher.visible and game._polish_elapsed==0.0 and not game.arsenal.input_suspended)
	game.player.relocate_player(base.to_global(base.north_ramp_at(34.)+Vector3.UP*3.0))
	assert(game._polisher_contacts(0).is_empty(),"an airborne camera cannot start a cleaning pass")
	# Use real arrival steel and glazing collisions, following the live rotated panels.
	var hub_base: Node3D = game.arena.open_world.base
	var arrival := station.get_node("StarboardArrival") as Node3D
	var jamb: StaticBody3D
	var pane: StaticBody3D
	for child: Node in arrival.get_children():
		if not child is StaticBody3D or child.position.x < 91.0:
			continue
		if String(child.name).begins_with("RecessedPortalJambBody"):
			jamb = child
		elif String(child.name).begins_with("HubGlazedWingBody"):
			pane = child
	assert(is_instance_valid(jamb) and is_instance_valid(pane),"live arrival steel and glazing bodies exist")
	var jamb_shape := jamb.get_child(0) as CollisionShape3D
	var jamb_width: float = (jamb_shape.shape as BoxShape3D).size.x
	var wall_surface: float = -.5*jamb_width
	game.player.relocate_player(jamb.to_global(Vector3(wall_surface-1.0,11.055-jamb.position.y,0)))
	for i in 16:
		await physics_frame
	game._sync_zone()
	var wall_point: Vector3 = jamb.to_global(Vector3(wall_surface,12.70-jamb.position.y,0))
	_aim_at(game,wall_point)
	contacts = game._polisher_contacts(.24)
	assert(game.player.is_on_floor() and contacts.size()==2 and contacts[0].polish_kind==&"wall" and contacts[0].shape==contacts[1].shape and absf(contacts[0].normal.y)<.18,
		"grounded position reaches real vertical hub steel")
	game._input(event)
	game._tick_hub_polisher(.25,true)
	assert(polisher.visible and polisher.global_basis.y.dot(contacts[0].normal)>.99,
		"brush rotates onto the wall and sleeve stays attached")
	assert(polisher.get_node("ClothContact/YellowMicrofiberCloth")!=null and polisher.get_node("ClothContact/ClothLeftGlove").is_visible_in_tree())
	game._end_hub_polish()

	var pane_shape := pane.get_child(0) as CollisionShape3D
	# The fitted bow pane uses a convex miter. Probe its actual interior
	# face, rather than assuming a symmetric rectangular collider.
	var pane_surface: float
	var pane_end_z: float
	if pane_shape.shape is BoxShape3D:
		var pane_size: Vector3 = (pane_shape.shape as BoxShape3D).size
		pane_surface=-.5*pane_size.x
		pane_end_z=.5*pane_size.z
	else:
		assert(pane_shape.shape is ConvexPolygonShape3D,"fitted pane retains convex collision")
		var points: PackedVector3Array = (pane_shape.shape as ConvexPolygonShape3D).points
		assert(points.size()==8,"fitted pane retains its eight physical corner vertices")
		pane_surface=INF
		pane_end_z=-INF
		for point:Vector3 in points:
			pane_surface=minf(pane_surface,point.x)
		for point:Vector3 in points:
			if absf(point.x-pane_surface)<.001:
				pane_end_z=maxf(pane_end_z,point.z)
	assert(is_finite(pane_end_z) and pane_end_z>0.0 and absf(pane_surface+.12)<.002,"actual interior glass face and positive-end seam are valid")
	# The central mullion now has its own solid collision. Test the
	# clear half of the same pane, not the structural post at z=0.
	var clear_z := pane_end_z*.5
	var approach: Vector3 = pane.to_global(Vector3(pane_surface-1.05,11.055-pane.position.y,clear_z))
	game.player.relocate_player(approach)
	for i in 16:
		await physics_frame
	game._sync_zone()
	var pane_point: Vector3 = pane.to_global(Vector3(pane_surface,12.62-pane.position.y,clear_z))
	_aim_at(game,pane_point)
	contacts = game._polisher_contacts(.11)
	assert(game.player.is_on_floor() and contacts.size()==2 and contacts[0].polish_kind==&"window" and contacts[0].shape==contacts[1].shape,
		"both tools stay on one physical pane")

	# A centre hit near the frame is not enough when the brush/rag cannot
	# both remain on the same physical pane.
	# The outer miter is covered by a solid corner frame. Aim just
	# beside the central mullion (.20 m wide): the center ray sees glass,
	# but one of the two laterally offset contacts intersects the frame.
	var edge_z := .22
	game.player.relocate_player(pane.to_global(Vector3(pane_surface-1.05,11.055-pane.position.y,edge_z)))
	for i in 16:
		await physics_frame
	_aim_at(game,pane.to_global(Vector3(pane_surface,12.63-pane.position.y,edge_z)))
	var pane_eye: Vector3 = game.player.camera.global_position
	var pane_front: Vector3 = -game.player.camera.global_basis.z
	var pane_edge: Dictionary = game._polish_raycast(pane_eye,pane_eye+pane_front*game.POLISH_REACH,hub_base._body)
	assert(not pane_edge.is_empty() and pane_edge.get("collider")==pane and pane_edge.polish_kind==&"window" and game._polisher_contacts(0).is_empty(),
		"clear center ray cannot authorize contact across the solid mullion")
	game.player.relocate_player(approach)
	for i in 16:
		await physics_frame
	_aim_at(game,pane_point)

	# A wall/floor prop on the nearest ray must block contact, not be skipped.
	# Locate it on the actual clear-pane ray instead of at the center mullion.
	assert(game._polisher_contacts(0).size()==2,"the clear pane is reachable before adding the blocker")
	var clean_eye: Vector3 = game.player.camera.global_position
	var obstacle := StaticBody3D.new()
	var blocker := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size=Vector3(.42,.48,.22)
	blocker.shape=box
	obstacle.add_child(blocker)
	root.add_child(obstacle)
	obstacle.global_position=clean_eye.lerp(pane_point,.58)
	await physics_frame
	await physics_frame
	var obstruction_ray := PhysicsRayQueryParameters3D.create(clean_eye,pane_point,1,[game.player.get_rid()])
	var obstruction_hit: Dictionary = game.player.get_world_3d().direct_space_state.intersect_ray(obstruction_ray)
	assert(obstruction_hit.get("collider")==obstacle,"the blocker is the nearest object on the pane ray")
	assert(game._polisher_contacts(0).is_empty(),"an intervening prop blocks the cleaning ray")
	obstacle.free()
	await physics_frame
	await physics_frame

	game._surface_age.restore(1800,1800)
	var glass: StandardMaterial3D = station._colors["glass"]
	var fresh_glass := Color("#eeeeee4a")
	fresh_glass.a*=.25
	var aged_glass := glass.albedo_color
	assert(aged_glass.a>fresh_glass.a and glass.roughness>.13)
	assert(is_equal_approx(aged_glass.r,aged_glass.g) and is_equal_approx(aged_glass.g,aged_glass.b),"weathered glazing retains neutral tint")
	game._input(event)
	game._tick_hub_polisher(.25,true)
	assert(polisher.visible and polisher.get_node("ClothContact").global_position.distance_to(game._polisher_contacts(0.0)[1].position)<.003)
	assert(glass.albedo_color.a<aged_glass.a,"glazing responds to a live polishing preview")
	game._end_hub_polish()
	assert(glass.albedo_color==aged_glass and game._surface_age.hub_checkpoint()==1800,
		"cancelling resets glass preview and leaves save state intact")
	game._input(event)
	for i in range(8):
		game._tick_hub_polisher(.25,true)
	assert(glass.albedo_color==fresh_glass and game._surface_age.hub_checkpoint()==0,
		"completing the real pane contact restores the hub glass")
	assert(game._surface_age.checkpoint()>=1800 and Save.read(SavePath).surface_hub_age_seconds==0,
		"glass completion preserves planet age and saves only the normal hub checkpoint")
	game.player.relocate_player(pane.to_global(Vector3(pane_surface-5.6,11.055-pane.position.y,0.0)))
	for i in 16:
		await physics_frame
	_aim_at(game,pane_point)
	assert(game._polisher_contacts(0).is_empty(),"long-range glazing cannot be cleaned")

	game.free()
	assert(Save.clear([SavePath,SavePath+".rewards"]))
	print("CRACKSHOT WORLD SURFACE WEAR PASS: clipped active clock, glossy steel, grounded floor/wall/window contacts, rag, occlusion, and hub-only restoration across reload")
	quit()
