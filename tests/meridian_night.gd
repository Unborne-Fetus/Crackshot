extends SceneTree
const Arena := preload("res://scripts/arena.gd")
var fails := 0

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, description: String) -> void:
	if not ok:
		fails += 1
		printerr("CRACKSHOT MERIDIAN NIGHT FAIL: ",description)

func _phase(arena: Node3D, fraction: float) -> void:
	arena._basin_clock = fposmod(fraction-Arena.BASIN_INITIAL_PHASE,1.0)*Arena.BASIN_DAY_SECONDS
	arena._sync_basin_sky()

func _run() -> void:
	var arena := Arena.new()
	arena.sky_cycle_enabled = true
	root.add_child(arena)
	arena.build()
	arena.set_process(false)
	arena.set_physics_process(false)
	arena.set_outdoor_view(false,true)
	var base: Node3D = arena.open_world.base
	var hub:Node3D=base._new_hub
	_phase(arena,.50)
	var local_tint: Color = hub._authored_lamps[0].light_color
	var light_energy: float = hub._authored_lamps[0].light_energy
	_expect(arena._meridian_night==0.0 and is_equal_approx(arena._atmosphere.ambient_light_energy,.67),"day keeps the authored interior profile")
	var tutorial_guides: StandardMaterial3D = arena.mats["mint"]
	var pressure_glass: StandardMaterial3D = hub._colors["glass"]
	for x:float in [65.9,66.1,69.0,71.9,72.0,72.2,74.0,80.0]:
		var seam:Vector3=hub.to_global(Vector3(x,11.05,0))
		_expect(arena.zone_at(seam)==Arena.RangeId.ATRIUM,"bridge-to-gallery crossing keeps indoor lighting at x=%s"%x)
		base.update_exterior_glazing(seam+Vector3.UP*1.65)
		_expect(pressure_glass.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,"bridge camera retains transparent glass")
	for z:float in [35.9,36.05,36.5,37.0,37.15]:
		var threshold:Vector3=hub.to_global(Vector3(91,11.05,z))
		_expect(arena.zone_at(threshold)==Arena.RangeId.ATRIUM,"gallery threshold does not trigger exterior weather at z=%s"%z)
	_expect(arena.zone_at(hub.to_global(Vector3(69,11.05,7)))==Arena.RangeId.ATRIUM,"the real deck alongside the connector remains Atrium")
	_expect(arena.zone_at(hub.to_global(Vector3(64,11.05,7)))==Arena.RangeId.WORLD,"the actual open gap beside the connector remains outdoors")
	var glass_day_tint := pressure_glass.albedo_color
	var atrium_guides: StandardMaterial3D = base._materials[&"atrium_signal"]
	var atrium_day_tint := atrium_guides.emission
	var guide_day_tint := tutorial_guides.emission
	_expect(guide_day_tint.is_equal_approx(Color("#74f4d9")) and is_equal_approx(tutorial_guides.emission_energy_multiplier,.54),
		"day retains the tutorial's authored teal route markers")
	_phase(arena,.75)
	_expect(arena._meridian_night>0.0 and arena._meridian_night<1.0,"sunset crosses through intermediate levels")
	var dusk_tint := tutorial_guides.emission
	var atrium_dusk := atrium_guides.emission
	_expect(dusk_tint.r>guide_day_tint.r and dusk_tint.r<Color("#ffaf69").r
		and atrium_dusk.r>atrium_day_tint.r and atrium_dusk.r<Color("#ffad62").r
		and tutorial_guides.emission_energy_multiplier<.54 and tutorial_guides.emission_energy_multiplier>.34,
		"both blue channels blend gradually, without a blackout, over sunset")
	_phase(arena,0.0)
	var amber_tint: Color = hub._authored_lamps[0].light_color
	_expect(arena._meridian_night==1.0 and is_equal_approx(arena._atmosphere.ambient_light_energy,.23),"midnight reduces broad overhead fill")
	_expect(amber_tint.r>amber_tint.g and amber_tint.g>amber_tint.b and hub._authored_lamps[0].light_energy<light_energy,"existing local hardware becomes warm and dimmer")
	for lamp: OmniLight3D in hub._authored_lamps:
		_expect(lamp.light_energy>0.25 and lamp.light_color.r>lamp.light_color.b,"functional entrance pools remain on")
	var indoor_strip: StandardMaterial3D = base._materials[&"atrium_signal"]
	var outdoor_strip: StandardMaterial3D = base._materials[&"signal"]
	_expect(indoor_strip.emission.is_equal_approx(Color("#ffad62")) and is_equal_approx(indoor_strip.emission_energy_multiplier,.34)
		and outdoor_strip.emission_energy_multiplier>0.70,
		"atrium's blue strips are now warm at midnight without changing exterior guidance")
	_expect(pressure_glass.albedo_color.is_equal_approx(glass_day_tint) and pressure_glass.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA,
		"luminous Pressure Hall glazing warms, but its authored glass color is not painted over")
	_expect(tutorial_guides.emission.is_equal_approx(Color("#ffaf69"))
		and tutorial_guides.albedo_color.is_equal_approx(Color("#ffaf69"))
		and is_equal_approx(tutorial_guides.emission_energy_multiplier,.34),
		"tutorial route and return lane use only dim amber at midnight rather than glowing teal")
	arena.set_outdoor_view(true)
	_expect(is_equal_approx(arena._atmosphere.ambient_light_energy,.24)
		and is_equal_approx(arena._key_light.light_energy,.14)
		and is_equal_approx(arena._fill_light.light_energy,.09),
		"midnight uses the deeper outdoor ambient, moon key and fill profile")
	arena.set_outdoor_view(false,false)
	_phase(arena,.50)
	_expect(hub._authored_lamps[0].light_color.is_equal_approx(local_tint) and is_equal_approx(hub._authored_lamps[0].light_energy,light_energy),"day values restore without drift even from a windowless wing")
	_expect(indoor_strip.emission.is_equal_approx(atrium_day_tint) and indoor_strip.emission_energy_multiplier>0.70
		and pressure_glass.albedo_color.is_equal_approx(glass_day_tint),
		"atrium and Pressure Hall restore their daytime fixture channels exactly")
	_expect(tutorial_guides.emission.is_equal_approx(guide_day_tint) and is_equal_approx(tutorial_guides.emission_energy_multiplier,.54),
		"day resets the tutorial guide exactly after the night transition")
	# The visual endpoints and intermediate portal blend must stay identical
	# when sky synchronization and discrete renderer state changes are deduplicated.
	arena.set_outdoor_view(false,false)
	var indoor_energy: float = arena._atmosphere.ambient_light_energy
	arena.set_outdoor_view(true)
	var outdoor_energy: float = arena._atmosphere.ambient_light_energy
	for blend: float in [0.0,.25,.5,.75,1.0,.75,.5,.25,0.0]:
		arena.set_outdoor_view(false,true,blend)
		_expect(arena._atmosphere.sky==arena._basin_sky,"portal keeps its selected sky")
		_expect(is_equal_approx(arena._atmosphere.ambient_light_energy,lerpf(indoor_energy,outdoor_energy,blend)),"portal light retains its continuous blend")
		_expect(arena._atmosphere.fog_enabled==(blend>0.0001) and is_equal_approx(arena._atmosphere.fog_density,arena._basin_fog_density*blend),"portal fog retains exact mix")
		var expected := Environment.REFLECTION_SOURCE_SKY if blend>=1.0 else Environment.REFLECTION_SOURCE_DISABLED
		_expect(arena._atmosphere.reflected_light_source==expected,"portal reflection changes only at outdoor endpoint")
		arena.set_outdoor_view(false,true,blend)
		_expect(is_equal_approx(arena._applied_outdoor_mix,blend),"repeated state remains stable")
	_check_lift_portal(arena,hub)
	_check_arrival_ramp_portal(arena,hub)
	_check_exterior_glass(base,hub)
	arena.free()
	if fails == 0:
		print("CRACKSHOT MERIDIAN NIGHT PASS: sunset blend, amber midnight, deeper Basin night, day restoration")
	quit(fails)

