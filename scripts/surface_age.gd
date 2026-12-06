extends RefCounted
signal hub_wear_changed(factor: float)
## Cosmetic campaign clock, not system time. After 45 active minutes no
## extra wear is applied, and render parameters aren't written each frame.
const MAX_SECONDS := 2700.0
const UPDATE_SECONDS := 5.0
const RAIN_WASH_RATE := 9.0
var enabled := true
var seconds := 0.0
var hub_seconds := 0.0
var _sent_hub_step := -1
var _sent_step := -1
var _hub_polish_preview := 0.0

func restore(value: Variant, hub_value: Variant = null) -> void:
	seconds = 0.0
	if (value is float or value is int) and is_finite(float(value)):
		seconds = clampf(float(value), 0.0, MAX_SECONDS)
	hub_seconds = seconds
	if (hub_value is float or hub_value is int) and is_finite(float(hub_value)):
		hub_seconds = clampf(float(hub_value),0.0,MAX_SECONDS)
	_sent_step = -1
	_sent_hub_step = -1
	_hub_polish_preview = 0.0
	_sync()

func advance(delta: float, active: bool, local_rain: float=0.0) -> void:
	if not enabled or not active or not is_finite(delta) or delta<=0.0:
		return
	var rain := clampf(local_rain,0.0,1.0) if is_finite(local_rain) else 0.0
	if seconds>=MAX_SECONDS and hub_seconds>=MAX_SECONDS and rain<=0.0:
		return
	var step := minf(delta,.25)
	seconds = minf(seconds+step,MAX_SECONDS)
	# Rain washes the existing shared hub finish slowly, never resetting
	# the Basin wear or consuming the independent polishing preview.
	hub_seconds = clampf(hub_seconds+step*(1.0-RAIN_WASH_RATE*rain),0.0,MAX_SECONDS)
	_sync()

func set_enabled(value: bool) -> void:
	if enabled == value:
		return
	enabled = value
	_sync()

func checkpoint() -> int:
	return floori(seconds)

func factor() -> float:
	return 0.0 if not enabled else floorf(seconds / UPDATE_SECONDS) * UPDATE_SECONDS / MAX_SECONDS

func hub_checkpoint() -> int:
	return floori(hub_seconds)

func preview_hub_polish(progress: float) -> void:
	# Preview is render-only; interrupted contact keeps the previous wear.
	if not is_finite(progress):
		return
	var preview := clampf(progress,0.0,1.0)
	if is_equal_approx(_hub_polish_preview,preview):
		return
	_hub_polish_preview = preview
	_sync()

func hub_visual_factor() -> float:
	return 0.0 if not enabled else floorf(hub_seconds * (1.0-_hub_polish_preview) / UPDATE_SECONDS) * UPDATE_SECONDS / MAX_SECONDS

func polish_hub() -> void:
	hub_seconds = 0.0
	_hub_polish_preview = 0.0
	_sync()

func _sync() -> void:
	var step := roundi(factor() * MAX_SECONDS / UPDATE_SECONDS)
	if step != _sent_step:
		_sent_step = step
		RenderingServer.global_shader_parameter_set(&"crackshot_surface_age", factor())
	var hub_step := roundi(hub_visual_factor() * MAX_SECONDS / UPDATE_SECONDS)
	if hub_step != _sent_hub_step:
		_sent_hub_step = hub_step
		var wear := float(hub_step)*UPDATE_SECONDS/MAX_SECONDS
		RenderingServer.global_shader_parameter_set(&"crackshot_hub_surface_age",wear)
		hub_wear_changed.emit(wear)
