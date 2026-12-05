extends RefCounted
## Build-time recipe only. Inputs are original generated waveforms.
const RATE := 24000
# frequency, tail s, ring gain, scratch gain, filter response, weight, second
# sound delay. These are acoustic responses, not search or physics categories.
const RESPONSES := {
	&"metal": [334.0,.094,.41,.25,.27,.53,.045],
	&"painted": [216.0,.051,.25,.39,.26,.60,.038],
	&"wood": [151.0,.050,.22,.33,.18,.72,.056],
	&"roof": [232.0,.034,.32,.33,.29,.58,.062],
	&"glass": [477.0,.052,.53,.20,.37,.38,.044],
	&"stone": [194.0,.034,.21,.53,.38,.71,.058],
	&"brick": [218.0,.025,.15,.61,.36,.65,.039],
	&"cobble": [127.0,.032,.11,.64,.43,.77,.067],
	&"copper": [436.0,.108,.53,.21,.31,.58,.047],
	&"paving": [186.0,.027,.12,.56,.41,.72,.051],
	&"dry_earth": [99.0,.025,.04,.72,.29,.52,.061],
	&"wet_earth": [90.0,.036,.05,.49,.12,.69,.083],
	&"snow": [116.0,.028,.03,.55,.43,.49,.066],
	&"ice": [370.0,.048,.22,.56,.45,.48,.069],
	&"fiber": [94.0,.017,.022,.49,.17,.36,.053],
	&"leaves": [93.0,.023,.02,.78,.45,.36,.067],
	&"rubber": [111.0,.024,.035,.25,.14,.72,.047],
	&"lava": [154.0,.040,.12,.65,.39,.51,.067],
}

static func _family(key: StringName) -> StringName:
	match key:
		&"copper", &"verdigris_copper": return &"copper"
		&"brick_fired", &"brick_mineral", &"brick_sooted": return &"brick"
		&"cobble_dry", &"cobble_mossed": return &"cobble"
		&"carbon_laminate", &"rubber", &"ribbed_rubber": return &"rubber"
		&"indigo_twill", &"woven_canvas", &"braided_indigo_insulation": return &"fiber"
		&"hammered_nickel", &"patinated_bronze": return &"metal"
		&"layered_amber_resin": return &"rubber"
		&"emberglass_aggregate": return &"lava"
		&"celadon_enamel_tile", &"rose_ash_terrazite", &"iridescent_prismite": return &"glass"
		&"alien_sod", &"dry_thatch": return &"leaves"
		&"slate_shingles", &"terracotta_roof": return &"roof"
		&"glass_clean", &"glass_weathered", &"fluted_glass", &"solar_cell_grid", &"ceramic_tile", &"porcelain_tile", &"tile_ceramic", &"tile_porcelain", &"terrazzo": return &"glass"
		&"asphalt_dry", &"asphalt_wet", &"road_aggregate", &"concrete", &"cast_concrete", &"streaked_slabs": return &"paving"
		&"dry_clay", &"cracked_iron_clay", &"rippled_sand", &"shale_gravel", &"salt_pan": return &"dry_earth"
		&"wet_wood": return &"wood"
		&"puddled_clay", &"swamp_silt", &"wet_tidal_sand", &"rutted_mud", &"tar_shale", &"mud_rock": return &"wet_earth"
		&"glacial_frost", &"frozen_mud": return &"ice"
		&"wind_snow", &"snowy_rock": return &"snow"
	var name := String(key)
	if name.begins_with("lava_"):
		return &"lava"
	if "wood" in name or "timber" in name or "parquet" in name or "grain" in name:
		return &"wood"
	if "enamel" in name or "oxide" in name:
		return &"painted"
	if "steel" in name or "chrome" in name or "aluminum" in name or "gold" in name or "copper" in name or "galvanized" in name:
		return &"metal"
	return &"stone"


static func _burst(t: float, attack: float, tail: float) -> float:
	return 0.0 if t <= 0.0 else minf(1.0,t/attack)*exp(-t/tail)

