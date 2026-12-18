extends SceneTree
## Distinguish a sky gap in a cold teleported test camera from a real
## crack in the settled outdoor horizon.
const Arena := preload("res://scripts/arena.gd")
const World := preload("res://scripts/open_world.gd")
const Graphics := preload("res://scripts/graphics_preferences.gd")

func _initialize() -> void:
	call_deferred(&"_run")

func _run() -> void:
	var arena := Arena.new()
	arena._basin_layout_override=1
	root.add_child(arena)
	arena.build()
	var world: Node3D=arena.open_world
	world.wilderness_front_horizon=not OS.get_cmdline_user_args().has("--prior-order")
	var q := Vector2(943.,1026.)
	var at: Vector3=world._world(q,world._rendered_height(q)+3.2)
	var aim_q := q+Vector2(-.25,.96)*34.0
	var aim: Vector3=world._world(aim_q,world._rendered_height(aim_q)+2.9)
	var camera := Camera3D.new()
	camera.fov=70.0
	camera.far=Graphics.outdoor_clip(0,true)
	root.add_child(camera)
	camera.position=at
	camera.look_at(aim)
	camera.make_current()
	arena.set_outdoor_view(true,false,-1.0,false,at)
	var folder := ProjectSettings.globalize_path("res://build/wilderness-horizon")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): folder=arg.get_slice("=",1)
	DirAccess.make_dir_recursive_absolute(folder)
	var warm_ticks := 0
	for i in 2200:
		world.update_view(at,false)
		await RenderingServer.frame_post_draw
		warm_ticks=i+1
		if i==70:
			root.get_texture().get_image().save_png(folder.path_join("cold.png"))
			print("HORIZON EARLY groups=",world._coarse.size()," pending=",world._coarse_queue.size())
		if i==195:
			root.get_texture().get_image().save_png(folder.path_join("looking-ahead.png"))
			var focus_group: Vector2i=world._coarse_key(world._cell(q))
			var seen_front := 0
			for key: Vector2i in world._coarse:
				var rel:=key-focus_group
				if rel.y>0 and absi(rel.x)<=rel.y: seen_front+=1
			print("HORIZON AIMED groups=",world._coarse.size()," visible-facing=",seen_front)
			if OS.get_cmdline_user_args().has("--cold-only"):
				quit(0)
				return
		if i>210 and world._coarse_queue.is_empty(): break
	root.get_texture().get_image().save_png(folder.path_join("settled.png"))
	print("HORIZON SETTLED groups=",world._coarse.size()," pending=",world._coarse_queue.size()," ticks=",warm_ticks)
	quit(0 if world._coarse_queue.is_empty() else 1)
