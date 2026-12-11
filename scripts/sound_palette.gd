extends RefCounted
## Original sound recipes: shaped air shocks, resonant materials, moving fabric
## and mechanical layers. Small, deterministic mono clips, cached on demand.
const RATE := 24000
# Baked, original short broadband membrane rustle: no tone or timed loop.
const WING_RUSTLE: AudioStreamWAV = preload("res://audio/ambience/basin_wing_rustle.res")
const LENGTH := {
	&"scatter": .24, &"automatic": .13, &"pistol": .185, &"long": .32,
	&"minigun": .115, &"rocket": .49, &"blast": .66, &"blade": .22, &"swing": .22,
	&"reload": .19, &"equip": .21, &"seat": .11, &"shell_seat": .11,
	&"close_action": .14, &"pump": .27, &"overheat": .47, &"charge": .49,
	&"close_impact": .22, &"critical": .29, &"wound": .34, &"rung": .28, &"wall_grip": .19,
	&"stone": .17, &"grit": .23, &"metal": .24, &"land": .29, &"wade": .26, &"swim_stroke": .32,
	&"tell": .42, &"hostile": .32, &"hit_metal": .32, &"hit_grit": .23,
	&"hit_stone": .24, &"hit_panel": .27, &"hit_body": .17, &"menu": .13,
	&"dummy_power_down": .35, &"remnant_power_down": .42, &"lift_arrived": .30, &"lift_latch": .16,
	&"crown_switch": .18, &"crown_station": .39,
}
# Ordered so the first local shots, common footfalls, and impacts are
# already cached by deployment, without building the bank on one frame.
const WARM_CUES: Array[StringName] = [
	&"menu",&"scatter",&"automatic",&"pistol",&"long",&"stone",&"metal",&"grit",
	&"hit_stone",&"hit_metal",&"hit_grit",&"hit_panel",&"hit_body",&"tell",&"hostile",
	&"land",&"equip",&"reload",&"seat",&"shell_seat",&"close_action",&"pump",
	&"critical",&"wound",&"blade",&"swing",&"blast",&"charge",&"overheat",&"minigun",
	&"rocket",&"rung",&"wall_grip",&"dummy_power_down",&"remnant_power_down",&"lift_arrived",&"crown_switch",&"crown_station",
]
static var _clips: Dictionary = {}

static func when(t: float, at: float, attack: float, tail: float) -> float:
	var age := t-at
	return 0.0 if age<=0.0 else minf(age/attack,1.0)*exp(-age/tail)

static func sweep(t: float, hz: float, change: float) -> float:
	return sin(TAU*t*(hz+change*t))

static func chime(t: float, at: float, hz: float, tail: float) -> float:
	return when(t,at,.0025,tail)*(sin(TAU*hz*(t-at)) + .28*sin(TAU*hz*1.496*(t-at)))

# A short, bipolar pressure crack with a hard leading edge and return to zero.
# Echoes reuse the transient shape at their own width, not a hiss envelope.
static func pressure_crack(age: float, width: float) -> float:
	if age<=0.0 or age>=width:
		return 0.0
	var p := age/width
	if p<.08:
		return p/.08
	if p<.75:
		return lerpf(1.0,-.46,(p-.08)/.67)
	return -.46*(1.0-p)/.25

# Farline is one acoustic event: an asymmetric muzzle transient, a rapidly
# damped stock/action response, then one diffuse space tail. No oscillators,
# swept tones or repeated pitched notes anywhere in this clip.
static func _report_peak(value: float) -> float:
	# Give reports a firm ceiling without a flattened, repeated hard-clip peak.
	var magnitude := absf(value)
	if magnitude <= .70:
		return value
	return signf(value)*(.70+.24*(1.0-exp(-(magnitude-.70)/.24)))

