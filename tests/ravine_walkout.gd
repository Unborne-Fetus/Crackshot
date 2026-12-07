extends SceneTree

const Basin := preload("res://scripts/open_world.gd")
const Player := preload("res://scripts/player.gd")
const START := Vector2(58.48,5780.05)
const EXIT := Vector2(65.09,5752.0)
const OLD_MARKER := Vector2(117.77,5667.27)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for action in [&"move_forward",&"move_back",&"move_left",&"move_right",&"sprint",&"crouch",&"jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var basin := Basin.new()
	root.add_child(basin)
	basin.set_physics_process(false)
	var center := basin._cell(START)
	for offset: Vector2i in [Vector2i.ZERO,Vector2i.UP,Vector2i.DOWN]:
		var key: Vector2i = center+offset
		basin._ensure_chunk(key)
		basin._set_collision(key,true)
		basin._set_flora_collision(key,true)
	var terrain_gradient := 0.0
	for i in range(29):
		var at := START.lerp(EXIT,float(i)/28.0)
		for x in [-.55,0.0,.55]:
			var q := at+Vector2(x,0)
			var dx := basin._rendered_height(q+Vector2(.25,0))-basin._rendered_height(q-Vector2(.25,0))
			var dz := basin._rendered_height(q+Vector2(0,.25))-basin._rendered_height(q-Vector2(0,.25))
			terrain_gradient = maxf(terrain_gradient,Vector2(dx,dz).length()*2.0)
	var avatar := Player.new()
	var direction: Vector3 = basin._world(EXIT)-basin._world(START)
	avatar.rotation.y = atan2(-direction.x,-direction.z)
	avatar.position = basin._world(START,basin._rendered_height(START)+.08)
	root.add_child(avatar)
	avatar.active = true
	await physics_frame
	await physics_frame
	var start_h := avatar.position.y
	Input.action_press(&"move_forward")
	for i in 255:
		await physics_frame
		if basin._map(avatar.position).y<=EXIT.y:
			break
	Input.action_release(&"move_forward")
	var end := basin._map(avatar.position)
	print("RAVINE WALK ",end," feet ",avatar.position.y," climb ",avatar.position.y-start_h," max slope ",rad_to_deg(atan(terrain_gradient))," marker ",basin._rendered_height(OLD_MARKER))
	var ok := end.y<=EXIT.y+.25 and absf(end.x-EXIT.x)<2.0 and avatar.position.y-start_h>6.0 \
		and avatar.is_on_floor() and terrain_gradient<.85 and absf(basin._rendered_height(OLD_MARKER)-26.3948475)<.01
	print("CRACKSHOT RAVINE ESCAPE ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
