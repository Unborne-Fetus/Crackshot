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
const MANUAL_ONLY := [FULL_BAND]
const BLEND := 4.0 # Natural phrase overlap.
const CONTEXT_BLEND := 0.8 # Intentional gameplay/menu changes.
const FADE_OUT := 0.55 # Yield promptly to radio, pause, death and loading.
const MENU_TITLE := "meridian_daybreak"
const LEVEL_DB := -4.0 # Preserve title and explicitly selected music.
const GAMEPLAY_LEVEL_DB := -5.5 # Bring up roaming music without changing the saved Music slider.
# Analysis of the full existing Vorbis master: -13.40 LUFS / -0.77 dBTP.
# The staged original-score bank targets -24 LUFS; trim playback, not the master.
const FULL_BAND_TRIM_DB := -10.6
const SOFT_SCORE_BUS := &"FrontierScoreSoft"
const SOFT_SCORE_TITLES := ["iron_horse_overdrive", "wire_over_arroyo", "the_salt_wire"]
var voices: Array[AudioStreamPlayer] = []
var gains := [0.0, 0.0]
var voice_levels := [LEVEL_DB, LEVEL_DB]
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
var requested_menu := false
var active_menu := false
var _blend_seconds := BLEND
var _manual_suspended := false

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
	# Reuse the retired arrangement’s slot for the only remaining version.
	# Other catalogue entries keep their IDs and order.
	return EXTRA_AMBIENT[index-1]

static func manual_display_title(index: int) -> String:
	var title := manual_title(index)
	if title==FULL_BAND:
		return "House of the Rising Sun (Full Electric Band)"
	return title.capitalize()

static func recording_path(title: String) -> String:
	if title==FULL_BAND:
		return "res://audio/jukebox/house_of_the_rising_sun_full_band.ogg"
	return "res://audio/frontier_score/%s.ogg" % title

func direct(enabled: bool, mood: Mood, title: String = "", title_screen: bool = false) -> void:
	audible = enabled
	desired = mood
	requested_title = title
	requested_menu = title_screen

func _process(delta: float) -> void:
	# Pause (including the report editor) is not an Off/track-change command.
	# The main scene keeps the explicit request while it temporarily gates audio.
	# Keep the same decoder, playhead and two-lane transition during suspension.
	var held := active>=0 and not active_menu and not requested_menu and not audible \
		and not requested_title.is_empty() and requested_title==active_manual_title and (voices[active].playing or voices[active].stream_paused)
	if held!=_manual_suspended:
		_manual_suspended=held
		if held or (audible and requested_title==active_manual_title and not requested_menu):
			for voice in voices:
				if voice.playing or voice.stream_paused:
					voice.stream_paused=held
		else:
			# A different request while paused discards the stale suspended
			# mix. Never leak the rejected recording into the title/next track.
			for i in voices.size():
				voices[i].stop()
				voices[i].stream_paused=false
				voices[i].stream=null
				gains[i]=0.0
			active=-1
	if held:
		return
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
	var next := Mood.ROAM if requested_menu else (desired if release_hold <= 0.0 or desired >= current else current)
	# If automatic context changes during a natural overlap, retire the old
	# lane quickly before starting the queued context. Never cut a live lane.
	if audible and fading and (active_menu!=requested_menu or (not requested_menu and requested_title.is_empty() and active_manual_title.is_empty() and current!=next)):
		_blend_seconds = CONTEXT_BLEND
	if audible and not fading:
		var ending := active < 0
		if active >= 0:
			var voice := voices[active]
			ending = not voice.playing or voice.stream.get_length()-voice.get_playback_position() <= BLEND
		if ending or active_menu!=requested_menu or active_manual_title!=requested_title or (not requested_menu and requested_title.is_empty() and current!=next):
			_start(next, active_stopped)
	for i in voices.size():
		var target := 1.0 if audible and i == active and voices[i].playing else 0.0
		var duration := _blend_seconds if audible else FADE_OUT
		gains[i] = move_toward(gains[i], target, delta/duration)
		var level := float(voice_levels[i]) + linear_to_db(maxf(.0001, sin(float(gains[i])*PI*.5)))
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
	var title := MENU_TITLE if requested_menu else (_next_score_title(mood) if requested_title.is_empty() else requested_title)
	var stream := load(recording_path(title)) as AudioStreamOggVorbis
	if stream == null:
		return
	# Keep natural phrase overlaps slow; switch distinct contexts promptly.
	var context_change := (active < 0 and requested_menu) or (active >= 0 and (active_menu!=requested_menu or (not requested_menu and requested_title.is_empty() and active_manual_title.is_empty() and current!=mood)))
	_blend_seconds = CONTEXT_BLEND if context_change else BLEND
	if active < 0:
		active = 0 if float(gains[0])<=float(gains[1]) else 1
	elif not reuse_active:
		active = 1-active
	current = mood
	active_manual_title = requested_title
	active_menu = requested_menu
	voice_levels[active] = (LEVEL_DB if requested_menu or not requested_title.is_empty() else GAMEPLAY_LEVEL_DB) + (FULL_BAND_TRIM_DB if title==FULL_BAND else 0.0)
	voices[active].bus = _bus_for_title(title)
	voices[active].stream = stream
	voices[active].volume_db = -80
	voices[active].play()
