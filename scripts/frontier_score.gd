extends Node
## Two compressed streams overlap at phrase endings and gameplay changes.
enum Mood { ROAM, RIDE, SEARCH, FIGHT }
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
const SPECIAL := {Mood.SEARCH: "a_spur_in_the_dark", Mood.FIGHT: "red_dust_reckoning"}
const BLEND := 4.0
const LEVEL_DB := -14.0
var voices: Array[AudioStreamPlayer] = []
var gains := [0.0, 0.0]
var active := -1
var ambient_index := 0
var riding_index := 0
var current := Mood.ROAM
var release_hold := 0.0
var audible := false
var desired := Mood.ROAM

func _ready() -> void:
	for i in 2:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"Music"
		voice.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		voice.volume_db = -80
		add_child(voice)
		voices.append(voice)

func direct(enabled: bool, mood: Mood) -> void:
	audible = enabled
	desired = mood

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
		if ending or current != next:
			_start(next)
	for i in voices.size():
		var target := 1.0 if audible and i == active else 0.0
		gains[i] = move_toward(gains[i], target, delta/BLEND)
		voices[i].volume_db = LEVEL_DB + linear_to_db(maxf(.0001, sin(float(gains[i])*PI*.5)))
		if gains[i] == 0.0 and target == 0.0 and voices[i].playing:
			voices[i].stop()
	if not audible and active >= 0 and gains[active] == 0.0:
		active = -1

func _start(mood: Mood) -> void:
	var title: String
	match mood:
		Mood.ROAM: title = AMBIENT[ambient_index]
		Mood.RIDE: title = RIDING[riding_index]
		_: title = SPECIAL[mood]
	var stream := load("res://audio/frontier_score/%s.ogg" % title) as AudioStreamOggVorbis
	if stream == null:
		return
	active = 0 if active < 0 else 1-active
	current = mood
	if mood == Mood.ROAM:
		ambient_index = (ambient_index+1)%AMBIENT.size()
	elif mood == Mood.RIDE:
		riding_index = (riding_index+1)%RIDING.size()
	voices[active].stream = stream
	voices[active].volume_db = -80
	voices[active].play()
