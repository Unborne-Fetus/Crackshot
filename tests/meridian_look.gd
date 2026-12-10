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
	var roof: ShaderMaterial=hub.get_node("SkybridgeBelowTrack/BridgeRoof").material_override
	expect(bool(roof.get_shader_parameter(&"station_bridge_matte")),"bridge roof uses dedicated low-reflection charcoal finish")
	for name_: String in ["PortBridgeNeckRoof","MuseumBridgeNeckRoof"]:
		expect(hub.get_node("SkybridgeBelowTrack/"+name_).material_override==roof,"bridge roof transitions share one matte material")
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
	expect(switch(game,ramp)==ARENA.RangeId.EXTERIOR and absf(a._applied_outdoor_mix-smoothstep(96.0,151.0,101.0))<.002,
		"actual ramp near the canopy blends without a visual jump")
	for x:float in [86.5,91.0,95.5]:
		var low:float=lerpf(11.0,-hub.arrival_drop,(101.0-96.0)/55.0)
		var previous:float=a.surface_portal_light_mix(hub.to_global(Vector3(x,low+5.0,101.0)),ARENA.RangeId.EXTERIOR)
		for i:int in range(51,90):
			var mix:float=a.surface_portal_light_mix(hub.to_global(Vector3(x,low+float(i)*.1,101.0)),ARENA.RangeId.WORLD)
			expect(mix>=previous-.001 and mix-previous<.05,"airborne ramp blend stays continuous at 10 cm increments")
			previous=mix
		expect(previous>.99,"airborne ramp blend reaches outdoor light smoothly")
	# Two 553 marked paths: backing down and returning up the center
	# around z=112 switched the entire reflection rig. Sideways motion
	# through the old 8.3 m limit jumped directly to outdoor light.
	for z: float in [111.7,111.9,112.0,112.1,112.3,111.8]:
		var local_y:=lerpf(11.0,-float(hub.arrival_drop),(z-96.)/55.)+.12
		switch(game,hub.to_global(Vector3(91.89,local_y,z)))
		expect(a._atmosphere.reflected_light_source==Environment.REFLECTION_SOURCE_DISABLED,
			"walking or reversing across the marked ramp blend never flips sky reflections")
	# The v142, v167 and v173 reports repeatedly crossed the old north
	# ramp threshold. That ramp has been rebuilt; replay its lane-relative
	# offsets on the current ramp instead of using retired world positions.
	for lane:float in [-.86,-.55,0.0,.40,.68]:
		for clearance:float in [.05,1.65]:
			var previous_mix:float=-1.0
			var previous_energy:float=-1.0
			for i:int in range(225):
				var z:float=95.0+float(i)*.25
				var grade:float=lerpf(11.0,-float(hub.arrival_drop),clampf((z-96.0)/55.0,0.0,1.0))
				var point:Vector3=hub.to_global(Vector3(91.0+lane*5.5,grade+clearance,z))
				switch(game,point)
				var mix:float=a._applied_outdoor_mix
				var energy:float=a._key_light.light_energy
				expect(a._atmosphere.reflected_light_source==Environment.REFLECTION_SOURCE_DISABLED,"legacy ramp color reports: reflection stays stable across the new ramp")
				if previous_mix>=0.0:
					expect(mix>=previous_mix-.002 and absf(mix-previous_mix)<.025 and absf(energy-previous_energy)<.035,
						"legacy ramp color reports: no abrupt illumination jump at "+str(point))
				previous_mix=mix
				previous_energy=energy
			expect(previous_mix>.99,"new ramp reaches the outdoor endpoint")
	var side_before := hub.to_global(Vector3(91.0-8.29,8.55,101.4))
	var side_after := hub.to_global(Vector3(91.0-8.31,8.55,101.4))
	switch(game,side_before)
	var side_mix: float = a._applied_outdoor_mix
	switch(game,side_after)
	expect(side_mix>.2 and side_mix<.8 and absf(a._applied_outdoor_mix-side_mix)<.02,
		"moving across the old ramp side cutoff blends continuously")
	for point: Vector3 in [Vector3(89.15,14.8,98.38),Vector3(84.23,12.8,100.80),
			Vector3(83.83,-18.55,147.14),Vector3(86.36,-21.08,151.81),Vector3(91.04,-21.39,151.20)]:
		switch(game,hub.to_global(point))
		expect(hub._colors["glass"].transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,
			"glass stays stable for the camera on the marked ramp jump or landing: "+str(point))
	var far_front: Vector3 = hub.to_global(Vector3(91.0,-hub.arrival_drop,230.0))
	switch(game,far_front)
	expect(a._atmosphere.reflected_light_source==Environment.REFLECTION_SOURCE_SKY
		and hub._colors["glass"].transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,
		"Basin sky reflections return independently of clear ship windows")
	var inside:Vector3=hub.to_global(Vector3(91,11.10,92.))
	expect(switch(game,inside)==ARENA.RangeId.ATRIUM and rig(a).is_equal_approx(indoor),
		"whole bow deck stays dark up to the actual ramp join")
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
	expect(not gallery.has_node("EntranceSideGlass") and covered_walk.has_node("OutboardDiagonalReturn") and covered_walk.has_node("InboardDiagonalReturn"),
		"open interior has both exterior diagonal glazing wings")
	for x:float in [71.02,80.5,111.0]:
		var before:Vector3=hub.to_global(Vector3(x,11.05,36.95))
		var after:Vector3=hub.to_global(Vector3(x,11.05,37.05))
		var foot_ray:=PhysicsRayQueryParameters3D.create(before+Vector3.UP*.20,before-Vector3.UP*.40,1,[game.player.get_rid()])
		expect(not gallery.get_world_3d().direct_space_state.intersect_ray(foot_ray).is_empty(),
			"actual side-deck walk exists at the reported boundary")
		var step_ray:=PhysicsRayQueryParameters3D.create(before+Vector3.UP*.9,after+Vector3.UP*.9,1,[game.player.get_rid()])
		expect(gallery.get_world_3d().direct_space_state.intersect_ray(step_ray).is_empty(),
			"no wall separates the two positions on the same walkable deck")
		expect(switch(game,before)==ARENA.RangeId.ATRIUM and game.score_label.text.begins_with("PROVIDENCE 3 ATRIUM"),
			"looking along the glass always displays Atrium on this same deck")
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
		expect(switch(game,before)==ARENA.RangeId.ATRIUM and rig(a).is_equal_approx(nearby),
			"turning back across the old threshold keeps the Atrium rig")
	for local:Vector3 in [Vector3(66.6,11.05,29.0),Vector3(69.,11.05,29.0),
			Vector3(113.,11.05,-38.0),Vector3(90.,11.05,-104.0),Vector3(-91.,11.05,-104.0)]:
		var at:Vector3=hub.to_global(local)
		expect(switch(game,at)==ARENA.RangeId.ATRIUM and game.score_label.text.begins_with("PROVIDENCE 3 ATRIUM")
			and rig(a).is_equal_approx(indoor) and a._atmosphere.reflected_light_source==Environment.REFLECTION_SOURCE_DISABLED,
			"former outdoor-looking deck section uses dark Meridian Atrium treatment: "+str(local))
		expect(switch(game,at+Vector3.UP*1.65)==ARENA.RangeId.ATRIUM and rig(a).is_equal_approx(indoor),
			"ordinary jumping on the same deck does not flip the rig")
	# Report 465: port roof departure crosses an Atrium zone sliver,
	# then lands on ExternalRaceTrussBody3. Sample the actual recorded
	# local trajectory, including interpolation between telemetry points.
	var descent:Array[Vector3]=[Vector3(-67.80,18.77,17.92),Vector3(-66.16,18.66,17.82),Vector3(-64.50,17.63,17.73),Vector3(-63.55,16.12,17.67),Vector3(-62.37,16.52,17.61)]
	for i in range(descent.size()-1):
		for step in range(11):
			var at:Vector3=hub.to_global(descent[i].lerp(descent[i+1],float(step)/10.0))
			switch(game,at)
			expect(a._applied_outdoor_mix>.98 and a._atmosphere.reflected_light_source==Environment.REFLECTION_SOURCE_SKY,"exposed port truss descent retains the daylight rig: "+str(hub.to_local(at)))
	# Original marked starboard truss point, and both directions across
	# the exact two metres where the current lighting rig snaps.
	var starboard_mark := Vector3(24.39,124.93,-5211.90)
	var change := 0.0
	var key_change := 0.0
	for lane: float in [-.45,0.0,.45]:
		for level: float in [-.30,0.0,.42]:
			for direction: float in [-1.0,1.0]:
				var prev := -1.0
				var previous_key := -1.0
				var reflection_consistent := true
				for step in range(26):
					switch(game,starboard_mark+Vector3(1.25+(step-12.5)*.10*direction,level,lane))
					var mix:float=a._applied_outdoor_mix
					var energy:float=a._key_light.light_energy
					reflection_consistent = reflection_consistent and a._atmosphere.reflected_light_source==Environment.REFLECTION_SOURCE_DISABLED
					if prev>=0.0:
						change=maxf(change,absf(mix-prev))
						key_change=maxf(key_change,absf(energy-previous_key))
					prev=mix
					previous_key=energy
				expect(reflection_consistent,"marked starboard truss does not switch reflection source")
	print("MERIDIAN STARBOARD TRUSS LIGHT: largest 10 cm mix jump %.4f, key jump %.4f"%[change,key_change])
	expect(change<.065 and key_change<.07,"starboard truss ambient and key lighting follow a smooth gradient")
	switch(game,hub.to_global(Vector3(73.0,13.98,17.21)))
	expect(rig(a).is_equal_approx(indoor),"starboard museum still reaches the same indoor profile")
	switch(game,hub.to_global(Vector3(54.0,14.0,17.21)))
	expect(rig(a).is_equal_approx(exterior) and a._atmosphere.reflected_light_source==Environment.REFLECTION_SOURCE_SKY,
		"open air beyond the starboard truss retains the sky profile")
	switch(game,hub.to_global(Vector3(-78.0,11.05,18.0)))
	expect(rig(a).is_equal_approx(indoor),"port deck beneath the roof remains indoors")
	_check_keel_perimeters(game,hub,indoor)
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
			var collider:Node=hit.get("collider")
			if is_zero_approx(along):
				expect(is_instance_valid(collider) and String(collider.name).begins_with("BowWindowMullionBody"),"solid center mullion blocks torso-height passage")
				# Exclude only the intervening mullion to verify the glass behind it.
				if collider is StaticBody3D:
					ray.exclude=[game.player.get_rid(),collider.get_rid()]
					hit=arrival.get_world_3d().direct_space_state.intersect_ray(ray)
			expect(hit.get("collider")==pane,"the matching panoramic pane blocks torso-height passage at "+str(along))
	expect(glass_count==2,"both arrival glazing spans exist and were physically tested")
	# Verify the actual outdoor endpoint at noon and midnight, plus
	# intermediate lift illumination and the nonblack indoor endpoint.
	a.sky_cycle_enabled=true
	a._basin_overcast_target=0.0
	a._basin_clock=fposmod(.5-a.BASIN_INITIAL_PHASE,1.0)*a.BASIN_DAY_SECONDS
	a._sync_basin_sky()
	switch(game,road)
	var day_ambient:float=a._atmosphere.ambient_light_energy
	var day_key:float=a._key_light.light_energy
	a._basin_clock=fposmod(-a.BASIN_INITIAL_PHASE,1.0)*a.BASIN_DAY_SECONDS
	a._sync_basin_sky()
	var night_ambient:float=a._atmosphere.ambient_light_energy
	var night_key:float=a._key_light.light_energy
	print("MERIDIAN NIGHT CONTRAST ",day_ambient," -> ",night_ambient," key ",day_key," -> ",night_key)
	expect(night_ambient>0.15 and night_ambient<day_ambient*.60 and night_key>0.08 and night_key<day_key*.25,"midnight outdoor lighting is pronounced but not black")
	var previous_energy:float=-1.0
	for i in 21:
		a._apply_basin_illumination(float(i)/20.0)
		var energy:float=a._atmosphere.ambient_light_energy
		expect(energy>.15 and (previous_energy<0.0 or absf(energy-previous_energy)<.025),"midnight portal blend remains continuous and readable")
		previous_energy=energy
	game.queue_free()
	await process_frame
	if missed==0:
		print("CRACKSHOT MERIDIAN LOOK PASS: continuous portal light, exposed raceway, three port rooms, ambient recovery and distinct Basin shadow")
	quit(int(missed>0))

