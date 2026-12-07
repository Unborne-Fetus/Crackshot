extends Label

# Monotonic wall time: this keeps measuring rendered frames when gameplay slows down.
const SAMPLE_US := 400_000
const INITIAL_TEXT := "FPS —   FRAME — ms"

var _start_us := -1
var _frames := 0

func _ready() -> void:
	text = INITIAL_TEXT
	visibility_changed.connect(_sync_sampling)
	get_viewport().size_changed.connect(_fit_viewport)
	_fit_viewport()
	_sync_sampling()

func _fit_viewport() -> void:
	var extent := get_viewport_rect().size
	visible = extent.x >= 176.0 and extent.y >= 150.0

func _sync_sampling() -> void:
	_start_us = -1
	_frames = 0
	text = INITIAL_TEXT
	set_process(is_visible_in_tree())

func _process(_delta: float) -> void:
	_sample_frame(Time.get_ticks_usec())

func _sample_frame(now_us: int) -> void:
	if _start_us < 0:
		_start_us = now_us
		return
	_frames += 1
	var elapsed_us := now_us - _start_us
	if elapsed_us < SAMPLE_US:
		return
	var ms := float(elapsed_us) / (1000.0 * _frames)
	text = "%d FPS   %.1f ms/frame" % [roundi(1000.0 / ms), ms]
	_start_us = now_us
	_frames = 0