static func _rifle_report(take: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 314964 + take*1873
	var count := roundi(RATE*float(LENGTH[&"long"]))
	var direct := PackedFloat32Array()
	direct.resize(roundi(RATE*.075))
	var near := 0.0
	var slow := 0.0
	var middle := 0.0
	var fast := 0.0
	for i in direct.size():
		var t := float(i)/RATE
		var n := rng.randf_range(-1.0,1.0)
		near += (n-near)*.072
		slow += (near-slow)*.064
		middle += (n-middle)*.28
		fast += (n-fast)*.61
		var shock := pressure_crack(t,.00083)*.87-pressure_crack(t-.00031,.00176)*.34
		shock += pressure_crack(t-.00142,.00054)*.31
		var body := pressure_crack(t-.0013,.0069)*.66-pressure_crack(t-.0051,.011)*.29
		body += (near-slow)*when(t,.005,.0015,.009)*.83
		var air := (fast-middle)*when(t,.0005,.0003,.0025)*.36
		var action := pressure_crack(t-.018,.00092)*.19-pressure_crack(t-.0203,.00112)*.14
		action += (middle-near)*when(t,.016,.001,.0037)*.33
		direct[i] = shock*1.28+body+air*1.14+action
	var output := PackedFloat32Array()
	output.resize(count)
	for i in direct.size():
		output[i] = direct[i]
	# Dense, irregular overlapping taps with different polarity and bandwidth.
	# No pair of conspicuous echoes, no period, no repeated high-frequency crack.
	for k in 35:
		var sec := .015 + pow(float(k)/34.0,1.33)*.19 + rng.randf_range(-.002,.004)
		var start := int(float(RATE)*sec)
		var gain := rng.randf_range(.32,.88)*.26*exp(-sec*14.0)
		if k%3==1:
			gain = -gain
		var lowpass := 0.0
		var cushion := 0.022 + rng.randf()*0.07
		var cap := mini(direct.size(),count-start)
		for i in cap:
			lowpass += (direct[i]-lowpass)*cushion
			output[start+i] += lowpass*gain
	var bytes := PackedByteArray()
	bytes.resize(count*2)
	for i in count:
		var t := float(i)/RATE
		# Keep the opening crack untouched; fill in the brief low body directly
		# behind it instead of raising the whole report or its reflection tail.
		var body_emphasis := 1.0 + .55*smoothstep(.003,.008,t)*(1.0-smoothstep(.020,.034,t))
		var value := output[i]*body_emphasis*minf(t*4000.0,1.0)*(1.0-smoothstep(.25,.32,t))
		bytes.encode_s16(i*2,roundi(_report_peak(value)*32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	return wav

static func sample(cue: StringName, take: int=0) -> AudioStreamWAV:
	if cue==&"wing_rustle":
		return WING_RUSTLE
	if not LENGTH.has(cue):
		return null
	var key := "%s:%d" % [cue,take]
	if _clips.has(key):
		return _clips[key]
	if cue==&"long":
		var rifle := _rifle_report(take)
		_clips[key] = rifle
		return rifle
	var rng := RandomNumberGenerator.new()
	rng.seed = 494363 + 33883*take + absi(String(cue).hash())
	var duration: float = LENGTH[cue]
	var count := roundi(RATE*duration)
	var data := PackedByteArray()
	data.resize(count*2)
	var slow := 0.0
	var lower := 0.0
	var middle := 0.0
	var fast := 0.0
	var shift := float(take)*2.8
	var close_report := cue==&"scatter" or cue==&"pistol"
	for i in count:
		var t := float(i)/RATE
		var raw := rng.randf_range(-1.0,1.0)
		slow += (raw-slow)*.029
		lower += (raw-lower)*.105
		middle += (raw-middle)*.29
		fast += (raw-fast)*.63
		var warm := (lower-slow)*2.5
		var air := fast-lower
		var snap := raw-fast
		var out := 0.0
		match cue:
			&"scatter":
				# A short broad slam, not a second bang or a long bass note.
				out = .82*sweep(t,67.0+shift,-55.0)*when(t,0.0,.005,.043)
				out += .38*sweep(t,129.0+shift,-157.0)*when(t,.002,.003,.033)
				out += .19*sweep(t,216.0,-375.0)*when(t,.001,.002,.019)
				var bite := pressure_crack(t,.00175)-.37*pressure_crack(t-.00082,.00205)
				out += bite*.44 + pressure_crack(t,.0076)*.34
				out += (warm*.30 + air*.12)*when(t,0.0,.00048,.0033)
				out += (lower-slow)*.46*when(t,.005,.003,.016)
				out += sweep(t-.058,81.0,-98.0)*when(t,.058,.006,.031)*.12
			&"automatic":
				# Hard narrow rifle bark: very fast crack and short metal cycling, no bloom.
				out = (air*.81+snap*.53)*when(t,0.0,.0004,.015)+warm*.46*when(t,.002,.001,.023)
				out += sweep(t,224.0+shift,-460.0)*when(t,0.0,.0015,.017)*.26
				# Retain the bright opening, with a compact low-mid punch in
				# the first 20 ms rather than a lingering pitched ring.
				out += (lower-slow)*.62*when(t,.004,.001,.014)
				out += chime(t,.023,1180.0+shift*11.0,.010)*.065+snap*.22*when(t,.043,.0006,.007)
			&"pistol":
				# A single cinematic crack, a chesty body, and a fast diffuse decay.
				# Controls stay on the ordinary effects bus, not a separate loudness path.
				out = .80*pressure_crack(t,.0031) + (.82*air+.45*snap)*when(t,0.0,.0004,.007)
				out += .64*sweep(t,123.0+shift,-330.0)*when(t,.001,.0016,.025)
				out += .47*warm*when(t,.002,.002,.023) + .20*middle*when(t,.011,.004,.032)
				out += .22*pressure_crack(t-.002,.0085)
				# One short, softened reply: the second hard pulse read like a
				# separate padded hit rather than the decay of the same shot.
				out += .13*pressure_crack(t-.027,.0057)
				out += .035*warm*when(t,.042,.003,.020)
				out += (air*.13+warm*.16)*when(t,.039,.009,.039)
				out *= 1.0-.30*smoothstep(.035,.047,t)
			&"minigun":
				out = (air*.66+snap*.59)*when(t,0.0,.0004,.019)
				out += sweep(t,276.0+shift,-1080.0)*when(t,.004,.001,.023)*.32
				out += chime(t,.027,1810.0+shift*3.0,.017)*.10 + warm*.52*when(t,.016,.005,.025)
			&"rocket":
				out = warm*.67*when(t,0.0,.008,.12)+sweep(t,96.0,760.0)*when(t,.017,.024,.095)*.29
				out += air*.67*when(t,.024,.041,.103) + air*.24*when(t,.17,.041,.081)
			&"blast":
				out = sweep(t,49.0,-19.0)*when(t,0.0,.006,.14)*.63+(warm*.73+air*.27)*when(t,0.0,.003,.16)
				out += air*.48*when(t,.011,.003,.033)
				out += (warm*.57+snap*.22)*when(t,.126,.012,.097)*(.68+.32*sin(TAU*23.0*t))
				out += air*.26*when(t,.284,.015,.13)
			&"blade":
				out = (warm*.68+air*.25)*when(t,.01,.002,.051)+sweep(t,99.0,-119.0)*when(t,.014,.003,.05)*.55
				out += snap*.23*when(t,.007,.002,.007)+warm*.42*when(t,.079,.011,.046)
			&"swing":
				var p := t/duration
				out = (warm*.50+air*.92)*pow(sin(PI*p),3.0)*(.75+.25*sin(TAU*17.0*t))
			&"reload":
				out = air*.35*when(t,0.0,.01,.075)+snap*.48*when(t,.016,.001,.009)
				out += chime(t,.031,653.0,.018)*.23+chime(t,.061,1132.0,.026)*.09+warm*.42*when(t,.095,.01,.032)
			&"equip":
				out = (warm*.46+air*.76)*when(t,0.0,.035,.056) + warm*.60*when(t,.088,.01,.033)
				out += snap*.37*when(t,.134,.001,.013)+chime(t,.132,958.0,.019)*.064
			&"seat":
				out = (snap*.64+warm*.58)*when(t,.013,.001,.014)
				out += chime(t,.014,526.0,.028)*.24+chime(t,.046,1040.0,.019)*.071
			&"shell_seat":
				out = air*.36*when(t,0.0,.012,.05)+snap*.82*when(t,.035,.0006,.01)
				out += chime(t,.035,1515.0,.028)*.17
			&"close_action":
				out = air*.44*when(t,0.0,.007,.034)+warm*.49*when(t,.027,.002,.028)+snap*.52*when(t,.025,.001,.012)
				out += chime(t,.027,371.0,.029)*.28 + chime(t,.049,878.0,.035)*.114
			&"pump":
				# Two separate mechanical hard stops around a short sliding scrape.
				out = pressure_crack(t-.011,.006)*.28 + chime(t,.014,397.0,.035)*.34
				out += air*.26*when(t,.029,.015,.041)*(.65+.35*sin(TAU*84.0*t))
				out += chime(t,.068,787.0,.025)*.14 + warm*.31*when(t,.074,.005,.029)
				out += pressure_crack(t-.144,.004)*.41 + chime(t,.146,676.0,.041)*.28
				out += sweep(t-.152,180.0,-460.0)*when(t,.152,.002,.039)*.28
			&"overheat":
				out = air*(.92+.08*sin(TAU*33.0*t))*when(t,0.0,.025,.16)
				out += sweep(t,1210.0,-1470.0)*when(t,.043,.043,.11)*.16+warm*.24*when(t,.239,.038,.092)
			&"charge":
				out = (sweep(t,164.0,344.0)+sweep(t,243.0,521.0)*.38)*when(t,0.0,.19,.17)*.40
				out += air*.27*when(t,.143,.125,.097)+chime(t,.28,859.0,.104)*.24+chime(t,.331,1321.0,.085)*.10
			&"close_impact", &"hit_body":
				var weight := .66 if cue==&"close_impact" else .40
				out = sweep(t,112.0+shift,-150.0)*when(t,0.0,.005,.053)*weight+warm*.73*when(t,0.0,.002,.061)
				out += air*.27*when(t,.035,.003,.021)
			&"critical":
				out = chime(t,0.0,630.0,.084)*.35+chime(t,.04,1012.0,.069)*.23+air*.49*when(t,0.0,.001,.014)
				out += chime(t,.088,1484.0,.049)*.105
			&"wound":
				out = sweep(t,95.0,-78.0)*when(t,0.0,.011,.105)*.61+warm*.41*when(t,.028,.018,.09)
				out += sweep(t-.106,75.0,-67.0)*when(t,.106,.014,.066)*.30
			&"rung":
				out = (warm*.60+snap*.31)*when(t,0.0,.002,.043) + chime(t,.005,420.0,.078)*.31
				out += chime(t,.008,1147.0,.059)*.14+chime(t,.039,853.0,.060)*.08
			&"wall_grip":
				out = (warm*.59+air*.72)*when(t,0.0,.034,.048)+air*.58*when(t,.075,.011,.044)
			&"stone":
				out = sweep(t,103.0+shift,-71.0)*when(t,0.0,.004,.037)*.45+warm*.62*when(t,0.0,.002,.034)
				out += air*.56*when(t,.036+shift*.001,.010,.038)+warm*.14*when(t,.074,.003,.028)
			&"metal":
				out = warm*.48*when(t,0.0,.002,.044)+chime(t,0.0,144.0+shift,.060)*.43
				out += chime(t,.004,611.0+shift*7.0,.09)*.21+chime(t,.008,1140.0+shift*9.0,.071)*.12
				out += air*.46*when(t,.047+shift*.001,.004,.048)
			&"grit":
				out = sweep(t,77.0+shift,-70.0)*when(t,0.0,.009,.051)*.26+warm*.62*when(t,0.0,.007,.066)
				for j in 5:
					var at := .022+float(j)*.028+(shift*.001 if j%2==0 else 0.0)
					out += (air*.62+snap*.19)*when(t,at,.003,.012)*(.86-.12*float(j))
			&"wade":
				# Soft displaced water followed by several short, randomized drops.
				out = (warm*.70+air*.48)*when(t,.002,.010,.045)
				out += (lower-slow)*when(t,.044,.022,.068)*.78
				for drop in 4:
					var start := .028+float(drop)*.033+shift*.0008
					out += (air*.55+snap*.25)*when(t,start,.003,.011)*(.75-.13*float(drop))
			&"swim_stroke":
				# A gloved hand draws a soft sheet of water back, then lifts
				# with lighter beads. No hard boot impact or musical pitch.
				out = (warm*.83+air*.75)*when(t,.001,.013,.035)
				out += (lower-slow)*when(t,.028,.030,.079)*1.34
				out += (middle-lower)*when(t,.053,.028,.053)*.80
				for drop in 5:
					var start := .063+float(drop)*.029+shift*.0012*cos(float(drop)*2.1)
					out += (air*.87+snap*.26)*when(t,start,.004,.012)*(.9-.14*float(drop))
			&"land":
				out = sweep(t,68.0,-62.0)*when(t,0.0,.007,.077)*.58+warm*.61*when(t,.005,.007,.073)
				if take==1:
					out += chime(t,.007,259.0,.114)*.31+chime(t,.032,671.0,.078)*.17
				elif take==2:
					out += air*.64*when(t,.023,.025,.054)+snap*.29*when(t,.113,.004,.027)
				else:
					out += sweep(t-.043,104.0,-81.0)*when(t,.043,.005,.062)*.23+air*.23*when(t,.062,.008,.054)
			&"dummy_power_down":
				# Short housing rattle, then a soft, dry contact as the rig settles.
				out = (warm*.56+snap*.22)*when(t,0.0,.008,.052)
				out += chime(t,.012,242.0,.057)*.17+chime(t,.074,516.0,.036)*.11
				out += (warm*.29+air*.31)*when(t,.115,.003,.037)
				out += fast*.24*when(t,.188,.011,.054)
			&"remnant_power_down":
				# A descending motor hum dissolves into a ragged, airy tail.
				out = sweep(t,121.0,-140.0)*when(t,0.0,.013,.101)*.34
				out += (lower-slow)*.39*when(t,.046,.023,.095)
				out += (air*.59+snap*.12)*when(t,.023,.035,.093)
				out += air*.18*when(t,.167,.019,.041)
			&"crown_switch":
				out = (air*.26+snap*.40)*when(t,.004,.002,.025)
				out += .27*chime(t,.016,330.0,.035)+.12*chime(t,.073,440.0,.027)
			&"crown_station":
				out = (warm*.40+snap*.18)*when(t,.004,.004,.053)
				out += .27*chime(t,.023,392.0,.062)+.24*chime(t,.110,523.25,.079)
				out += .17*chime(t,.189,659.25,.061)
			&"lift_arrived":
				out = .31*chime(t,.015,523.25,.065)+.22*chime(t,.115,659.25,.076)
			&"lift_latch":
				# A damped mechanical catch, separate from the arrival chime.
				out = (warm*.54+air*.24+snap*.17)*when(t,.004,.002,.027)
				out += sweep(t,148.0,-340.0)*when(t,.008,.007,.038)*.36
				out += (lower-slow)*when(t,.036,.006,.023)*.38
			&"tell":
				out = (sweep(t,282.0,637.0)+sweep(t,414.0,960.0)*.38)*when(t,.0,.054,.22)*.30
				out *= .71+.29*sin(TAU*(10.0+44.0*t)*t)
				out += air*.31*when(t,.076,.14,.1)
			&"hostile":
				out = (sweep(t,459.0,-760.0) + .38*sweep(t,741.0,-1230.0))*when(t,0.0,.002,.062)*.34
				out += air*.66*when(t,.004,.003,.028)+warm*.40*when(t,.018,.006,.073)
			&"hit_metal":
				out = snap*.57*when(t,0.0,.001,.011)+chime(t,.001,1429.0+shift*12.0,.094)*.39
				out += chime(t,.021,2410.0,.078)*.14+chime(t,.031,425.0,.082)*.16
			&"hit_stone", &"hit_panel":
				var panel := cue==&"hit_panel"
				out = snap*(.87 if panel else .62)*when(t,0.0,.001,.017)+warm*.59*when(t,0.0,.003,.029)
				out += air*.35*when(t,.032,.001,.019)+snap*.31*when(t,.067,.003,.017)
				if panel:
					out += chime(t,.004,528.0,.048)*.27+warm*.53*when(t,.096,.004,.034)
			&"hit_grit":
				out = warm*.63*when(t,0.0,.006,.051)+air*.77*when(t,.014,.011,.046)
				out += snap*.26*when(t,.063,.004,.021)+air*.27*when(t,.106,.007,.030)
			&"menu":
				out = chime(t,0.0,588.0,.056)*.48+chime(t,.019,933.0,.049)*.23
		var fade := minf(t*1400.0,1.0)*(1.0-smoothstep(duration-.025,duration,t))
		# Keep unrelated cues, especially Gridline, byte-for-byte identical.
		var peak := _report_peak(out*fade) if close_report else clampf(out*fade,-.94,.94)
		data.encode_s16(i*2,roundi(32767.0*peak))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	_clips[key] = wav
	return wav
