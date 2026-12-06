extends SceneTree
const GAME:=preload("res://main.tscn")
const ARENA:=preload("res://scripts/arena.gd")
var missed:=0
func _initialize() -> void:
	call_deferred("_run")
func expect(ok:bool, info:String) -> void:
	if not ok:
		missed+=1
		printerr("CRACKSHOT MERIDIAN LOOK FAIL: ",info)
func rig(a:Node3D) -> Vector4:
	return Vector4(a._atmosphere.ambient_light_energy,a._atmosphere.fog_density,a._atmosphere.tonemap_exposure,a._applied_outdoor_mix)
func switch(game:Node3D,p:Vector3) -> int:
	game.player.relocate_player(p)
	game._sync_zone()
	return game.current_range
func _run() -> void:
	var game:=GAME.instantiate()
	var scratch:="user://qa_new_meridian_look_"+str(Time.get_ticks_usec())
	game.campaign_save_path=scratch+".cfg"
	game.reward_save_path=scratch+".rewards"
	root.add_child(game)
	for i in 14:
		await process_frame
	var a:Node3D=game.arena
	var base:Node3D=a.open_world.base
	var hub:Node3D=base._new_hub
	var dawn_sky=a._basin_sky
	var origin:Vector3=hub.service_anchor(&"ArrivalCheckpoint")
	expect(switch(game,origin)==ARENA.RangeId.ATRIUM and not a._atmosphere.fog_enabled,"indoor rig stays clear below the right bow canopy")
	var indoor:=rig(a)
	for row:Array in [[&"TrainingTutorial",ARENA.RangeId.TUTORIAL],[&"TrainingPlates",ARENA.RangeId.PLATES],[&"TrainingFoundry",ARENA.RangeId.ROBOTS]]:
		var at:Vector3=hub.service_anchor(row[0])
		expect(switch(game,at)==row[1] and rig(a).is_equal_approx(indoor),"same indoor profile inside "+str(row[0]))
	var bridge:Vector3=hub.to_global(Vector3(0,11.12,0))
	expect(switch(game,bridge)==ARENA.RangeId.ATRIUM and rig(a).is_equal_approx(indoor),"glazed skybridge preserves the hub profile")
	var t:=hub.to_global(Vector3(55,25.1,0))
	expect(switch(game,t)==ARENA.RangeId.RACETRACK and a._applied_outdoor_mix>.99 and a._atmosphere.sky==dawn_sky,"open raceway receives real Basin sunlight and haze")
	var road:Vector3=hub.to_global(hub.dry_ramp_foot()+Vector3(0,.10,3.0))
	switch(game,road)
	var exterior:=rig(a)
	expect(a._applied_outdoor_mix>.99,"ramp foot inherits the outdoor Basin rig")
	var h:float=lerpf(11.0,-hub.arrival_drop,(101.0-96.0)/55.0)+.10
	var ramp:Vector3=hub.to_global(Vector3(91.0,h,101.0))
	expect(switch(game,ramp)==ARENA.RangeId.EXTERIOR and a._applied_outdoor_mix>.3 and a._applied_outdoor_mix<.99,
		"actual ramp near the canopy blends without a visual jump")
	var inside:Vector3=hub.to_global(Vector3(91,11.10,92.))
	expect(switch(game,inside)==ARENA.RangeId.ATRIUM and a._applied_outdoor_mix>.05 and a._applied_outdoor_mix<.7,
		"covered half of the real threshold fades toward interior")
	switch(game,origin)
	expect(rig(a).is_equal_approx(indoor) and a._atmosphere.sky==dawn_sky,"returning indoors restores the exact interior without changing the sky")
	switch(game,road)
	expect(rig(a).is_equal_approx(exterior),"leaving again restores the exact outdoors")
	var sun:DirectionalLight3D=a._key_light
	expect(sun.directional_shadow_pancake_size>ARENA.STANDARD_SHADOW_PANCAKE,"close outdoor view retains elevated hull shadow caster")
	a.update_carrier_shadow_receiver(hub.to_global(Vector3(-800.,4.,700.)))
	expect(is_equal_approx(sun.directional_shadow_pancake_size,ARENA.STANDARD_SHADOW_PANCAKE),"distant Basin resets close-carrier shadow tuning")
	# Reproduce the glazing corner at the museum-to-arrival joint, on both
	# side walks and off the central doorway. Sample the real deck that
	# players walk along, not a room-center or a skybox-only material.
	var gallery:Node3D=hub.get_node("StarboardPanoramicMuseum")
	var covered_walk:Node3D=hub.get_node("CoveredMuseumAtriumWalk")
	expect(gallery.has_node("EntranceSideGlass") and covered_walk.has_node("GalleryWalkUpperGlazing"),
		"the reported glass entrance and sloped adjoining wing are present")
	for x:float in [71.02,80.5,111.0]:
		var before:Vector3=hub.to_global(Vector3(x,11.05,36.95))
		var after:Vector3=hub.to_global(Vector3(x,11.05,37.05))
		var foot_ray:=PhysicsRayQueryParameters3D.create(before+Vector3.UP*.20,before-Vector3.UP*.40,1,[game.player.get_rid()])
		expect(not gallery.get_world_3d().direct_space_state.intersect_ray(foot_ray).is_empty(),
			"actual side-deck walk exists at the reported boundary")
		var step_ray:=PhysicsRayQueryParameters3D.create(before+Vector3.UP*.9,after+Vector3.UP*.9,1,[game.player.get_rid()])
		expect(gallery.get_world_3d().direct_space_state.intersect_ray(step_ray).is_empty(),
			"no wall separates the two positions on the same walkable deck")
		expect(switch(game,before)==ARENA.RangeId.WORLD,"edge still classifies as open-world outside the authored rooms")
		var nearby:=rig(a)
		var key_before:float=a._key_light.light_energy
		var color_before:Color=a._key_light.light_color
		var glass_before:int=hub._colors["glass"].transparency
		var reflection_before:int=a._atmosphere.reflected_light_source
		expect(switch(game,after)==ARENA.RangeId.ATRIUM,"step still enters the original Atrium trigger zone")
		var key_jump:=absf(key_before-a._key_light.light_energy)
		var color_after:Color=a._key_light.light_color
		var color_jump:=Vector3(color_before.r-color_after.r,color_before.g-color_after.g,color_before.b-color_after.b).length()
		print("MERIDIAN GLASS THRESHOLD x=%.2f: outdoor %.5f -> %.5f; key jump %.5f"%[x,nearby.w,a._applied_outdoor_mix,key_jump])
		expect(absf(nearby.w-a._applied_outdoor_mix)<.035
			and key_jump<.035 and color_jump<.035
			and absf(nearby.x-a._atmosphere.ambient_light_energy)<.025
			and absf(nearby.y-a._atmosphere.fog_density)<.001
			and glass_before==hub._colors["glass"].transparency
			and reflection_before==a._atmosphere.reflected_light_source,
			"the 10cm step along the same glass does not flip global illumination or glazing")
		expect(switch(game,before)==ARENA.RangeId.WORLD and rig(a).is_equal_approx(nearby),
			"leaving the threshold reverses the same spatial light without history")
	var open_side:Vector3=hub.to_global(Vector3(66.6,11.05,29.0))
	expect(switch(game,open_side)==ARENA.RangeId.WORLD and rig(a).is_equal_approx(exterior)
		and a._atmosphere.reflected_light_source==Environment.REFLECTION_SOURCE_SKY,
		"open-air side walk away from the glazing keeps true Basin illumination")
	var near_side:Vector3=hub.to_global(Vector3(69.,11.05,29.0))
	expect(switch(game,near_side)==ARENA.RangeId.WORLD and a._applied_outdoor_mix>.25 and a._applied_outdoor_mix<.9,
		"side-walk light feathers spatially toward the museum")
	for roof_feet:Vector3 in [Vector3(91.,17.90,67.0),Vector3(91.,22.69,0.0)]:
		expect(switch(game,hub.to_global(roof_feet))==ARENA.RangeId.WORLD and rig(a).is_equal_approx(exterior),
			"walking atop the bow or museum roof still gets the full open-air rig")
	var gallery_center:Vector3=hub.to_global(Vector3(91.,11.05,30.0))
	expect(switch(game,gallery_center)==ARENA.RangeId.ATRIUM and rig(a).is_equal_approx(indoor),
		"the interior museum still has the original clear lighting")
	var arrival := hub.get_node("StarboardArrival") as Node3D
	var glass_count := 0
	for pane in arrival.get_children():
		if not pane is StaticBody3D or not String(pane.name).begins_with("HubGlazedWingBody"):
			continue
		glass_count+=1
		for along: float in [-4.,0.,4.]:
			var ray:=PhysicsRayQueryParameters3D.create(pane.to_global(Vector3(-.7,-.5,along)),
				pane.to_global(Vector3(.7,-.5,along)),1,[game.player.get_rid()])
			var hit := arrival.get_world_3d().direct_space_state.intersect_ray(ray)
			expect(hit.get("collider")==pane,"the matching panoramic pane blocks torso-height passage")
	expect(glass_count==2,"both arrival glazing spans exist and were physically tested")
	game.queue_free()
	await process_frame
	if missed==0:
		print("CRACKSHOT MERIDIAN LOOK PASS: continuous portal light, exposed raceway, three port rooms, ambient recovery and distinct Basin shadow")
	quit(int(missed>0))