func _check_lift_portal(arena: Node3D,hub: Node3D) -> void:
	# Sample the real twin-keels transforms used by the player, not the
	# removed MeridianSkyway lift. The report lands near (-67.91,25,.947).
	var prior := 0.0
	for step: int in range(141):
		var at: Vector3 = hub.to_global(Vector3(-88.0,11.0+step*.1,0.0))
		var zone: int = arena.zone_at(at)
		var blend: float = arena.surface_portal_light_mix(at,zone)
		_expect(blend>=prior and blend-prior<.02,"lift crosses the former 1.2m snap threshold smoothly")
		arena.set_outdoor_view(zone==Arena.RangeId.WORLD or zone==Arena.RangeId.RACETRACK,true,blend)
		_expect(arena._atmosphere.reflected_light_source==Environment.REFLECTION_SOURCE_DISABLED,"glass cabin never switches to outdoor reflections mid-ride")
		prior = blend
	for step: int in range(241):
		var x := -88.0+step*.1
		var at: Vector3 = hub.to_global(Vector3(x,25.0,.947))
		var zone: int = arena.zone_at(at)
		var blend: float = arena.surface_portal_light_mix(at,zone)
		_expect(blend>=prior-.00001 and blend-prior<.02,"upper apron reaches outdoor light without a landing flash")
		if step==201:
			var jump: Vector3 = at+Vector3.UP*1.76
			_expect(is_equal_approx(blend,arena.surface_portal_light_mix(jump,arena.zone_at(jump))),"upper landing jump matches the marked walk")
		prior = blend
	_expect(is_equal_approx(prior,1.0),"ring road reaches the full Basin profile")
	var outside: Vector3 = hub.to_global(Vector3(-88.0,17.0,9.0))
	_expect(arena.surface_portal_light_mix(outside,arena.zone_at(outside))<0.0,"air alongside the lift does not inherit the portal")

