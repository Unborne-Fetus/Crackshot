extends SceneTree
const Arena:=preload("res://scripts/arena.gd")
const Player:=preload("res://scripts/player.gd")
var faults:=0
var accepted:=0
var raw_steps:=0
var raw_ground:=0
var sides:Array[bool]=[]
var clock_at:=10.0

func _initialize() -> void:
	call_deferred(&"_run")
func check(ok:bool,label:String) -> void:
	if not ok:
		faults+=1
		printerr("WILDERNESS PRINT FAIL: ",label)
func frames() -> Image:
	for i in 7: await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func _run() -> void:
	for action:StringName in [&"move_left",&"move_right",&"move_forward",&"move_back",&"jump",&"crouch",&"sprint",&"dash"]:
		if not InputMap.has_action(action): InputMap.add_action(action)
	var folder:=ProjectSettings.globalize_path("res://build/footprints")
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): folder=arg.get_slice("=",1)
	DirAccess.make_dir_recursive_absolute(folder)
	var arena:=Arena.new()
	arena._basin_layout_override=1
	root.add_child(arena)
	arena.build()
	arena.set_process(false)
	arena.set_physics_process(false)
	var world:Node3D=arena.open_world
	var terrain:ShaderMaterial=world._terrain_mat
	var start:=Vector2(-2648.1248,7246.7)
	var at:Vector3=world._world(start,world._rendered_height(start)+.10)
	for j in 22:
		world.update_view(at,false)
		await physics_frame
	var walker:=Player.new()
	walker.position=at
	root.add_child(walker)
	walker.footstep.connect(func(_gait:StringName) -> void: raw_steps+=1)
	walker.ground_print_step.connect(func(p:Vector3,d:Vector3,l:bool,g:StringName) -> void:
		raw_ground+=1
		if world.record_wilderness_print(p,d,l,g,clock_at):
			accepted+=1
			sides.append(l))
	walker.reset_player(at)
	for j in 20: await physics_frame
	Input.action_press(&"move_forward")
	for j in 92:
		world.update_view(walker.global_position,false)
		await physics_frame
	Input.action_release(&"move_forward")
	walker.set_physics_process(false)
	walker.hide()
	print("WILDERNESS WALK CONTACT ",raw_steps,"/",raw_ground," at=",at," to=",walker.global_position," on_floor=",walker.is_on_floor()," collider=",(walker.get_slide_collision(0).get_collider() if walker.get_slide_collision_count()>0 else "none"))
	check(accepted>=2,"moving the actual player produced terrain contacts: "+str(accepted))
	if sides.size()>=2: check(sides[0]!=sides[1],"alternating real left/right steps")
	var protected:Vector2=arena.main_fortress.footprint.get_center()
	check(not world.record_wilderness_print(world._world(protected,world._rendered_height(protected)),Vector3.FORWARD,true,&"walk",10.0),"protected architecture")
	check(not world.record_wilderness_print(at+Vector3.UP*3.0,Vector3.FORWARD,true,&"walk",10.0),"no suspended impressions")
	var cam:=Camera3D.new()
	root.add_child(cam)
	cam.fov=54.
	cam.far=3250.
	cam.make_current()
	for site:Array in [["dirt",Vector2(-2648.1248,7249.6348)],["sand",Vector2(-246.6747,5329.848)]]:
		var key:String=site[0]
		var where:Vector2=site[1]
		var eye_map:=where+Vector2(.54,-2.18)
		var pos:Vector3=world._world(eye_map,world._rendered_height(eye_map)+1.87)
		cam.position=pos
		cam.look_at(world._world(where,world._rendered_height(where)+.019))
		arena.set_outdoor_view(true,false,-1.,false,pos)
		for j in 23:
			world.update_view(pos,false)
			await RenderingServer.frame_post_draw
		RenderingServer.global_shader_parameter_set(&"crackshot_basin_motion_seconds",10.0)
		terrain.set_shader_parameter(&"wilderness_print_until",-1.0)
		var before:=await frames()
		var placed:=0
		for j in 4:
			var mark:=where+Vector2(-.15 if j%2==0 else .15,(j-1.5)*.56)
			placed+=int(world.record_wilderness_print(world._world(mark,world._rendered_height(mark)),Vector3.FORWARD,j%2==0,&"walk",10.0))
		check(placed==4,"native "+key+" allows all four terrain stamps: "+str(placed))
		var after:=await frames()
		before.save_png(folder.path_join(key+"-before.png"))
		after.save_png(folder.path_join(key+"-track.png"))
		terrain.set_shader_parameter(&"wilderness_print_until",-1.)
		var control:=await frames()
		var seen:=0
		var outside:=0
		for y in range(after.get_height()/4,after.get_height()*7/8,2):
			for x in range(after.get_width()/5,after.get_width()*4/5,2):
				var a:=after.get_pixel(x,y)
				var b:=control.get_pixel(x,y)
				if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>.042: seen+=1
		terrain.set_shader_parameter(&"wilderness_print_until",40.0)
		RenderingServer.global_shader_parameter_set(&"crackshot_basin_motion_seconds",41.0)
		var expired:=await frames()
		terrain.set_shader_parameter(&"wilderness_print_until",-1.0)
		var time_matched:=await frames()
		for y in range(24,expired.get_height()-24,4):
			for x in range(24,expired.get_width()-24,4):
				var a:=expired.get_pixel(x,y)
				var b:=time_matched.get_pixel(x,y)
				if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>.042: outside+=1
		check(seen>12,key+" has rendered boot impressions")
		check(outside<12,key+" prints expire with no remaining marks ("+str(outside)+")")
		print("WILDERNESS PRINT WITNESS ",key," changed_samples=",seen," expired_residue=",outside)
	print("WILDERNESS PLAYER STEPS ",accepted)
	if faults==0: print("WILDERNESS FOOTPRINTS PASS")
	quit(0 if faults==0 else 1)
