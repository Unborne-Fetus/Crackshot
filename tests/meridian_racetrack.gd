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
	# This is the exterior roof collar, not the passenger opening. Walk
	# toward the glass from the roof through the old oversized slot.
	var roof_entry := hub.to_global(Vector3(-80.05,hub.PORT_ROOF_Y+.06,0))
	player.relocate_player(roof_entry)
	player.look_at(roof_entry+hub.global_basis*Vector3.LEFT,Vector3.UP)
	await _steps(7)
	expect(player.is_on_floor(),"real player starts on the port roof beside the shaft")
	Input.action_press(&"move_forward")
	await _steps(34)
	Input.action_release(&"move_forward")
	await _steps(8)
	var roof_foot:Vector3=hub.to_local(player.global_position)
	expect(player.is_on_floor() and roof_foot.x<-82.6 and roof_foot.x>=-84.15 and absf(roof_foot.y-hub.PORT_ROOF_Y)<.10,
		"walking across the roof collar reaches the outer glazing without dropping below the roof, got %s" % roof_foot)
	var sign := hub.find_child("SkywayLiftCaption",true,false) as Label3D
	var panel := hub.find_child("SkywayLiftCaptionPanel",true,false) as MeshInstance3D
	expect(sign!=null and panel!=null,"shaft caption has a physical backing panel")
	if sign!=null and panel!=null:
		var fit := preload("res://scripts/physical_sign_fit.gd")
		var measured: Vector2 = fit.dimensions(sign)
		var size: Vector3 = panel.mesh.get_aabb().size
		expect(measured.x<=size.x-.23 and measured.y<=size.y-.13,"shaft caption and outline fit inside the plaque")
		var label_offset:=panel.basis.inverse()*(sign.position-panel.position)
		expect(not sign.double_sided and not sign.no_depth_test and label_offset.z>size.z*.5
			and Vector2(label_offset.x,label_offset.y).length()<.002
			and panel.basis.z.dot(Vector3.RIGHT)>.999 and sign.basis.is_equal_approx(panel.basis),
			"caption faces the current inboard approach and clears the centered plaque")
		var shaft:=panel.get_parent()
		var header:=shaft.get_node_or_null("SkywayLiftCaptionRail") as MeshInstance3D
		var mounts:=shaft.find_children("SkywayLiftCaptionMount*","MeshInstance3D",false,false)
		expect(mounts.size()==2 and header!=null,"current lift plaque has two physical mounts and a fixed header")
		if header!=null:
			var bar:=header.transform*header.get_aabb()
			var plaque:=panel.transform*panel.get_aabb()
			var anchored:=0
			for part:MeshInstance3D in shaft.find_children("LiftTowerPost*","MeshInstance3D",false,false):
				var post:=part.transform*part.get_aabb()
				if absf(bar.position.x-post.end.x)<.002 and post.position.y<bar.position.y and post.end.y>bar.end.y and \
					minf(bar.end.z,post.end.z)>maxf(bar.position.z,post.position.z):
					anchored+=1
			expect(anchored==2,"header meets both actual inboard shaft posts")
			for mount:MeshInstance3D in mounts:
				var box:=mount.transform*mount.get_aabb()
				expect(absf(box.position.x-bar.end.x)<.002 and absf(box.end.x-plaque.position.x)<.002
					and box.position.z>plaque.position.z and box.end.z<plaque.end.z,
					"mount physically bridges the header and plaque")
			expect(plaque.position.y>hub.DECK_Y+3.5,"caption and mounts leave the lower walk-through clear")
	# Use the real player's camera and upper track/landing geometry rather
	# than an isolated preview. Both notices must read before the gate.
	var notices:Array[Label3D]=[]
	var measured_fit:=preload("res://scripts/physical_sign_fit.gd")
	for key:String in ["UpperLiftCaption","UpperAtriumCaption"]:
		var notice:=hub.find_child(key,true,false) as Label3D
		expect(notice!=null,"upper approach has a marked fixed return: "+key)
		if notice!=null:
			notices.append(notice)
			var bounds:Vector2=measured_fit.dimensions(notice)
			expect(bounds.x>=.64 and bounds.x<=.941 and bounds.y>=.49 and bounds.y<=.831
				and not notice.double_sided and not notice.no_depth_test,
				"stacked text fills the visible strip without spilling onto the gate or lens")
	for approach:Vector2 in [Vector2(-64.3,0),Vector2(-72.5,-1.7),Vector2(-72.5,1.7),Vector2(-77.0,0)]:
		player.relocate_player(hub.to_global(Vector3(approach.x,hub.TRACK_Y+.04,approach.y)))
		await _steps(6)
		player.camera.look_at(hub.to_global(Vector3(-84.9,hub.TRACK_Y+1.65,0)))
		expect(player.is_on_floor(),"real player stands along the upper return approach")
		for notice in notices:
			var eye:Vector3=player.camera.global_position
			var within_frustum:bool=player.camera.is_position_in_frustum(notice.global_position)
			var sight:=PhysicsRayQueryParameters3D.create(eye,notice.global_position,1,[player.get_rid()])
			var hit:=player.get_world_3d().direct_space_state.intersect_ray(sight)
			expect(within_frustum and hit.is_empty(),"upper approach at %s sees %s without intervening geometry"%[approach,notice.name])
	# The departure gate is initially closed. These signs are not on its
	# moving gate or the carriage and remain valid in both positions.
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
	await _steps(120)
	var rider_at := player.global_position
	var rider_y:float=hub.to_local(rider_at).y
	expect(player.lift_passenger and rider_y>13.0 and rider_y<23.0 and hub.lift_landing(rider_at)<0,
		"actual rider is between the two dock prompt volumes")
	game._tick_lift_hint(.20)
	expect(game.lift_hint.visible and game.lift_hint.text=="Skyway elevator moving",
		"occupied Skyway carriage keeps its live HUD status between decks")
	expect(base.racetrack_lift_prompt(hub.to_global(Vector3(-82.0,rider_y,0))).is_empty(),
		"nearby non-rider at the same altitude gets no prompt")
	expect(base.racetrack_lift_prompt(hub.to_global(Vector3(-83.0,11.07,0)))=="Skyway elevator moving",
		"the dock preserves its live transit status")
	expect(not base.call_racetrack_lift(player),"live status does not enable a second call or boarding action")
	await _steps(145)
	expect(not base.racetrack_lift_in_transit() and absf(hub.to_local(player.global_position).y-25.)<.30,"actual player arrives on the upper deck")
	expect(base.is_racetrack_at(player.global_position),"upper landing counts as accessible Skyway")
	game._tick_lift_hint(.20)
	expect(game.lift_hint.visible and game.lift_hint.text.ends_with("Ride to the hub"),
		"arrival releases rider-only status and restores the boarded interaction")
	expect(base.racetrack_lift_prompt(hub.to_global(Vector3(-83.0,11.07,0)))=="Call the Skyway elevator",
		"stationary opposite dock still shows the normal call action")
	expect(player.is_on_floor() and base.call_racetrack_lift(player) and base.racetrack_lift_in_transit(),
		"grounded player boards and starts the return carriage")
	await _steps(265)
	expect(not base.racetrack_lift_in_transit() and absf(hub.to_local(player.global_position).y-11.)<.30,"return carriage carries actual player to hub")
	game.queue_free()
	await process_frame
	if bad==0:
		print("MERIDIAN SKYWAY PASS: 355 m, eight real dummies, no roof, reverse carriage with actual player")
	quit(int(bad>0))
