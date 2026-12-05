extends RefCounted
## One shared world-space ring buffer for streamed water and its offshore join.
const COUNT := 6
const LIFETIME := 1.95
const CLOCK_INTERVAL := 1.0/60.0

var _events := PackedVector4Array()
var _cursor := 0
var _until := -1.0
var _clock := 0.0
var _submitted_at := -1.0
var _next_emit := 0.0
var _previous := Vector3.INF
var _wet := false
var _last_emit_at := Vector2.INF
var _water: ShaderMaterial
var _offshore: ShaderMaterial

func _init() -> void:
	_events.resize(COUNT)

func set_materials(water: ShaderMaterial, offshore: ShaderMaterial) -> void:
	_water = water
	_offshore = offshore

func wake(world: Node3D, delta: float, feet: Vector3, riding: bool, active: bool) -> void:
	_clock += maxf(delta,0.0)
	if _until >= 0.0 and (_clock >= _until or _clock-_submitted_at >= CLOCK_INTERVAL-0.000001):
		_upload_clock()
		if _clock >= _until:
			_until = -1.0
	var last := _previous
	_previous = feet if active else Vector3.INF
	if not active or not feet.is_finite() or not last.is_finite() or feet.distance_squared_to(last)>72.0:
		_wet = false
		return
	if feet.y>world.WATER_LEVEL+.12 or (feet-last).length_squared()<.00009:
		if feet.y>world.WATER_LEVEL+.12:
			_wet = false
		return
	# Use the same map, rendered bed, and tunnel test as water movement, but
	# allow much shallower water to disturb even when it cannot start swimming.
	if not world.water_disturbance_contact_at(feet):
		_wet = false
		return
	var entered := not _wet
	_wet = true
	var p := Vector2(feet.x,feet.z)
	if _clock < _next_emit or (not entered and p.distance_squared_to(_last_emit_at)<(.65 if riding else .39)):
		return
	var speed := Vector2(feet.x-last.x,feet.z-last.z).length()/maxf(delta,.001)
	var impact := maxf(0.0,last.y-feet.y)/maxf(delta,.001) if entered else 0.0
	var strength := clampf(.45+speed*.055+impact*.06,.45,1.03)
	if riding:
		strength = minf(1.33,strength+.22)
	_events[_cursor] = Vector4(p.x,p.y,_clock,strength)
	_cursor = (_cursor+1)%COUNT
	_last_emit_at = p
	_next_emit = _clock+(.33 if riding else .37)
	_until = _clock+LIFETIME
	_water.set_shader_parameter(&"disturbance_events",_events)
	_water.set_shader_parameter(&"disturbance_until",_until)
	if _offshore != null:
		_offshore.set_shader_parameter(&"disturbance_events",_events)
		_offshore.set_shader_parameter(&"disturbance_until",_until)
	_upload_clock()

func _upload_clock() -> void:
	_submitted_at = _clock
	_water.set_shader_parameter(&"disturbance_clock",_clock)
	if _offshore != null:
		_offshore.set_shader_parameter(&"disturbance_clock",_clock)
