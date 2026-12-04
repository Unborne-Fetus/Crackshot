extends SceneTree
## Headless: test real-game assets, campaign save/reload and age progression.
## Display: also capture three same-camera before/after levels in Compatibility.
const Game = preload("res://main.tscn")
const Wear = preload("res://scripts/surface_age.gd")
const Save = preload("res://scripts/campaign_save.gd")
const SavePath := "user://qa_surface_weather_disposable.cfg"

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
	t.polish_hub()
	assert(t.factor()==1. and t.hub_checkpoint()==0)
	for i in range(20):
		t.advance(.25,true)
	assert(t.factor()==1. and t.hub_checkpoint()==5)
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
	var count := 0
	for child: Node in base.get_children():
		if child is MeshInstance3D and child.mesh and child.mesh.surface_get_material(0)==rail:
			count += 1
	assert(count>=2, "the real ramp and engine trims must use the glossy finish")
	if DisplayServer.get_name()!="headless":
		game.set_process(false)
		var camera := Camera3D.new()
		root.add_child(camera)
		camera.make_current()
		var cases := [
			[Vector3(3.15,6.18,39.9),Vector3(4.3,5.0,38.4),"ramp"],
			[Vector3(23.3,4.3,13.6),Vector3(22.35,5.95,8.8),"engine"],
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
	assert(game._gear_name(&"")=="Hub Polisher" and game.arsenal.slot==0)
	var event := InputEventAction.new()
	event.action = &"reward_use"
	event.pressed = true
	game._input(event)
	game._tick_hub_polisher(.25,true)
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
	game.free()
	assert(Save.clear([SavePath,SavePath+".rewards"]))
	print("CRACKSHOT WORLD SURFACE WEAR PASS: clipped active clock, glossy steel, stock-kit hold/release, and hub-only restoration across reload")
	quit()