func _check_keel_perimeters(game:Node3D,hub:Node3D,indoor:Vector4) -> void:
	var outline:=[Vector2(66,-101),Vector2(83,-110),Vector2(110,-101),Vector2(116,-87),
		Vector2(116,78),Vector2(104,96),Vector2(78,96),Vector2(66,78)]
	var matched:=0
	var continuity_misses:=0
	for side:float in [-1.0,1.0]:
		for i in outline.size():
			for phase:float in [.21,.5,.79]:
				var sample:Vector2=outline[i].lerp(outline[(i+1)%outline.size()],phase).lerp(Vector2(91,0),.045)
				var at:Vector3=hub.to_global(Vector3(sample.x*side,11.05,sample.y))
				var ray:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.22,at-Vector3.UP*.30,1,[game.player.get_rid()])
				var deck:Dictionary=hub.get_world_3d().direct_space_state.intersect_ray(ray)
				if deck.is_empty() or not str(deck["collider"].name).begins_with("FlightDeckBody"):
					continue
				matched+=1
				var zone:=switch(game,at)
				var is_training:=zone in [ARENA.RangeId.TUTORIAL,ARENA.RangeId.PLATES,ARENA.RangeId.ROBOTS]
				if (not rig(game.arena).is_equal_approx(indoor)
					or not (is_training or (zone==ARENA.RangeId.ATRIUM
						and game.score_label.text.begins_with("PROVIDENCE 3 ATRIUM")))):
					continuity_misses+=1
					printerr("MERIDIAN DECK MIX: unsupported lighting/HUD ",hub.to_local(at)," mix=",game.arena._applied_outdoor_mix)
	expect(matched>=40,"at least 40 perimeter samples bear on the actual twin FlightDeck collision")
	expect(continuity_misses==0,"every physically sampled deck edge stays Atrium unless it is a named indoor training bay")
	print("MERIDIAN DECK LIGHT: %d actual flight-deck samples, %d continuity misses"%[matched,continuity_misses])
