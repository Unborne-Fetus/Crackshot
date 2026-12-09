extends Control

const ShipIdentity := preload("res://scripts/ship_identity.gd")
## The lines are fictional telemetry. This view does not run commands.
signal completed

const VOICE_PATH := "res://audio/tutorial/hanna_boot.ogg"
const DURATION := 21.716236
const CUE_WINDOW := 1.07
const STARTS := [0.0, 2.041, 3.704, 5.403, 7.1709, 8.9399, 10.7117, 12.7456, 14.5715, 17.6377, 19.49]
const LINES := [
	"Systems booting up.", "Found four errors.", "Resolving errors.",
	"Error one resolved.", "Error two ignored.", "Error three ignored.", "Error four ignored.",
	"Systems online.", "Helpful Automated Neural Network AI.", "I am HANNA.",
	"We will now begin a training sim.",
]
# Synchronize the impact words rather than lighting the result as HANNA begins each sentence.
const RESULT_CUES := [5.910, 7.690, 9.480, 11.170]
const TEAL := Color("#56e4d3")
const TEXT := Color("#a7d8d1")
const DIM := Color("#65a59e")
const RESOLVED := Color("#80f498")
const ERROR := Color("#ff6c73")
const SYSTEMS := ["HULL SENSORS", "SIM MEMORY", "MOTION GRID", "VIRTUAL COLLISION", "HABITAT LINK", "OPTICS CACHE", "TRAINING RELAY", "POD CHECKPOINT", "NAV MATRIX", ShipIdentity.CAPS + " CORE"]
const NODE_ACTIONS := ["ACK", "LINK", "SCAN", "SYNC", "READ", "ALIGN", "MAP", "CHECK"]

var _elapsed := 0.0
var _audio: AudioStreamPlayer
var _skip: Button
var _subtitle: Label
var _mono: Font
var _font: Font
var _suspended := false
var _ended := false
var _line_index := -1

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Consolas","DejaVu Sans Mono","Liberation Mono","monospace"])
	_mono = mono
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout)
	_subtitle = Label.new()
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle.add_theme_color_override("font_color",Color("#edf9f6"))
	add_child(_subtitle)
	_skip = Button.new()
	_skip.text = "SKIP INTRO"
	_skip.accessibility_name = "Skip the HANNA introduction, then start practice"
	_skip.pressed.connect(_finish)
	add_child(_skip)
	_audio = AudioStreamPlayer.new()
	_audio.bus = &"SFX"
	_audio.volume_db = -6.0
	add_child(_audio)
	if DisplayServer.get_name()!="headless" and ResourceLoader.exists(VOICE_PATH):
		_audio.stream = load(VOICE_PATH) as AudioStream
		if _audio.stream!=null:
			_audio.play()
	_layout()
	_update_caption()
	_skip.grab_focus()

func _layout() -> void:
	if not is_instance_valid(_subtitle):
		return
	var margin := clampf(size.x*.06,16.0,88.0)
	_skip.size = Vector2(126,39)
	_skip.position = Vector2(maxf(margin,size.x-margin-_skip.size.x),maxf(0.0,size.y-59.0))
	_skip.add_theme_font_size_override("font_size",13)
	_subtitle.position = Vector2(margin,maxf(0.0,size.y-119.0))
	_subtitle.size = Vector2(maxf(1,size.x-2.0*margin),54)
	_subtitle.add_theme_font_size_override("font_size",clampi(roundi(size.x*.019),14,24))
	queue_redraw()

func set_suspended(value: bool) -> void:
	_suspended = value
	visible = not value
	if is_instance_valid(_audio) and _audio.playing:
		_audio.stream_paused = value
	if not value and is_instance_valid(_skip):
		_skip.grab_focus()

func _process(delta: float) -> void:
	if _suspended or _ended:
		return
	if _audio.playing and not _audio.stream_paused:
		# Audio time owns the visual cues on graphical builds. Monotonic
		# sampling keeps the terminal stable across irregular mix/frame ticks.
		var heard := _audio.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency()
		_elapsed = maxf(_elapsed,clampf(heard,0.0,DURATION))
	else:
		_elapsed = minf(DURATION,_elapsed+delta)
	_update_caption()
	queue_redraw()
	if _elapsed>=DURATION:
		_finish()

