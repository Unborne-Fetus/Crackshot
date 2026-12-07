extends Node
## Two compressed streams overlap at phrase endings and gameplay changes.
enum Mood { ROAM, RIDE, FIGHT }
const AMBIENT := [
	"meridian_daybreak", "the_salt_wire", "a_lantern_for_ghostlight", "copper_mile",
	"under_the_water_tower", "ferrymans_waltz", "last_light_at_breakbeam", "the_long_way_to_meridian",
	"seven_miles_of_sun",
	"the_widows_lantern",
	"wire_over_arroyo",
	"a_letter_from_abajo",
	"the_fiddlers_fare",
	"sunday_at_the_dry_well",
	"coyote_at_the_switchback",
	"three_coins_for_the_ferry",
	"boots_on_the_boardwalk",
	"the_hanging_valley",
	"crossing_the_alkali",
	"spurs_in_the_rain",
	"bell_at_san_lucero",
	"noonday_stage",
	"one_empty_saddle",
	"judgment_at_shale_pass",
	"the_mesquite_dance",
	"a_match_in_the_canyon",
	"prairie_post_at_midnight",
	"home_by_the_north_star"
]
const EXTRA_AMBIENT := ["a_spur_in_the_dark"]
const ROAM_POOL := AMBIENT + EXTRA_AMBIENT
const RIDING := ["iron_horse_overdrive", "switchback_express", "headlamp_serenade"]
const SPECIAL := {Mood.FIGHT: "red_dust_reckoning"}
# Jukebox requests only. Never enter either automatic shuffle bag.
const FULL_BAND := "house_of_the_rising_sun_full_band"
const MANUAL_ONLY := ["house_of_the_rising_sun", FULL_BAND]
const BLEND := 4.0
const LEVEL_DB := -4.0 # Leave headroom for equal-power crossfades.
const SOFT_SCORE_BUS := &"FrontierScoreSoft"
const SOFT_SCORE_TITLES := ["iron_horse_overdrive", "wire_over_arroyo", "the_salt_wire"]
# Decoded integrated loudness measured in focused CI 47840656611.
# Correct 65% of the deviation from -29 LUFS, capped at +/-3 dB.
# Static gain retains phrase dynamics and leaves manual-only tracks untouched.
const ORIGINAL_LUFS := {
	"bell_at_san_lucero": -24.82,
	"red_dust_reckoning": -25.07,
	"judgment_at_shale_pass": -25.56,
	"home_by_the_north_star": -25.79,
	"last_light_at_breakbeam": -26.08,
	"ferrymans_waltz": -27.58,
	"a_letter_from_abajo": -27.61,
	"noonday_stage": -27.63,
	"switchback_express": -27.67,
	"the_widows_lantern": -27.73,
	"prairie_post_at_midnight": -27.77,
	"a_lantern_for_ghostlight": -27.78,
	"the_hanging_valley": -27.98,
	"the_fiddlers_fare": -28.03,
	"meridian_daybreak": -28.78,
	"three_coins_for_the_ferry": -29.01,
	"headlamp_serenade": -29.18,
	"the_long_way_to_meridian": -29.42,
	"seven_miles_of_sun": -29.54,
	"crossing_the_alkali": -29.55,
	"coyote_at_the_switchback": -29.59,
	"the_salt_wire": -29.64,
	"iron_horse_overdrive": -29.90,
	"under_the_water_tower": -29.96,
	"sunday_at_the_dry_well": -30.52,
	"one_empty_saddle": -30.63,
	"wire_over_arroyo": -31.12,
	"a_match_in_the_canyon": -31.25,
	"spurs_in_the_rain": -31.41,
	"the_mesquite_dance": -31.53,
	"a_spur_in_the_dark": -32.62,
	"boots_on_the_boardwalk": -32.97,
	"copper_mile": -33.28,
}
var voice_trim_db := [0.0, 0.0]
var voices: Array[AudioStreamPlayer] = []
var gains := [0.0, 0.0]
var active := -1
var _ambient_bag: Array[String] = []
var _riding_bag: Array[String] = []
var _last_ambient := ""
var _last_riding := ""
var _score_rng := RandomNumberGenerator.new()
var current := Mood.ROAM
var release_hold := 0.0
var audible := false
var desired := Mood.ROAM
var requested_title := ""
var active_manual_title := ""

func _ready() -> void:
	_score_rng.randomize()
	for i in 2:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Music"
		voice.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		voice.volume_db = -80
		add_child(voice)
		voices.append(voice)

static func manual_track_count() -> int:
	return AMBIENT.size()+RIDING.size()+1+MANUAL_ONLY.size()+EXTRA_AMBIENT.size()

static func manual_title(index: int) -> String:
	if index<0 or index>=manual_track_count():
		return ""
	if index<AMBIENT.size():
		return AMBIENT[index]
	index-=AMBIENT.size()
	if index<RIDING.size():
		return RIDING[index]
	index-=RIDING.size()
	if index==0:
		return SPECIAL[Mood.FIGHT]
	index-=1
	if index==0:
		return MANUAL_ONLY[0]
	# Preserve the original manual row, then the restored ambient rows, then
	# append any new manual-only recordings without renumbering saved choices.
	if index<=EXTRA_AMBIENT.size():
		return EXTRA_AMBIENT[index-1]
	return MANUAL_ONLY[index-EXTRA_AMBIENT.size()]

