extends SceneTree
const Game := preload("res://main.tscn")
const World := preload("res://scripts/open_world.gd")
var bad := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game := Game.instantiate()
	var fixture := "user://plaque-bounds-"+str(Time.get_ticks_usec())
	game.campaign_save_path = fixture+".cfg"
	game.reward_save_path = fixture+".rewards"
	game.audio_settings_path = fixture+".audio"
	game.graphics_settings_path = fixture+".graphics"
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.arena.set_physics_process(false)
	game.player.set_physics_process(false)
	var world: Node3D = game.arena.open_world
	# Exercise ordinary generated core settlements and fortress contact
	# areas in the live game, alongside the already assembled Meridian.
	for i: int in [0,1,3,4,6,8,10,12,14,15,16,18,20,23,25,28,33,36,38]:
		if i<World.POIS.size():
			var key: Vector2i = world._cell(world.site_map(i))
			world._ensure_chunk(key)
	await process_frame
	await process_frame
	var counts := {"Meridian":0,"Basin":0}
	for n: Label3D in game.find_children("*","Label3D",true,false):
		if not n.has_meta(&"sign_safe_area") or n.text.is_empty():
			continue
		var area: Vector2 = n.get_meta(&"sign_safe_area")
		# Label3D exposes the actual shaped layout. Add the stroke, which
		# deliberately sits outside the generated typography rectangle.
		var a := n.get_aabb()
		var extent := Vector2(maxf(absf(a.position.x),absf(a.end.x)),maxf(absf(a.position.y),absf(a.end.y)))
		extent += Vector2.ONE*n.outline_size*n.pixel_size
		var zone := "Meridian" if game.arena.open_world.base.is_ancestor_of(n) else "Basin"
		counts[zone] += 1
		if a.size.x<.01 or a.size.y<.01 or extent.x>area.x*.5+.002 or extent.y>area.y*.5+.002:
			bad += 1
			printerr("WORLD PLAQUE FAIL: ",n.get_path()," rendered ",extent," exceeds ",area*.5)
	if counts.Meridian<25 or counts.Basin<5:
		bad += 1
		printerr("WORLD PLAQUE FAIL: missing sampled locations ",counts)
	game.free()
	if bad==0:
		print("CRACKSHOT WORLD PLAQUE BOUNDS PASS: ",counts)
	quit(int(bad>0))