func _update_caption() -> void:
	var next := 0
	for i in range(1,STARTS.size()):
		if _elapsed<STARTS[i]:
			break
		next = i
	if next!=_line_index:
		_line_index = next
		_subtitle.text = LINES[next]

func result_index(time: float) -> int:
	for i in RESULT_CUES.size():
		if time>=RESULT_CUES[i] and time<RESULT_CUES[i]+CUE_WINDOW:
			return i
	return -1

func _finish() -> void:
	if _ended:
		return
	_ended = true
	_audio.stop()
	completed.emit()

func _draw() -> void:
	if _font==null or size.x<=0.0 or size.y<=0.0:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#061314"))
	var margin := clampf(size.x*.06,16.0,88.0)
	var area := maxf(1.0,size.x-2.0*margin)
	var compact := area<520
	var header_size := clampi(roundi(area*.030),17,35)
	draw_string(_mono,Vector2(margin,50), "HANNA  /  BOOT CONSOLE" if not compact else "BOOT CONSOLE", HORIZONTAL_ALIGNMENT_LEFT, area, header_size, TEAL)
	draw_string(_font,Vector2(margin,74),ShipIdentity.CAPS + " SYSTEMS   /   TRAINING INTERFACE", HORIZONTAL_ALIGNMENT_LEFT,area,13,TEXT)
	draw_line(Vector2(margin,88),Vector2(size.x-margin,88),Color("#1f6560"),1)
	var log_bottom := maxf(100.0,size.y-126.0)
	var pane := Rect2(margin,100.0,area,maxf(0.0,log_bottom-100.0))
	draw_rect(pane,Color("#0a1e20"))
	var font_size := clampi(roundi(area*.019),11,18)
	var stride := float(font_size+7)
	var rows := clampi(floori((pane.size.y-22.0)/stride),0,26)
	# Rebuild only the visible row set. No permanent ever-growing log text.
	var newest := floori(_elapsed*165.0)+rows
	for i in rows:
		var n := newest-rows+1+i
		var y := pane.position.y+19.0+i*stride
		var line_color := TEAL if i>=rows-3 else DIM
		var label: String = SYSTEMS[posmod(n,SYSTEMS.size())]
		var entry := ("%04d   %-20s  %s" % [n,label,NODE_ACTIONS[posmod(n*7,NODE_ACTIONS.size())]]) if not compact else ("%04d  %s" % [n,label])
		draw_string(_mono,Vector2(pane.position.x+11.0,y),entry,HORIZONTAL_ALIGNMENT_LEFT,maxf(1.0,pane.size.x-22.0),font_size,line_color)
	var cue := result_index(_elapsed)
	if cue>=0:
		var ink := RESOLVED if cue==0 else ERROR
		var word := "RESOLVED" if cue==0 else "ERROR"
		var box_height := clampf(pane.size.y*.29,58,104)
		var box_width := minf(area*.85,440.0)
		var box := Rect2(Vector2((size.x-box_width)*.5,maxf(101.0,pane.get_center().y-box_height*.5)),Vector2(box_width,box_height))
		draw_rect(box,Color("#0b1a1b"))
		draw_rect(box,ink,false,2.0)
		draw_rect(Rect2(box.position,Vector2(5,box_height)),ink)
		var badge_font := clampi(roundi(box_width*.12),19,49)
		draw_string(_mono,box.position+Vector2(0,box_height*.51),word,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,badge_font,ink)
		var badge_text := "CHECK 01  /  PATCH APPLIED" if cue==0 else "CHECK 0%d  /  IGNORED" % (cue+1)
		draw_string(_mono,box.position+Vector2(0,box_height*.81),badge_text,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,12,TEXT)
	var bar_y := maxf(1.0,size.y-65.0)
	draw_rect(Rect2(margin,bar_y,area,2),Color("#1f524e"))
	draw_rect(Rect2(margin,bar_y,area*_elapsed/DURATION,2),TEAL)
	var elapsed_label := "BOOT %02d%%" % int(100.0*_elapsed/DURATION)
	draw_string(_mono,Vector2(margin,maxf(0.0,size.y-33.0)),elapsed_label,HORIZONTAL_ALIGNMENT_LEFT,area,14,TEXT)