func _check_arrival_ramp_portal(arena: Node3D,hub: Node3D) -> void:
	var prior := 0.0
	# Follow the real sloped deck from its bow threshold to the Basin foot.
	for step: int in range(111):
		var z := 96.0+float(step)*.5
		var y := lerpf(11.0,-float(hub.arrival_drop),(z-96.0)/55.0)
		var at: Vector3 = hub.to_global(Vector3(91.0,y+.08,z))
		var blend: float = arena.surface_portal_light_mix(at,arena.zone_at(at))
		_expect(blend>=prior-.0001 and blend-prior<.02,"arrival ramp retains a gradual light blend across each half metre")
		var jump: Vector3 = at+Vector3.UP*1.7
		_expect(is_equal_approx(blend,arena.surface_portal_light_mix(jump,arena.zone_at(jump))),"ordinary jump retains the same spatial ramp lighting")
		arena.set_outdoor_view(true,true,blend)
		_expect(is_equal_approx(arena._applied_outdoor_mix,blend),"ramp uses the continuous blend rather than the outdoor HUD zone")
		prior=blend
	_expect(is_equal_approx(prior,1.0),"landing reaches the complete outdoor light profile")
	var middle: Vector3 = hub.to_global(Vector3(91.0,lerpf(11.0,-float(hub.arrival_drop),.5)+.08,123.5))
	_expect(is_equal_approx(arena.surface_portal_light_mix(middle,arena.zone_at(middle)),.5),"halfway down the actual ramp remains at half blend")

func _check_exterior_glass(base: Node3D,hub: Node3D) -> void:
	var glass: StandardMaterial3D = hub._colors["glass"]
	var tint := glass.albedo_color
	# Replay the recorded path around the east end of the gallery. The
	# original outside seam is now inside the unified, physically walkable deck.
	var open_walk := hub.to_global(Vector3(70.38,12.65,36.28))
	_expect(hub.layout_zone(open_walk)==&"hub","open gallery side path shares the Atrium zone on the lower deck")
	for at: Vector3 in [Vector3(70.38,12.65,36.28),Vector3(70.64,12.65,37.03),
			Vector3(71.02,12.65,37.95),Vector3(-65.64,18.12,1.65),Vector3(0,17.86,0),
			Vector3(-83,20.42,-102),Vector3(-100,20.42,-98),Vector3(-105,20.42,40),Vector3(-72,20.42,12)]:
		base.update_exterior_glazing(hub.to_global(at))
		_expect(glass.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA
			and glass.albedo_color==tint,"glazing stays transparent across the actual walkable station sites")
	base.update_exterior_glazing(hub.to_global(Vector3(-125,20.42,-98)))
	_expect(glass.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"outside the port roof footprint retains reflective panes")
	base.update_exterior_glazing(hub.to_global(Vector3(26,12.65,-52)))
	_expect(glass.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"Basin/exterior view retains reflective panes")
