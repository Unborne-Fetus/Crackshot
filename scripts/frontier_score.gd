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
const RIDING := ["iron_horse_overdrive", "switchback_express", "headlamp_serenade"]
const SPECIAL := {Mood.FIGHT: "red_dust_reckoning"}
const BLEND := 4.0
const LEVEL_DB := -4.0 # Leave headroom for equal-power crossfades.
# Integrated loudness (BS.1770, FFmpeg audit 47760332862). Original
# masters remain untouched. Attenuate loud cues; never boost quiet ones.
const TARGET_LUFS := -19.0
const TRACK_LUFS := {
	"a_lantern_for_ghostlight": -16.36,
	"a_letter_from_abajo": -17.10,
	"a_match_in_the_canyon": -16.76,
	"a_spur_in_the_dark": -18.61,
	"bell_at_san_lucero": -16.49,
	"boots_on_the_boardwalk": -17.81,
	"copper_mile": -17.51,
	"coyote_at_the_switchback": -16.03,
	"crossing_the_alkali": -17.47,
	"ferrymans_waltz": -15.54,
	"headlamp_serenade": -14.95,
	"home_by_the_north_star": -14.79,
	"iron_horse_overdrive": -18.88,
	"judgment_at_shale_pass": -16.18,
	"last_light_at_breakbeam": -17.55,
	"meridian_daybreak": -15.23,
	"noonday_stage": -17.65,
	"one_empty_saddle": -15.25,
	"prairie_post_at_midnight": -17.01,
	"red_dust_reckoning": -17.09,
	"seven_miles_of_sun": -16.32,
	"spurs_in_the_rain": -17.04,
	"sunday_at_the_dry_well": -16.72,
	"switchback_express": -17.06,
	"the_fiddlers_fare": -16.28,
	"the_hanging_valley": -17.78,
	"the_long_way_to_meridian": -17.82,
	"the_mesquite_dance": -16.49,
	"the_salt_wire": -17.46,
	"the_widows_lantern": -17.29,
	"three_coins_for_the_ferry": -15.76,
	"under_the_water_tower": -19.08,
	"wire_over_arroyo": -18.49,
}
var track_trim_db := [0.0, 0.0]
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
	return AMBIENT.size()+RIDING.size()+1

static func manual_title(index: int) -> String:
	if index<0 or index>=manual_track_count():
		return ""
	if index<AMBIENT.size():
		return AMBIENT[index]
	index-=AMBIENT.size()
	if index<RIDING.size():
		return RIDING[index]
	return SPECIAL[Mood.FIGHT]

static func track_attenuation(title: String) -> float:
	return minf(0.0,TARGET_LUFS-float(TRACK_LUFS.get(title,TARGET_LUFS)))

func direct(enabled: bool, mood: Mood, title: String = "") -> void:
	audible = enabled
	desired = mood
	requested_title = title

func _process(delta: float) -> void:
	var fading := active >= 0 and float(gains[1-active]) > 0.0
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
			_start(next)
	for i in voices.size():
		var target := 1.0 if audible and i == active else 0.0
		gains[i] = move_toward(gains[i], target, delta/BLEND)
		var level := maxf(LEVEL_DB-80.0, LEVEL_DB + float(track_trim_db[i]) + linear_to_db(maxf(.0001, sin(float(gains[i])*PI*.5))))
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
			_last_ambient=_draw_track(AMBIENT,_ambient_bag,_last_ambient)
			return _last_ambient
		Mood.RIDE:
			_last_riding=_draw_track(RIDING,_riding_bag,_last_riding)
			return _last_riding
		_: return SPECIAL[mood]

func _start(mood: Mood) -> void:
	var title := _next_score_title(mood) if requested_title.is_empty() else requested_title
	var stream := load("res://audio/frontier_score/%s.ogg" % title) as AudioStreamOggVorbis
	if stream == null:
		return
	# When a fade is interrupted, active can be -1 while the previous
	# outgoing voice is still audible. Select the quieter (free) slot
	# rather than unconditionally replacing voice zero.
	if active < 0:
		active = 0 if float(gains[0])<=float(gains[1]) else 1
	else:
		active = 1-active
	current = mood
	active_manual_title = requested_title
	track_trim_db[active] = track_attenuation(title)
	voices[active].stream = stream
	voices[active].volume_db = -80
	voices[active].play()
