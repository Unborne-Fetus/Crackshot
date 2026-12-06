extends SceneTree
## Synthetic positions through the existing abstract event, never actual firing.
const World := preload("res://scripts/open_world.gd")
const Source := preload("res://scripts/arsenal.gd")
const Wake := preload("res://scripts/basin_disturbance.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool,label: String) -> void:
	if not ok:
		failures+=1
		printerr("WATER COSMETIC CONTACT FAIL: ",label)

func _live_effects(wake: Wake) -> int:
	var occupied := 0
	for i in Wake.COUNT:
		var item: Vector4 = wake._events[i]
		occupied+=int(wake._effect_slots[i]!=0 and item.w>0. and wake._clock-item.z<Wake.LIFETIME)
	return occupied

func _run() -> void:
	for platform: int in [0,1]:
		var world := World.new()
		world.expansion_mode=platform
		root.add_child(world)
		var source := Source.new()
		source.grenade_detonated.connect(world.emit_water_effect_ripple)
		var at: Vector3 = world._world(Vector2(1180,374),World.WATER_LEVEL)
		var dry: Vector3 = world._world(Vector2(1180,250),World.WATER_LEVEL)
		var wake: Wake = world._water_disturbance
		_check(world.water_disturbance_contact_at(at),"actual wet water-plane fixture")
		_check(not world.water_disturbance_contact_at(dry),"actual dry-terrain control")
		for reject: Vector3 in [dry,at+Vector3.UP*1.5,at-Vector3.UP*2.,Vector3.INF]:
			source.grenade_detonated.emit(reject)
		_check(_live_effects(wake)==0 and wake._until<0.,"dry, overhead, deep and invalid events never change shared shader state")

		# Set up actual player-contact ring, then send the abstract effect.
		world.update_water_disturbance(.016,at+Vector3(-.18,.25,0),false,true)
		world.update_water_disturbance(.016,at-Vector3.UP*.10,false,true)
		var player_ring: Vector4 = wake._events[0]
		var next_wake: float = wake._next_emit
		var position: Vector2 = wake._last_emit_at
		_check(wake._cursor==1 and player_ring.w>.6 and wake._wet,"original player entrance emitted its original contact ring")
		source.grenade_detonated.emit(at)
		_check(_live_effects(wake)==1 and wake._events[0]==player_ring and
			wake._cursor==1 and wake._next_emit==next_wake and wake._last_emit_at==position and wake._wet,
			"effect is independent of wake position/cooldown and never replaces a live player ring")
		var on_surface := false
		for event: Vector4 in wake._events:
			on_surface = on_surface or (Vector2(event.x,event.y).is_equal_approx(Vector2(at.x,at.z)) and is_equal_approx(event.w,Wake.EFFECT_STRENGTH))
		_check(on_surface and world._water_mat.get_shader_parameter(&"disturbance_events")==wake._events and
			wake._offshore.get_shader_parameter(&"disturbance_events")==wake._events,
			"fixed gentle effect reaches shared local and offshore render uniforms")
		source.grenade_detonated.emit(at)
		_check(_live_effects(wake)==1,"two same-frame effects do not flood the ring")
		world.update_water_disturbance(.45,at-Vector3.UP*.10,false,true)
		source.grenade_detonated.emit(at-Vector3.UP*.18)
		_check(_live_effects(wake)==2,"near-surface wet events share two slots")
		world.update_water_disturbance(.45,at-Vector3.UP*.10,false,true)
		source.grenade_detonated.emit(at)
		_check(_live_effects(wake)==2 and wake._events.size()==6 and wake._events[0]==player_ring,
			"third live effect stays bounded, movement ring and original shared shader budget survive")
		world.update_water_disturbance(.05,at+Vector3(1.6,-.10,0),true,true)
		_check(wake._cursor==2 and wake._events[1].w>1.2,"bike still appends its unchanged stronger wake on schedule")
		world.update_water_disturbance(2.0,at,false,false)
		_check(_live_effects(wake)==0 and wake._until<0. and
			world._water_mat.get_shader_parameter(&"disturbance_clock")>wake._events[1].z+Wake.LIFETIME,
			"all cosmetic and movement waves expire on the same original clock")
		source.free()
		world.queue_free()
		await process_frame
	if failures==0:
		print("WATER COSMETIC CONTACT PASS: existing abstract signal, real wet/dry/depth, shared bounded shader, original wakes and expiry on both layouts")
	quit(int(failures>0))
