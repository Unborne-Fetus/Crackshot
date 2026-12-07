extends SceneTree
const Hub:=preload("res://scenes/meridian_twin_keels.tscn")
const Radio:=preload("res://scripts/field_radio.gd")
const Catalog:=preload("res://scripts/field_radio_catalog.gd")
var failures:=0
func _initialize() -> void:
	call_deferred("_run")
func check(ok:bool,description:String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT MERIDIAN KICKSTART FAIL: ",description)

func _run() -> void:
	var hub:=Hub.instantiate()
	root.add_child(hub)
	await process_frame
	var radio:=Radio.new()
	root.add_child(radio)
	for i in Catalog.TRACKS.size():
		if Catalog.TRACKS[i][2]=="kickstartmyheart.mp3":
			radio.track_index=i
	radio.tuned=true
	radio.manually_paused=false
	radio._suspended=false
	radio.stream_paused=false
	var fixture:=AudioStreamWAV.new()
	fixture.data.resize(44100)
	radio.stream=fixture
	radio.play()
	check(radio.kickstart_playing() and radio.kickstart_show_requested() and not radio.rainbow_requested(),"only the Kickstart track activates the chopper, without changing its bike boost")
	radio.stream_paused=true
	check(not radio.kickstart_playing() and radio.kickstart_show_requested(),"game suspension freezes show but not the distinction between audible boost and selection")
	radio.manually_paused=true
	check(not radio.kickstart_show_requested(),"manual pause releases the show")
	var prepared_ids:=PackedInt64Array()
	var prepared_count:int=hub._rainbow_lenses.size()
	check(prepared_count>0 and prepared_count==hub._rainbow_lens_materials.size(),"light inventory prepared before playback")
	for i in prepared_count:
		var fixture_mesh:MeshInstance3D=hub._rainbow_lenses[i]
		var prepared:StandardMaterial3D=hub._rainbow_lens_materials[i]
		prepared_ids.append(prepared.get_instance_id())
		check(fixture_mesh.material_override==hub._colors["light"],"preparation preserves ordinary lighting")
	var below:=INF
	hub.set_underside_rainbow(false,.1,false)
	check(is_zero_approx(hub._party_hatch_open) and hub._track_dome.visible,"ordinary tracks leave the dome closed")
	var first_start:=Time.get_ticks_usec()
	hub.set_underside_rainbow(false,.1,true)
	print("PARTY FIRST ACTIVATION CPU us: ",Time.get_ticks_usec()-first_start,"; cached fixtures=",prepared_count)
	for i in prepared_count:
		var fixture_mesh:MeshInstance3D=hub._rainbow_lenses[i]
		check(fixture_mesh.material_override.get_instance_id()==prepared_ids[i],"first show uses prepared fixture material")
	check(absf(hub._party_hatch_open-.1/2.4)<.0001 and hub._track_dome.visible and is_zero_approx(hub._party_ball_rise),"Kickstart opens the dome over 2.4 seconds before raising panels")
	for i in 10:
		hub.set_underside_rainbow(false,.1,true)
	check(hub._party_hatch_open<.5 and is_zero_approx(hub._party_ball_rise),"after 1.1 seconds the dome remains less than half open and the payload stays parked")
	for i in 130:
		hub.set_underside_rainbow(false,.1,true)
		var prop:Node3D=hub._kickstart_chopper
		if prop!=null and hub._party_ball_unfold>0.0:
			for part:MeshInstance3D in prop.panels:
				var a:=part.global_transform*part.get_aabb()
				below=minf(below,a.position.y-hub.TRACK_Y)
		check(not hub._party_ball.visible,"YMCA globe never renders on top of the chopper")
	var prop:Node3D=hub._kickstart_chopper
	if prop==null:
		check(false,"chopper failed to spawn")
		quit(1)
		return
	print("Kickstart packed radius ",prop.packed_radius,"m; stored height ",prop.packed_top-prop.packed_bottom,"m; unfolding clearance ",below,"m")
	check(prop.panels.size()==32 and prop.visible and prop.show_locked,"all 32 physical panels deploy from the show pedestal")
	check(not hub._track_dome.visible and hub._track_dome_body.collision_layer==0,"Kickstart fully opens dome while the chopper is raised")
	check(hub._last_hatch_pose==1.0,"stationary open hatch pose has been cached")
	for lamp in hub._party_reflections:
		check(not lamp.visible and lamp.light_energy==0.0,"hidden globe reflection fixtures remain inactive during the chopper show")
	check(prop.packed_radius<hub.PARTY_HATCH_RADIUS-.3 and prop.packed_top-prop.packed_bottom<5.65,"original hatch and well still fit all packed panels")
	check(below>32.0,"moving panels all clear the roof envelope")
	check(hub._party_pole_sleeves.size()==20 and hub._party_pedestal_solid.collision_layer==1,"existing 20-stage pedestal remains visible and solid when deployed")
	var tip:MeshInstance3D=hub._party_pole_sleeves.back()
	check(tip.visible and absf(tip.position.y+tip.scale.y*.5+prop.MOUNT_EXTENSION_METERS-prop.position.y)<.01,"enlarged chopper attaches to the original stationary collar through the extension")
	check(prop.mount.visible and prop.mount.position.y*prop.model_scale<0.0 and absf(prop.mount.mesh.height*prop.model_scale-prop.MOUNT_EXTENSION_METERS-1.0)<.01,"solid mount overlaps both the mast and cradle")
	var source_bounds:=AABB()
	for i in prop.panels.size():
		var part:MeshInstance3D=prop.panels[i]
		var a: AABB=prop.rest[i]*part.get_aabb()
		source_bounds=a if i==0 else source_bounds.merge(a)
	check(absf(source_bounds.size.x*prop.model_scale-640.0)<.02,"deployed length is 640m end to end")
	check(hub._kickstart_red and hub._party_spots[0].light_color.is_equal_approx(Color("#ff2424")),"Kickstart selects red instead of rainbow spotlights")
	var wheel_phase:float=prop.wheel_roll
	var wheel_a:Transform3D=prop.panels[1].transform
	var wheel_b:Transform3D=prop.panels[6].transform
	var steady:Transform3D=tip.transform
	var jitter:Transform3D=prop.model.transform
	var heading:float=prop.display_yaw
	var mount_before:Transform3D=prop.mount.transform
	var plume:Vector3=prop.smoke_centers[0]
	hub.set_underside_rainbow(false,.073,true)
	check(not prop.panels[1].transform.is_equal_approx(wheel_a) and not prop.panels[6].transform.is_equal_approx(wheel_b),"both wheels rotate about their own axles")
	check(fposmod(wheel_phase-prop.wheel_roll,TAU)<PI and not is_equal_approx(wheel_phase,prop.wheel_roll),"wheel roll follows forward-facing +X orientation")
	check(not prop.model.transform.is_equal_approx(jitter) and tip.transform.is_equal_approx(steady) and prop.mount.transform.is_equal_approx(mount_before),"the assembled chopper turns and rocks on a stationary pedestal")
	check(absf(wrapf(prop.display_yaw-heading,-PI,PI)-.073*prop.DISPLAY_TURN_RATE)<.0001,"whole display rotates continuously at the authored rate")
	check((prop.model.transform*prop.CRADLE).length()<.0001,"vibration preserves exact stationary cradle contact")
	check(prop.panels[0].extra_cull_margin>=50000.0 and float(prop.looks[0].get_shader_parameter(&"proxy_extent"))>640.0,"enlarged far proxy uses the actual model envelope")
	check(prop.smoke.visible and not prop.smoke_centers[0].is_equal_approx(plume),"exhaust advects in a real batch from the pipes")
	prop.set_party_view_distance(1760.0)
	var exhaust_material:=prop.smoke.multimesh.mesh.material as ShaderMaterial
	check(prop.smoke.extra_cull_margin==prop.SHOW_CULL_MARGIN and exhaust_material.get_shader_parameter(&"view_far")==1760.0,"exhaust has the shared distant visibility budget")
	check(exhaust_material.get_shader_parameter(&"anchor_world")==prop.looks[0].get_shader_parameter(&"anchor_world") and exhaust_material.get_shader_parameter(&"proxy_extent")==prop.looks[0].get_shader_parameter(&"proxy_extent"),"exhaust and body share one projection anchor and extent")
	var hot:=0
	var cool:=0
	for i in prop.smoke.multimesh.instance_count:
		var data:Color=prop.smoke_payloads[i]
		hot+=int(data.b>.5)
		cool+=int(data.b<.01)
	check(hot>0 and cool>0,"same exhaust batch carries hot nozzle cores and cooling smoke")
	for i in 2:
		var young:=INF
		for x in prop.PER_PIPE:
			var puff:Vector3=prop.smoke_centers[i*prop.PER_PIPE+x]
			young=minf(young,puff.distance_to(prop.PIPES[i]))
		check(young<.22,"fresh exhaust originates at the corresponding real pipe mouth")
	var low:=INF
	var high:=0.0
	for i in 30:
		hub.set_underside_rainbow(false,.05,true)
		low=minf(low,hub._party_spots[0].light_energy)
		high=maxf(high,hub._party_spots[0].light_energy)
	check(high-low>.5 and low>=8.5 and high<=10.01,"gentle heartbeat varies light energy without blackouts")
	var held:Transform3D=prop.panels[1].transform
	var held_display:Transform3D=prop.model.transform
	hub.set_underside_rainbow(false,0.0,true)
	check(prop.model.transform.is_equal_approx(held_display),"pause freezes the whole display rotation")
	check(prop.panels[1].transform.is_equal_approx(held),"zero-delta game/menu pause freezes wheel presentation")
	for i in 86:
		hub.set_underside_rainbow(true,.1,false)
		if i==0:
			check(hub._kickstart_red_mix>0.0 and hub._kickstart_red_mix<1.0,"direct show switch blends palette rather than snapping")
		check(not (prop.visible and hub._party_ball.visible),"song switch retracts the old prop before opening the other")
		check(not hub._track_dome.visible,"roof remains open during direct show swap")
	for i in 130:
		hub.set_underside_rainbow(true,.1,false)
	check(not prop.visible and not prop.smoke.visible and hub._party_ball.visible and hub._party_ball_unfold>=1.0,"YMCA still raises the original globe after the chopper stows")
	check(is_zero_approx(prop.display_yaw) and prop.model.basis.is_equal_approx(Basis.IDENTITY),"stowed chopper returns to the hatch orientation")
	check(hub._authored_lamp_phases.size()==hub._authored_lamps.size() and hub._authored_lamp_energies.size()==hub._authored_lamps.size(),"all authored stationary lamps have cached phase and baseline")
	for i in hub._authored_lamps.size():
		var lamp:OmniLight3D=hub._authored_lamps[i]
		var local:Vector3=hub.to_local(lamp.global_position)
		check(absf(hub._authored_lamp_phases[i]-atan2(local.z,local.x)/TAU)<.0001,"cached lamp phase agrees with actual placement")
	var lens:StandardMaterial3D=hub._rainbow_lens_materials[0]
	var held_color:=lens.albedo_color
	var held_beam:Transform3D=hub._party_beams[0].transform
	hub.set_underside_rainbow(true,0.0,false)
	check(lens.albedo_color.is_equal_approx(held_color) and hub._party_beams[0].transform.is_equal_approx(held_beam),"paused show preserves palette and beam pose")
	# Every authored beam must preserve its orientation across the common
	# clock period, including the secondary sweep frequencies.
	var saved_sweep:float=hub._party_sweep
	for i in hub._party_beams.size():
		hub._party_sweep=hub.PARTY_SWEEP_PERIOD-.001
		hub._update_party_beam_pose(i)
		var before_wrap:Basis=hub._party_beams[i].basis
		hub._party_sweep=.001
		hub._update_party_beam_pose(i)
		check(before_wrap.y.distance_to(hub._party_beams[i].basis.y)<.005,"searchlight optical axis remains continuous across the sweep clock wrap")
	hub._party_sweep=hub.PARTY_SWEEP_PERIOD-.001
	hub.set_underside_rainbow(true,.002,false)
	check(absf(hub._party_sweep-.001)<.000001,"live show wraps at the common harmonic period")
	hub._party_sweep=saved_sweep
	hub.set_underside_rainbow(true,0.0,false)
	# Actual scene lights are not submitted beyond the camera's world clip.
	# The separate optical meshes keep their animation and visibility.
	hub.set_party_view_distance(1760.0)
	hub.set_party_observer_distance(100.0)
	hub.set_underside_rainbow(true,.1,false)
	for spot in hub._party_spots:
		check(spot.visible and spot.light_energy>0.0,"nearby party pool remains illuminated")
	for spot in hub._party_reflections:
		check(spot.visible and spot.light_energy>0.0,"nearby globe reflection remains illuminated")
	for accent in hub._party_far_trim:
		check(not accent.visible,"invisible near-range optical trim skips submission")
	hub.set_party_observer_distance(8046.72)
	hub.set_underside_rainbow(true,.1,false)
	for spot in hub._party_spots+hub._party_reflections:
		check(not spot.visible and is_zero_approx(spot.light_energy),"remote view omits local-only dynamic lights")
	check(hub._party_ball.visible and hub._party_beams[0].visible and hub._party_far_trim[0].visible,"remote view retains globe, beams and emissive hull proxy")
	var held_trim: Array[Color]=[]
	for accent:MeshInstance3D in hub._party_far_trim:
		held_trim.append(accent.material_override.get_shader_parameter(&"tint"))
	var held_phase:float=hub._rainbow_phase
	hub.set_underside_rainbow(true,0.0,false)
	check(is_equal_approx(hub._rainbow_phase,held_phase),"paused remote view holds the palette clock")
	for i in hub._party_far_trim.size():
		var actual:Color=hub._party_far_trim[i].material_override.get_shader_parameter(&"tint")
		check(actual.is_equal_approx(held_trim[i]) and actual.is_equal_approx(hub._party_tint(held_phase+float(i)*.16,.86)),"distant trim samples the current palette without a one-frame pause jump")
	hub.set_party_observer_distance(100.0)
	hub.set_underside_rainbow(true,.1,false)
	check(hub._party_spots[0].visible and hub._party_reflections[0].visible and not hub._party_far_trim[0].visible,"return restores near lighting without changing show state")
	# CPU submission timing only: the headless renderer cannot measure
	# actual GPU frame time. No machine-dependent timing pass threshold.
	var settled_y:float=hub._party_ball.position.y
	var settled_base:Transform3D=hub._party_pedestal_base.transform
	var samples:=PackedInt64Array()
	for i in 120:
		var start:=Time.get_ticks_usec()
		hub.set_underside_rainbow(true,1.0/60.0,false)
		samples.append(Time.get_ticks_usec()-start)
		check(is_equal_approx(hub._party_ball.position.y,settled_y) and hub._party_pedestal_base.transform.is_equal_approx(settled_base),"settled show keeps its center and foundation fixed")
	samples.sort()
	var total:=0
	for elapsed in samples:
		total+=elapsed
	print("YMCA CPU TICK: 120 samples; mean_us=",float(total)/samples.size(),"; median_us=",samples[60],"; p95_us=",samples[113])
	# Shutdown restores ordinary materials and retains resources for restart.
	for i in 20:
		hub.set_underside_rainbow(false,.1,false)
	check(not hub._rainbow_active and hub._rainbow_lenses.size()==prepared_count,"shutdown retains prepared inventory")
	for i in prepared_count:
		var fixture_mesh:MeshInstance3D=hub._rainbow_lenses[i]
		check(fixture_mesh.material_override==hub._colors["light"],"shutdown restores ordinary finish")
	hub.set_underside_rainbow(true,.1,false)
	for i in prepared_count:
		var fixture_mesh:MeshInstance3D=hub._rainbow_lenses[i]
		check(fixture_mesh.material_override.get_instance_id()==prepared_ids[i],"restart reuses identical resource")
	hub.queue_free()
	radio.queue_free()
	await process_frame
	if failures==0:
		print("CRACKSHOT MERIDIAN KICKSTART PASS: 32 panels, 640m, twin exhaust, spinning wheels, steady pedestal and mutually exclusive radio shows")
	quit(int(failures>0))
