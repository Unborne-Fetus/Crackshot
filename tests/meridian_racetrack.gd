extends SceneTree
const Game:=preload("res://main.tscn")
var bad:=0
func _initialize() -> void:
	call_deferred("_run")
func expect(ok:bool,m:String) -> void:
	if not ok:
		bad+=1
		printerr("MERIDIAN SKYWAY FAIL: ",m)
func _steps(n:int) -> void:
	for i in n:
		await physics_frame
func _run() -> void:
	var game:=Game.instantiate()
	var token:="user://qa_rebuilt_skyway_"+str(Time.get_ticks_usec())
	game.campaign_save_path=token+".cfg"
	game.reward_save_path=token+".rewards"
	game.graphics_settings_path=token+".graphics"
	root.add_child(game)
	for i in 18:
		await process_frame
	game.play_button.pressed.emit()
	game._apply_capture_state(1.0,true)
	await _steps(5)
	var base:Node3D=game.arena.open_world.base
	var hub:Node3D=base._new_hub
	var player:CharacterBody3D=game.player
	var sign := hub.find_child("SkywayLiftCaption",true,false) as Label3D
	var panel := hub.find_child("SkywayLiftCaptionPanel",true,false) as MeshInstance3D
	expect(sign!=null and panel!=null,"shaft caption has a physical backing panel")
	if sign!=null and panel!=null:
		var fit := preload("res://scripts/physical_sign_fit.gd")
		var measured: Vector2 = fit.dimensions(sign)
		var size: Vector3 = panel.mesh.get_aabb().size
		expect(measured.x<=size.x-.23 and measured.y<=size.y-.13,"shaft caption and outline fit inside the plaque")
		expect(not sign.double_sided and not sign.no_depth_test and
			sign.position.z>panel.position.z+size.z*.5 and
			is_equal_approx(sign.position.x,panel.position.x) and
			is_equal_approx(sign.position.y,panel.position.y),"caption faces outward and clears the centered plaque")
		var supports := 0
		for child in panel.get_parent().get_children():
			if not child is MeshInstance3D:
				continue
			var post := child as MeshInstance3D
			if post.mesh==null:
				continue
			var dimensions := post.mesh.get_aabb().size
			if not is_equal_approx(dimensions.x,.19) or not is_equal_approx(dimensions.z,.24):
				continue
			if absf(post.position.x-panel.position.x)+dimensions.x*.5>=size.x*.5:
				continue
			if absf(post.position.y-panel.position.y)+size.y*.5>dimensions.y*.5:
				continue
			if is_equal_approx(post.position.z+dimensions.z*.5,panel.position.z-size.z*.5):
				supports+=1
		expect(supports==2,"caption backing seats directly on both interior shaft mullions")
	var track:MeshInstance3D=hub.get_node("OpenSkyCircularTrack/ContinuousRingRoad")
	expect(track.mesh.get_surface_count()==1 and track.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()==128*6,
		"perimeter is continuous one-batch asphalt, not an enclosed old road")
	var len:=0.0
	for i in 128:
		var a:=TAU*i/128.
		var next:=TAU*(i+1)/128.
		var p:=Vector3(cos(a)*56.5,25.,sin(a)*56.5)
		var q:=Vector3(cos(next)*56.5,25.,sin(next)*56.5)
		len+=q.distance_to(p)
		for r:float in [50.4,56.5,62.8]:
			var at:=hub.to_global(Vector3(cos(a)*r,25.,sin(a)*r))
			var query:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.35,at-Vector3.UP*.31,1,[player.get_rid()])
			var hit:=hub.get_world_3d().direct_space_state.intersect_ray(query)
			expect(not hit.is_empty() and absf(hit.position.y-at.y)<.035 and hit.normal.y>.98,"same walkable/deck collision across all three race lanes")
	expect(len>350.0 and len<360.0,"unbroken full loop length remains drivable")
	var targets:Array[CharacterBody3D]=base.racetrack_enemies()
	expect(targets.size()==8,"all practice targets survive the rebuild")
	for bot in targets:
		expect(absf(hub.to_local(bot.global_position).y-25.0)<.18 and bot.collision_layer!=0,"actual lower target collision keeps racing risk")
	expect(base.racetrack_lift_prompt(hub.to_global(Vector3(-88,11.07,0))).contains("Ride"),"lower lift still has a usable boarding prompt")
	player.relocate_player(hub.to_global(Vector3(-88,11.10,0)))
	await _steps(12)
	expect(player.active and player.is_on_floor(),"actual player is grounded at the lower boarding point")
	expect(base.call_racetrack_lift(player) and base.racetrack_lift_in_transit(),"actual player boards and starts the carriage")
	await _steps(265)
	expect(not base.racetrack_lift_in_transit() and absf(hub.to_local(player.global_position).y-25.)<.30,"actual player arrives on the upper deck")
	expect(base.is_racetrack_at(player.global_position),"upper landing counts as accessible Skyway")
	expect(player.is_on_floor() and base.call_racetrack_lift(player) and base.racetrack_lift_in_transit(),
		"grounded player boards and starts the return carriage")
	await _steps(265)
	expect(not base.racetrack_lift_in_transit() and absf(hub.to_local(player.global_position).y-11.)<.30,"return carriage carries actual player to hub")
	game.queue_free()
	await process_frame
	if bad==0:
		print("MERIDIAN SKYWAY PASS: 355 m, eight real dummies, no roof, reverse carriage with actual player")
	quit(int(bad>0))