static func manual_display_title(index: int) -> String:
	var title := manual_title(index)
	if title==FULL_BAND:
		return "House of the Rising Sun (Full Electric Band)"
	return "House of the Rising Sun (Instrumental)" if title=="house_of_the_rising_sun" else title.capitalize()

static func recording_path(title: String) -> String:
	if title==FULL_BAND:
		return "res://audio/jukebox/house_of_the_rising_sun_full_band.ogg"
	return "res://audio/frontier_score/%s.ogg" % title

static func track_trim_db(title: String) -> float:
	if not ORIGINAL_LUFS.has(title):
		return 0.0
	return snappedf(clampf((-29.0-float(ORIGINAL_LUFS[title]))*.65,-3.0,3.0),.1)

func direct(enabled: bool, mood: Mood, title: String = "") -> void:
	audible = enabled
	desired = mood
	requested_title = title

func _process(delta: float) -> void:
	# A naturally ended or interrupted stream cannot contribute to the
	# overlap. Drop its stale envelope before deciding whether a new
	# request must wait for the other voice.
	for i in voices.size():
		if not voices[i].playing and gains[i] > 0.0:
			gains[i] = 0.0
		if i != active and not voices[i].playing and voices[i].stream != null:
			voices[i].stream = null
	var active_stopped := active >= 0 and not voices[active].playing
	# A stopped incoming lane is reusable even while the outgoing voice
	# still has a live envelope. Do not evict that audible outgoing voice.
	var fading := active >= 0 and not active_stopped and float(gains[1-active]) > 0.0
	if current == Mood.RIDE:
		release_hold = 0.0
	elif desired >= current:
		release_hold = 4.0
	else:
		release_hold = maxf(0.0, release_hold-delta)
	var next := desired if release_hold <= 0.0 or desired >= current else current
	if audible and not fading:
		var ending := active < 0
		if active >= 0:
			var voice := voices[active]
			ending = not voice.playing or voice.stream.get_length()-voice.get_playback_position() <= BLEND
		if ending or active_manual_title!=requested_title or (requested_title.is_empty() and current!=next):
			_start(next, active_stopped)
	for i in voices.size():
		var target := 1.0 if audible and i == active and voices[i].playing else 0.0
		gains[i] = move_toward(gains[i], target, delta/BLEND)
		var level := LEVEL_DB + float(voice_trim_db[i]) + linear_to_db(maxf(.0001, sin(float(gains[i])*PI*.5)))
		# Stable gain requires no repeated mixer update. Release only a fully
		# silent, non-target voice; retain both resources throughout crossfades.
		if not is_equal_approx(voices[i].volume_db,level):
			voices[i].volume_db = level
		if gains[i] == 0.0 and target == 0.0:
			if voices[i].playing:
				voices[i].stop()
			if voices[i].stream!=null:
				voices[i].stream=null
	if not audible and active >= 0 and gains[active] == 0.0:
		active = -1

# Shuffle bags ensure every original score track is heard once per
# cycle and prevent immediate repeats at the boundary of two cycles.
func _draw_track(pool: Array,bag: Array[String],previous: String) -> String:
	if bag.is_empty():
		bag.assign(pool)
		for i in range(bag.size()-1,0,-1):
			var j := _score_rng.randi_range(0,i)
			var value := bag[i]
			bag[i]=bag[j]
			bag[j]=value
		if bag.size()>1 and bag[-1]==previous:
			var j := _score_rng.randi_range(0,bag.size()-2)
			var value := bag[j]
			bag[j]=bag[-1]
			bag[-1]=value
	return bag.pop_back()

func _next_score_title(mood: Mood) -> String:
	match mood:
		Mood.ROAM:
			_last_ambient=_draw_track(ROAM_POOL,_ambient_bag,_last_ambient)
			return _last_ambient
		Mood.RIDE:
			_last_riding=_draw_track(RIDING,_riding_bag,_last_riding)
			return _last_riding
		_: return SPECIAL[mood]

# Treat only the three bright originals. The second audio voice keeps
# its old path through the crossfade, and the Music slider still owns both.
static func _bus_for_title(title: String) -> StringName:
	if title not in SOFT_SCORE_TITLES:
		return &"Music"
	if AudioServer.get_bus_index(SOFT_SCORE_BUS)<0:
		var index := AudioServer.get_bus_count()
		AudioServer.add_bus()
		AudioServer.set_bus_name(index,SOFT_SCORE_BUS)
		AudioServer.set_bus_send(index,&"Music")
		var deharsh := AudioEffectEQ10.new()
		deharsh.set_band_gain_db(7,-4.0) # 4 kHz.
		AudioServer.add_bus_effect(index,deharsh)
	return SOFT_SCORE_BUS

func _start(mood: Mood, reuse_active: bool = false) -> void:
	var title := _next_score_title(mood) if requested_title.is_empty() else requested_title
	var stream := load(recording_path(title)) as AudioStreamOggVorbis
	if stream == null:
		return
	if active < 0:
		active = 0 if float(gains[0])<=float(gains[1]) else 1
	elif not reuse_active:
		active = 1-active
	current = mood
	active_manual_title = requested_title
	voice_trim_db[active]=track_trim_db(title)
	voices[active].bus = _bus_for_title(title)
	voices[active].stream = stream
	voices[active].volume_db = -80
	voices[active].play()