static func build(id: int, key: StringName, climb: bool, take: int, landing: bool = false) -> AudioStreamWAV:
	var family := _family(key)
	var values: Array = RESPONSES[family]
	var identity := RandomNumberGenerator.new()
	identity.seed = 9048361+id*10229
	var rng := RandomNumberGenerator.new()
	rng.seed = identity.seed+take*15937+(207861 if climb else (328723 if landing else 0))
	var hz := float(values[0])*identity.randf_range(.84,1.19)*rng.randf_range(.965,1.05)
	var resonance := float(values[1])*identity.randf_range(.83,1.12)
	var ring_amp := float(values[2])*identity.randf_range(.76,1.20)
	var grain_amp := float(values[3])*identity.randf_range(.81,1.16)
	var filter := float(values[4])*identity.randf_range(.85,1.12)
	var mass := float(values[5])*identity.randf_range(.8,1.12)
	var delay := float(values[6])*rng.randf_range(.83,1.17)
	var granular := family in [&"dry_earth",&"leaves",&"snow",&"paving",&"cobble",&"brick",&"lava"]
	var sticky := family==&"wet_earth"
	var gloss := family in [&"glass",&"metal",&"copper",&"ice"]
	var duration := .19 + minf(.075,resonance*.62) + (.018 if climb else 0.0)
	var count := roundi(float(RATE)*duration)
	var onset := .0025 if climb else .0012
	var pressure := .010 if climb else .007
	var movement := clampf(delay+.024 if climb else delay,.032,.11)
	var scratch_tail := .033 if climb else .019
	var fat := mass*(.55 if climb else 1.0)
	var fine := grain_amp*(1.30 if climb else 1.0)
	var ring_timbre := identity.randf_range(1.54,2.43)
	var drift := identity.randf_range(.61,.85)
	var body_hz := hz*(.72 if climb else .37)
	if landing:
		body_hz = clampf(hz*.29,42.0,106.0)
		movement = .030 + delay*.28
		pressure = .012
		scratch_tail = .025
	var wave := PackedByteArray()
	wave.resize(count*2)
	var smooth := 0.0
	var slow := 0.0
	var bright := 0.0
	var granule := 0.0
	var previous := 0.0
	for i in count:
		var t := float(i)/RATE
		var noise := rng.randf_range(-1.0,1.0)
		smooth += (noise-smooth)*filter
		slow += (smooth-slow)*.063
		bright += (noise-bright)*.71
		var brushed := (smooth-slow)*1.28
		var crack := bright-smooth
		var attack := _burst(t,onset,pressure)
		var body := _burst(t,.006,.025 if not sticky else .044)
		var slip := t-movement
		var grip := _burst(slip,.006 if climb else .003,scratch_tail if not sticky else .049)
		var secondary := _burst(slip-.022,.003,.009)
		if granular:
			# Particle packets are only audible during the tread or contact, not an electronic tail.
			if rng.randf()<.017:
				granule += rng.randf_range(.08,.47)
			granule *= .94
			brushed *= .78 + minf(.87,granule)
		var low_impact := (sin(TAU*t*body_hz)*.57+slow*.68)*body*fat
		if landing:
			# Near-simultaneous feet and a deeper weight transfer, not another walk.
			var weight := _burst(t,.003,.036) + .46*_burst(t-movement,.002,.023)
			low_impact = weight*(sin(TAU*t*body_hz)*.64+slow*.55)*mass
		var scrape_noise := brushed*(attack*.85+grip*.94+secondary*.27)*fine
		var edge := crack*(attack*.35+secondary*.24)*(.42 if gloss else .18)
		var ring := ring_amp*(sin(TAU*hz*t)*.64 + sin(TAU*t*hz*ring_timbre)*.25) * _burst(t,.002,resonance)
		if climb:
			ring += ring_amp*.43*sin(TAU*hz*drift*slip)*_burst(slip,.003,resonance*.66)
		if sticky:
			low_impact += .27*sin(TAU*(hz*.68+slip*174.0)*slip)*grip + brushed*secondary*.15
		var y := clampf((low_impact+scrape_noise+edge+ring) * (1.0-smoothstep(duration-.031,duration,t)),-.90,.90)
		var decorrelated := y-previous*.062
		previous = y
		wave.encode_s16(i*2,roundi(clampf(decorrelated,-.93,.93)*32767.0))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.stereo = false
	clip.data = wave
	return clip
