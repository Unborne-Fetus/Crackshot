extends RefCounted
## Short authored material/charge cues; all are cached mono WAVs for Web and desktop.
const Palette := preload("res://scripts/sound_palette.gd")
const RATE := Palette.RATE
const MAX_VOICES := 10
static var _recent: Dictionary = {}
static var allow_headless_preview := false

static func surface(collider: Object) -> StringName:
	if collider is Node:
		if collider.has_meta(&"step_surface"):
			var explicit := StringName(collider.get_meta(&"step_surface"))
			if explicit in [&"metal",&"grit",&"stone"]:
				return explicit
		var lower := String(collider.name).to_lower()
		if "terrain" in lower or "sand" in lower or "gravel" in lower:
			return &"grit"
		if "deck" in lower or "catwalk" in lower or "gangway" in lower or "tread" in lower or "steel" in lower or "hoverstation" in lower or "ladder" in lower or "door" in lower or "shutter" in lower:
			return &"metal"
	return &"stone"

static func sample(cue: StringName, take: int = 0) -> AudioStreamWAV:
	return Palette.sample(cue,take)

static func impact(collider: Object, breach: bool = false) -> StringName:
	if breach:
		return &"hit_panel"
	match surface(collider):
		&"metal": return &"hit_metal"
		&"grit": return &"hit_grit"
	return &"hit_stone"

static func spatial(owner: Node3D,cue: StringName,at: Vector3,gain: float,reach: float) -> AudioStreamPlayer3D:
	if not owner.is_inside_tree() or (DisplayServer.get_name()=="headless" and not allow_headless_preview):
		return null
	var tree := owner.get_tree()
	var material := cue.begins_with("hit_")
	if tree.get_node_count_in_group(&"field_audio_voice")>=MAX_VOICES:
		return null
	# An automatic burst hitting a wall cannot drown out enemy warnings.
	if material and tree.get_node_count_in_group(&"field_audio_material_voice")>=4:
		return null
	var now := Time.get_ticks_msec()
	if cue==&"tell" and now-int(_recent.get(cue,-1000))<94:
		return null
	_recent[cue] = now
	var clip := sample(cue)
	if not is_instance_valid(clip):
		return null
	var voice := AudioStreamPlayer3D.new()
	voice.bus = &"SFX"
	voice.name = "FoeWindup" if cue==&"tell" else ("FoePulse" if cue==&"hostile" else String(cue))
	voice.stream = clip
	voice.volume_db = gain
	voice.max_distance = reach
	voice.unit_size = 6.0 if cue.begins_with("hit_") else 7.0
	owner.add_child(voice)
	voice.top_level = true
	voice.global_position = at
	voice.add_to_group(&"field_audio_voice")
	if material:
		voice.add_to_group(&"field_audio_material_voice")
	voice.finished.connect(voice.queue_free)
	# Fallback cleanup handles suspended or outputless browser/device audio.
	var purge := Timer.new()
	purge.one_shot = true
	voice.add_child(purge)
	purge.timeout.connect(voice.queue_free)
	purge.start(maxf(0.40,clip.get_length()+0.10))
	voice.play()
	return voice
