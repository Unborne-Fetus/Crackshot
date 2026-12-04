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
	_phase(arena,.50)
	var local_tint: Color = base._atrium_night_lights[0].light_color
	var light_energy: float = base._atrium_night_lights[0].light_energy
	_expect(arena._meridian_night==0.0 and is_equal_approx(arena._atmosphere.ambient_light_energy,.67),"day keeps the authored interior profile")
	_phase(arena,.75)
	_expect(arena._meridian_night>0.0 and arena._meridian_night<1.0,"sunset crosses through intermediate levels")
	_phase(arena,0.0)
	var amber_tint: Color = base._atrium_night_lights[0].light_color
	_expect(arena._meridian_night==1.0 and is_equal_approx(arena._atmosphere.ambient_light_energy,.23),"midnight reduces broad overhead fill")
	_expect(amber_tint.r>amber_tint.g and amber_tint.g>amber_tint.b and base._atrium_night_lights[0].light_energy<light_energy,"existing local hardware becomes warm and dimmer")
	for lamp: OmniLight3D in base._atrium_night_lights:
		_expect(lamp.light_energy>0.25 and lamp.light_color.r>lamp.light_color.b,"functional entrance pools remain on")
	var indoor_strip: StandardMaterial3D = base._materials[&"atrium_signal"]
	var outdoor_strip: StandardMaterial3D = base._materials[&"signal"]
	_expect(is_zero_approx(indoor_strip.emission_energy_multiplier) and outdoor_strip.emission_energy_multiplier>0.70,
		"blue interior strips switch off without darkening exterior guidance")
	arena.set_outdoor_view(true)
	_expect(is_equal_approx(arena._atmosphere.ambient_light_energy,.36),"night leaves the Basin moonlight profile intact")
	arena.set_outdoor_view(false,false)
	_phase(arena,.50)
	_expect(base._atrium_night_lights[0].light_color.is_equal_approx(local_tint) and is_equal_approx(base._atrium_night_lights[0].light_energy,light_energy),"day values restore without drift even from a windowless wing")
	_expect(indoor_strip.emission_energy_multiplier>0.70,"blue guide restores only in daytime")
	arena.free()
	if fails == 0:
		print("CRACKSHOT MERIDIAN NIGHT PASS: sunset blend, amber midnight, day restoration, unchanged Basin")
	quit(fails)
