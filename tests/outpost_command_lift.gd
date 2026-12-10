extends SceneTree
const World := preload("res://scripts/open_world.gd")
const Player := preload("res://scripts/player.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("OUTPOST COMMAND LIFT FAIL: ",description)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func _run() -> void:
	for action: StringName in [&"move_forward",&"move_back",&"move_left",&"move_right",&"jump",&"sprint",&"run",&"crouch"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var world := World.new()
	world.expansion_mode = 1
	root.add_child(world)
	var site: int = World.FORT_IDS[0]
	for id: int in World.FORT_IDS:
		if String(World.POIS[id][0]).contains("Ghostlight"):
			site = id
	var at := world.command_lift_position(site)
	var key := world._cell(world._map(at))
	world._ensure_chunk(key)
	world._set_collision(key,true)
	world._ensure_outpost_lift(site)
	var lift := world._outpost_lift
	var player := Player.new()
	root.add_child(player)
	player.active = true
	var ground := lift.to_global(Vector3(0,.13,-3.47))
	player.relocate_player(ground)
	player.rotation.y = 0.0
	await frames(20)
	check(player.is_on_floor(),"the physical approach is supported")
	check(world.command_lift_prompt(player.global_position)=="Board the command lift","the prompt asks the player to board")
	check(not world.use_outpost_lift(player) and not world.command_arena_active(),"using the landing does not teleport")
	Input.action_press(&"move_back")
	for i in 120:
		if lift._aboard(player.global_position):
			break
		await physics_frame
	Input.action_release(&"move_back")
	check(lift._aboard(player.global_position) and player.is_on_floor(),"ordinary input walks across the lower threshold onto the cage")
	check(world.use_outpost_lift(player) and player.lift_passenger,"boarding starts a passenger ride from the cabin")
	await frames(3)
	check(lift._lower_gate.collision_layer==1 and lift._upper_gate.collision_layer==1,"both landings interlock while the cage is away")
	var ascending := 0
	var intermediate := false
	for i in 680:
		ascending = world.step_outpost_lift(1.0/60.0,player)
		if ascending!=0:
			break
		intermediate = intermediate or (player.global_position.y>at.y+35 and player.global_position.y<at.y+90)
		await physics_frame
	check(intermediate and ascending==1 and not player.lift_passenger and world.command_arena_active(),"ascent physically traverses the shaft before opening the arena")
	if ascending!=1:
		quit(1)
		return
	var room := world._command_arena
	await frames(5)
	check(lift._upper_gate.collision_layer==0 and lift._lower_gate.collision_layer==1,"only the occupied upper landing unlocks")
	Input.action_press(&"move_forward")
	for i in 120:
		if room.contains_feet(player.global_position):
			break
		await physics_frame
	Input.action_release(&"move_forward")
	check(room.contains_feet(player.global_position) and player.is_on_floor(),"ordinary input crosses the dock into the sealed arena")
	Input.action_press(&"move_back")
	for i in 120:
		if lift._aboard(player.global_position):
			break
		await physics_frame
	Input.action_release(&"move_back")
	check(lift._aboard(player.global_position) and player.is_on_floor() and world.use_outpost_lift(player),"the same route allows retreat through the physical cage")
	var descending := 0
	for i in 680:
		descending = world.step_outpost_lift(1.0/60.0,player)
		if descending!=0:
			break
		await physics_frame
	await frames(4)
	check(descending==-1 and not world.command_arena_active() and not player.lift_passenger and player.is_on_floor(),"return docks safely and closes the encounter")
	check(lift._lower_gate.collision_layer==0 and lift._upper_gate.collision_layer==1 and absf(player.global_position.y-at.y)<.35,"the lower gate opens on the original approach")
	if failures==0:
		print("CRACKSHOT OUTPOST COMMAND LIFT PASS: actual player boards and rides both ways; interlocks and arena seam verified")
	quit(1 if failures else 0)
