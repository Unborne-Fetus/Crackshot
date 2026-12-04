extends SceneTree

const ARENA = preload("res://scripts/arena.gd")
const LOOK = preload("res://scripts/meridian_look.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok:bool, how:String) -> void:
	if not ok:
		failures+=1
		printerr("CRACKSHOT MERIDIAN LOOK FAIL: ",how)

func _rig(arena: Node3D) -> Array:
	var env: Environment = arena._atmosphere
	return [env.fog_enabled,env.ambient_light_source,env.ambient_light_color,
		env.ambient_light_energy,env.reflected_light_source,env.tonemap_mode,
		env.tonemap_exposure,arena._key_light.light_color,
		arena._key_light.light_energy,arena._key_light.rotation_degrees,
		arena._fill_light.light_color,arena._fill_light.light_energy]

func _apply(game: Node3D, at: Vector3) -> int:
	game.player.global_position = at
	game._sync_zone()
	return game.current_range

func _run() -> void:
	var game := load("res://main.tscn").instantiate() as Node3D
	root.add_child(game)
	await process_frame
	var a: Node3D = game.arena
	var atrium: Vector3 = a.spawn_point
	var wall_y: float = atrium.y
	_expect(_apply(game,atrium)==ARENA.RangeId.ATRIUM and a._atmosphere.sky==a._basin_sky,
		"atrium windows show the authored Basin sky")
	var rig := _rig(a)
	_expect(not a._atmosphere.fog_enabled,"indoor air stays clear beside panoramic windows")
	var cases: Array = [
		[Vector3(-26.3,wall_y,atrium.z),Vector3(-26.51,wall_y,atrium.z),ARENA.RangeId.PLATES],
		[Vector3(26.3,wall_y,atrium.z),Vector3(26.51,wall_y,atrium.z),ARENA.RangeId.TUTORIAL],
		[Vector3(0,wall_y,atrium.z+19.9),Vector3(0,wall_y,atrium.z+20.1),ARENA.RangeId.STEALTH],
		[Vector3(-100.4,wall_y,atrium.z),Vector3(-100.6,wall_y,atrium.z),ARENA.RangeId.ROBOTS],
	]
	for step: Array in cases:
		_apply(game,step[0])
		_expect(_rig(a)==rig,"approach holds the exact indoor rig")
		_expect(_apply(game,step[1])==step[2], "fixture crosses an actual room threshold")
		_expect(_rig(a)==rig,"crossing a room threshold preserves fog, exposure, ambient, reflections, and sun/fill")
	var ramp: Vector3 = a._deck_origin+Vector3(0,-3.4,-34.0)
	_expect(_apply(game,ramp)==ARENA.RangeId.EXTERIOR and a._atmosphere.fog_enabled
		and a._atmosphere.sky==a._basin_sky and _rig(a)!=rig,"only the actual exterior turns on the Basin atmospheric rig")
	_apply(game,atrium)
	_expect(_rig(a)==rig,"returning from the exterior restores the exact indoor rig")
	var roof: Node3D = a.open_world.base
	var ties := {"floor":&"deck","floor_alt":&"tread","concrete":&"cladding","foundation":&"steel",
		"rail":&"trim","shell":&"porcelain","dark":&"dark"}
	for key: String in ties:
		var mat := a.mats[key] as ShaderMaterial
		_expect(mat == roof._materials[ties[key]] and mat.shader==LOOK.FINISH
			and mat.get_shader_parameter(&"surface_atlas") is Texture2D
			and mat.get_shader_parameter(&"detail_normal") is Texture2D,"actual material and atlas bindings match: "+key)
	for wing: Node3D in [a.hall_room,a.foundry_room,a.tutorial_room,a.stealth_room]:
		var lamps := 0
		for child: Node in wing.get_children():
			if child is OmniLight3D:
				lamps += 1
				_expect(absf(child.light_color.r-child.light_color.b)<.15
					and absf(child.light_color.g-child.light_color.b)<.13,
					"local fixtures are limited to a mild daylight tint")
		_expect(lamps>0,"local fixtures are retained in "+String(wing.name))
	if failures==0:
		print("CRACKSHOT MERIDIAN LOOK PASS: invariant indoor rig across four thresholds, exact shared surface bindings, separate Basin atmosphere")
	quit(int(failures>0))
