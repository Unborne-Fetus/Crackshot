extends SceneTree
const Rider := preload("res://scripts/player.gd")
const Radio := preload("res://scripts/field_radio.gd")
var bad := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,label: String) -> void:
	if not ok:
		bad+=1
		printerr("NITROUS FAIL: "+label)

func frames(amount: int) -> void:
	for i in amount:
		await physics_frame

func _run() -> void:
	for key: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"jump",&"sprint",&"crouch",&"dash"]:
		if not InputMap.has_action(key):
			InputMap.add_action(key)
	var ground := StaticBody3D.new()
	var fixture := CollisionShape3D.new()
	var pad := BoxShape3D.new()
	pad.size=Vector3(1800,1,2800)
	fixture.shape=pad
	ground.add_child(fixture)
	ground.position.y=-.5
	root.add_child(ground)
	var rider := Rider.new()
	root.add_child(rider)
	await frames(10)
	rider._set_motorcycle_active(true)
	Input.action_press(&"move_forward")
	await frames(280)
	check(absf(rider.motorcycle_speed()-Rider.MOTORCYCLE_SPEED)<.08,"drive still caps at exactly 160 mph without Shift")
	var flat := rider.motorcycle_speed()
	Input.action_press(&"sprint")
	await frames(2)
	check(rider.is_motorcycle_boosting() and rider.motorcycle_speed()>flat and rider.motorcycle_speed()-flat<.95,"first two boost frames accelerate rather than snap")
	await frames(80)
	check(absf(rider.motorcycle_speed()-Rider.MOTORCYCLE_NITROUS_SPEED)<.10 and rider.motorcycle_nitrous_fraction()<.70,"boost reaches 184 mph and drains its charge")
	Input.action_release(&"sprint")
	var before := rider.motorcycle_speed()
	await frames(2)
	check(not rider.is_motorcycle_boosting() and rider.motorcycle_speed()<before and before-rider.motorcycle_speed()<.40,"boost release coasts instead of snapping down")
	await frames(30)
	check(rider.motorcycle_nitrous_fraction()>.70,"released boost recharges while riding")
	Input.action_press(&"sprint")
	await frames(225)
	check(not rider.is_motorcycle_boosting() and rider.motorcycle_nitrous_fraction()<=.001,"holding an exhausted boost cannot auto-recharge")
	Input.action_release(&"move_forward")
	Input.action_release(&"sprint")
	await frames(60)
	check(rider.motorcycle_nitrous_fraction()>.11,"recharge starts when Shift is released")
	Input.action_press(&"move_back")
	Input.action_press(&"sprint")
	var start:=rider.motorcycle_nitrous_fraction()
	await frames(220)
	check(not rider.is_motorcycle_boosting() and is_equal_approx(start,rider.motorcycle_nitrous_fraction()),"braking and reverse never spend nitrous")
	check(absf(rider.motorcycle_speed()-Rider.MOTORCYCLE_REVERSE_SPEED)<.1,"reverse keeps the original speed limit")
	Input.action_release(&"move_back")
	Input.action_release(&"sprint")
	rider._set_motorcycle_active(false)
	rider._set_motorcycle_active(true)
	check(is_equal_approx(start,rider.motorcycle_nitrous_fraction()),"dismounting and remounting do not grant extra charge")
	rider.traversal_mode = &"motorcycle"
	Input.action_press(&"move_forward")
	await frames(360)
	var exit_velocity := rider.velocity
	var retained := exit_velocity*.5
	check(rider.use_traversal() and not rider.motorcycle_active and rider.velocity.is_equal_approx(retained),
		"deliberate dismount retains exactly half the arcade travel velocity")
	await frames(2)
	var planar := Vector2(rider.velocity.x,rider.velocity.z).length()
	var retained_planar := Vector2(retained.x,retained.z).length()
	check(planar>retained_planar*.8 and planar<retained_planar,
		"the first walking ticks brake smoothly from retained momentum instead of snapping to walking speed")
	Input.action_release(&"move_forward")
	rider.reset_player(Vector3.ZERO)
	check(not rider.is_motorcycle_boosting() and rider.motorcycle_nitrous_fraction()==1.0 and not rider.motorcycle_active,"new life clears boost state and restores charge")
	await _kickstart(rider)
	if bad==0:
		print("CRACKSHOT MOTORCYCLE NITROUS PASS: unchanged 160 mph base, 184 mph hold boost, smooth recovery, finite recharge and reverse safety, and 320 mph only during Kickstart playback")
	quit(int(bad>0))

func _kickstart(rider: Rider) -> void:
	# Use the real radio transport without needing the copyrighted build assets.
	var radio := Radio.new()
	root.add_child(radio)
	rider.motorcycle_radio_boost = radio.kickstart_playing
	var fixture := AudioStreamWAV.new()
	var samples := PackedByteArray()
	samples.resize(8000)
	fixture.data=samples
	fixture.mix_rate=8000
	fixture.loop_mode=AudioStreamWAV.LOOP_FORWARD
	fixture.loop_end=samples.size()
	radio.stream=fixture
	radio.tuned=true
	radio.track_index=0
	radio.play()
	check(not radio.kickstart_playing(),"other songs do not unlock speed boost")
	for index in Radio.Catalogue.TRACKS.size():
		if Radio.Catalogue.TRACKS[index][2]=="kickstartmyheart.mp3":
			radio.track_index=index
			break
	check(radio.kickstart_playing(),"active Kickstart enables the motorcycle boost")
	await frames(10)
	rider._set_motorcycle_active(true)
	Input.action_press(&"move_forward")
	await frames(310)
	check(absf(rider.motorcycle_speed()-2.0*Rider.MOTORCYCLE_SPEED)<.12,"Kickstart doubles actual forward speed to 320 mph")
	radio.toggle_station()
	var doubled := rider.motorcycle_speed()
	await frames(2)
	check(not radio.kickstart_playing() and rider.motorcycle_speed()<doubled and rider.motorcycle_speed()>doubled-2.0,
		"pausing the station removes the boost with no velocity snap")
	await frames(255)
	check(absf(rider.motorcycle_speed()-Rider.MOTORCYCLE_SPEED)<.12,"paused station returns the cap to 160 mph")
	Input.action_release(&"move_forward")
	radio.toggle_station()
	radio.set_suspended(true)
	check(not radio.kickstart_playing(),"menu suspension cancels the boost")
	radio.set_suspended(false)
	check(radio.kickstart_playing(),"resuming playback re-enables the boost")
	Input.action_press(&"move_back")
	await frames(240)
	check(absf(rider.motorcycle_speed()-Rider.MOTORCYCLE_REVERSE_SPEED)<.12,"Kickstart does not change reverse")
	Input.action_release(&"move_back")
	radio.stop_station()
	check(not radio.kickstart_playing(),"turning off the station removes the boost")
	radio.queue_free()
