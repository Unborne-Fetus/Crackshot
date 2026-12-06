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
	var station_base: Node3D = a.open_world.base
	await physics_frame
	var hull := station_base.get_node("MeridianCarrierHull")
	var skin := hull.get_node("CarrierSkin") as MeshInstance3D
	_expect(skin.mesh.get_surface_count()==5,"carrier maintains its five original draw surfaces")
	for i in 5:
		var paint := skin.mesh.surface_get_material(i)
		if i==3:
			_expect(paint is StandardMaterial3D and paint.emission_enabled,"original navigation emission retained")
		else:
			_expect(paint is ShaderMaterial and paint.shader==hull.SKIN_FINISH,"carrier structural finish uses shared atlas shader")
			_expect(paint.get_shader_parameter(&"surface_material_id")==hull.SURFACES.id(hull.FINISH_PROFILES[i]),"carrier finish profile is assigned")
			_expect(is_equal_approx(float(paint.get_shader_parameter(&"base_roughness")),hull.ROUGHNESS[i]),"original roughness baseline retained")
	# The screenshot's lateral sightline crosses the stack between lower
	# and upper window rails. Test both sides and both ends of every bay.
	var panel_space := station_base.get_world_3d().direct_space_state
	for side: float in [-1.,1.]:
		for along: float in [-17.78,-11.1,11.1,17.78]:
			for seam_height: float in [13.075,13.085,13.095]:
				var from := station_base.to_global(Vector3(side*25.95,seam_height,along))
				var to := station_base.to_global(Vector3(side*27.75,seam_height,along))
				var seam_hit := panel_space.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1,[game.player.get_rid()]))
				_expect(not seam_hit.is_empty() and seam_hit.collider==station_base._body,"stacked window seam is physically closed")
	var fitted_signs := 0
	for entry in a._signs:
		var sign: Label3D = entry.label
		if sign.has_meta(&"sign_safe_area"):
			var area: Vector2 = sign.get_meta(&"sign_safe_area")
			var extent: Vector2 = ARENA.SignFit.dimensions(sign)
			_expect(extent.x<=area.x+.001 and extent.y<=area.y+.001,"training sign fits authored board")
			fitted_signs+=1
	_expect(fitted_signs>=6,"training and return boards have measured bounds")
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
		_expect(_rig(a)==rig and a._atmosphere.sky==a._basin_sky,
			"crossing a room threshold preserves the visible sky and exact indoor rig")
	var ramp: Vector3 = a._deck_origin+Vector3(0,-3.4,-34.0)
	_expect(_apply(game,ramp)==ARENA.RangeId.EXTERIOR and a._atmosphere.fog_enabled
		and a._atmosphere.sky==a._basin_sky and _rig(a)!=rig,"only the actual exterior turns on the Basin atmospheric rig")
	# The marked outdoor perspective is close enough to need the tall
	# carrier in both directional cascades, not just the far one.
	var sun: DirectionalLight3D = a._key_light
	var was_enabled := sun.shadow_enabled
	var old_mode := sun.directional_shadow_mode
	var old_distance := sun.directional_shadow_max_distance
	var marked_receiver := Vector3(-15.34,87.95,-5366.54)
	_expect(_apply(game,marked_receiver)==ARENA.RangeId.WORLD and
		is_equal_approx(sun.directional_shadow_pancake_size,ARENA.CARRIER_SHADOW_PANCAKE),
		"marked Meridian promenade view includes the tall ship in both cascades")
	var taper: Vector3 = a._deck_origin+Vector3(380.0,-5.0,0.0)
	_apply(game,taper)
	_expect(sun.directional_shadow_pancake_size>ARENA.STANDARD_SHADOW_PANCAKE and
		sun.directional_shadow_pancake_size<ARENA.CARRIER_SHADOW_PANCAKE,
		"the caster depth range tapers at Meridian's edge")
	_apply(game,a._deck_origin+Vector3(450.0,-5.0,0.0))
	_expect(is_equal_approx(sun.directional_shadow_pancake_size,ARENA.STANDARD_SHADOW_PANCAKE),
		"ordinary Basin views keep the original depth range")
	_apply(game,atrium)
	_expect(is_equal_approx(sun.directional_shadow_pancake_size,ARENA.STANDARD_SHADOW_PANCAKE),
		"enclosed room shadows keep the original depth range")
	_expect(sun.directional_shadow_mode==old_mode and is_equal_approx(sun.directional_shadow_max_distance,old_distance)
		and sun.shadow_enabled==was_enabled, "caster depth does not change the player's shadow mode, range or setting")
	_apply(game,ramp)
	var outside_rig := _rig(a)
	var bounce := a.get_node_or_null("NorthRampGroundBounce") as OmniLight3D
	_expect(bounce!=null and not bounce.shadow_enabled and is_zero_approx(bounce.light_specular)
		and bounce.distance_fade_enabled and bounce.omni_range<=29.0,
		"the ramp bounce is one bounded, non-specular fill, retaining the sun shadow")
	if bounce!=null:
		var saved_clock: float = a._basin_clock
		a._basin_clock = fposmod(-ARENA.BASIN_INITIAL_PHASE,1.0)*ARENA.BASIN_DAY_SECONDS
		a._sync_basin_sky()
		_expect(bounce.light_energy<.06,"near-zero midnight bounce leaves warm fixtures in charge")
		a._basin_clock = saved_clock
		a._sync_basin_sky()
		_expect(bounce.light_energy>1.0,"the local ground bounce returns in bright daytime")
	var world: Node3D = a.open_world
	var saved_queue: Array[Vector2i] = world._stream_queue.duplicate()
	var hub_key: Vector2i = world._cell(world.HUB_MAP)
	var terrace: Vector2i = world._cell(world.HUB_MAP+Vector2(134.0,244.0))
	var ridge_shoulder: Vector2i = world._cell(world.HUB_MAP+Vector2(183.0,253.0))
	var rear_left := hub_key+Vector2i(-2,-2)
	var rear_right := hub_key+Vector2i(2,-2)
	world._stream_queue.assign([rear_left,terrace,rear_right,ridge_shoulder])
	world._prioritize_meridian_window_terrain()
	_expect(world._stream_queue==[terrace,ridge_shoulder,rear_left,rear_right],
		"the ridge beyond the windows uses the first existing stream slots, without enlarging the queue")
	world._stream_queue.assign(saved_queue)
	# The marked roof crossing moves less than a meter across a single
	# Atrium collider, entirely above the lower west connector canopy.
	var marked_roof: Vector3 = a._deck_origin+Vector3(-26.94,10.5065,3.4424)
	var near_roof: Vector3 = marked_roof+Vector3(.92,0,-.08)
	var space: PhysicsDirectSpaceState3D = a.get_world_3d().direct_space_state
	var contact := space.intersect_ray(PhysicsRayQueryParameters3D.create(marked_roof+Vector3.UP*.12,marked_roof-Vector3.UP*.12))
	var near_contact := space.intersect_ray(PhysicsRayQueryParameters3D.create(near_roof+Vector3.UP*.12,near_roof-Vector3.UP*.12))
	_expect(not contact.is_empty() and not near_contact.is_empty()
		and contact.collider==near_contact.collider and contact.shape==near_contact.shape
		and absf(contact.position.y-near_contact.position.y)<.01,
		"the marked coordinates stand on one continuous Atrium roof collider")
	var bridge: Vector3 = a._deck_origin+Vector3(-30.0,.10,3.44)
	_expect(_apply(game,bridge)==ARENA.RangeId.PLATES and _rig(a)==rig,
		"under the west connector canopy retains the exact indoor rig")
	_expect(_apply(game,bridge+Vector3.UP*7.0)==ARENA.RangeId.WORLD and _rig(a)==outside_rig,
		"the exterior above the west connector canopy does not inherit the Hall rig")
	var roof_cases: Array[Vector3] = [
		near_roof,
		marked_roof,
		a._deck_origin+Vector3(-20.5,11.08,-13.17),
		a._deck_origin+Vector3(-34.76,13.14,-.72),
		a._deck_origin+Vector3(-115.45,13.14,0.0),
		a._deck_origin+Vector3(45,6.80,0.0),
		a._deck_origin+Vector3(0,8.08,48.0),
	]
	for position_on_roof: Vector3 in roof_cases:
		_expect(_apply(game,position_on_roof)==ARENA.RangeId.WORLD and _rig(a)==outside_rig,
			"physical roofs stay in outdoor lighting: %s"%str(position_on_roof-a._deck_origin))
	_apply(game,atrium)
	_expect(_rig(a)==rig,"returning from the exterior restores the exact indoor rig")
	# The front-door mark traverses the physically joined ramp/deck. Probe
	# the exact zone threshold and step within each zone in both directions.
	var outside_start: Vector3 = a._deck_origin+Vector3(.4,-.70,-27.2)
	var first: Vector3 = a._deck_origin+Vector3(.4,-.48,-21.73)
	var before: Vector3 = a._deck_origin+Vector3(.4,-.05,-20.31)
	var after: Vector3 = a._deck_origin+Vector3(.4,-.04,-20.29)
	var last: Vector3 = a._deck_origin+Vector3(.4,-.04,-17.74)
	var inside_end: Vector3 = a._deck_origin+Vector3(.4,-.04,-16.3)
	_expect(_apply(game,outside_start)==ARENA.RangeId.EXTERIOR and _rig(a)==outside_rig,
		"the ramp outside the visible mouth retains the full exterior rig")
	var portal_sky: Sky = a._atmosphere.sky
	_apply(game,first)
	var first_ambient: float = a._atmosphere.ambient_light_energy
	var first_fog: float = a._atmosphere.fog_density
	var clip: Vector2 = Vector2(game.player.camera.near,game.player.camera.far)
	_expect(_apply(game,before)==ARENA.RangeId.EXTERIOR,"outside half of the portal stays in exterior HUD zone")
	var before_ambient: float = a._atmosphere.ambient_light_energy
	var before_fog: float = a._atmosphere.fog_density
	var before_sun: Vector3 = a._key_light.rotation_degrees
	var before_reflection: int = a._atmosphere.reflected_light_source
	_expect(first_ambient<before_ambient and first_fog>before_fog,
		"ambient and fog blend even without a HUD zone change")
	_expect(_apply(game,after)==ARENA.RangeId.ATRIUM,"inside half of the portal stays in Atrium HUD zone")
	_expect(absf(a._atmosphere.ambient_light_energy-before_ambient)<.003
		and absf(a._atmosphere.fog_density-before_fog)<.000006
		and a._key_light.rotation_degrees.distance_to(before_sun)<.3
		and a._atmosphere.reflected_light_source==before_reflection and a._atmosphere.sky==portal_sky
		and Vector2(game.player.camera.near,game.player.camera.far)==clip,
		"crossing the marked threshold does not jump light, fog, sunlight, reflections, sky or camera clipping")
	_apply(game,last)
	_expect(a._atmosphere.ambient_light_energy>before_ambient and a._atmosphere.fog_density<before_fog,
		"the Atrium side continues smoothly towards the indoor rig")
	_expect(_apply(game,inside_end)==ARENA.RangeId.ATRIUM and _rig(a)==rig,
		"well inside the atrium the ordinary indoor rig is unchanged")
	_apply(game,before)
	_expect(is_equal_approx(a._atmosphere.ambient_light_energy,before_ambient)
		and is_equal_approx(a._atmosphere.fog_density,before_fog),
		"exiting reaches the same ramp lighting at the same position")
	# 128's lateral ramp report stood on the turret footing rather than
	# the centerline; exercise the old hard cutoff on both sides.
	var flank_inside: Vector3 = a._deck_origin+Vector3(5.19,-2.03,-22.31)
	var flank_outside: Vector3 = a._deck_origin+Vector3(5.21,-2.03,-22.31)
	_apply(game,flank_inside)
	var flank_before: float = a._applied_outdoor_mix
	_apply(game,flank_outside)
	_expect(absf(a._applied_outdoor_mix-flank_before)<.01 and a._atmosphere.sky==a._basin_sky,
		"side walkway no longer snaps at the old five-meter lighting boundary")
	_apply(game,a._deck_origin+Vector3(6.40,-2.03,-22.31))
	_expect(a._applied_outdoor_mix>.20 and a._applied_outdoor_mix<.92,
		"the marked turret position lies within the exterior blend")
	var roof: Node3D = a.open_world.base
	var ties := {"floor":&"deck","floor_alt":&"tread","concrete":&"cladding","foundation":&"steel",
		"rail":&"trim","shell":&"porcelain","dark":&"dark"}
	for key: String in ties:
		var mat := a.mats[key] as ShaderMaterial
		var station: ShaderMaterial = roof._materials[ties[key]]
		_expect(mat != station and mat.shader==LOOK.FINISH and station.shader==LOOK.FINISH
			and mat.get_shader_parameter(&"station_training_steel")==true
			and station.get_shader_parameter(&"station_all_steel")==true
			and mat.get_shader_parameter(&"surface_atlas")==station.get_shader_parameter(&"surface_atlas")
			and mat.get_shader_parameter(&"detail_normal")==station.get_shader_parameter(&"detail_normal")
			and mat.get_shader_parameter(&"surface_material_id")==station.get_shader_parameter(&"surface_material_id"),
			"base render instance stays local while original atlas and contact bindings match: "+key)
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
