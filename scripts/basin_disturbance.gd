extends RefCounted
## One shared world-space ring buffer for streamed water and its offshore join.
const COUNT := 6
const LIFETIME := 1.95
const CLOCK_INTERVAL := 1.0/60.0
const EFFECT_INTERVAL := .40
const EFFECT_CAP := 2
const EFFECT_STRENGTH := .86

var _events := PackedVector4Array()
var _effect_slots := PackedByteArray()
var _next_effect := 0.0
var _cursor := 0
var _until := -1.0
var _clock := 0.0
var _submitted_at := -1.0
var _next_emit := 0.0
var _previous := Vector3.INF
var _wet := false
var _entry_pending := false
var _last_emit_at := Vector2.INF
var _water: ShaderMaterial
var _offshore: ShaderMaterial

func _init() -> void:
	_events.resize(COUNT)
	_effect_slots.resize(COUNT)

func set_materials(water: ShaderMaterial, offshore: ShaderMaterial) -> void:
	_water = water
	_offshore = offshore

func wake(world: Node3D, delta: float, feet: Vector3, riding: bool, active: bool) -> void:
	if not is_finite(delta) or delta<=0.0:
		return
	_clock += delta
	if _until >= 0.0 and (_clock >= _until or _clock-_submitted_at >= CLOCK_INTERVAL-0.000001):
		_upload_clock()
		if _clock >= _until:
			_until = -1.0
	var last := _previous
	_previous = feet if active else Vector3.INF
	if not active or not feet.is_finite() or not last.is_finite() or feet.distance_squared_to(last)>72.0:
		_wet = false
		_entry_pending = false
		return
	if feet.y>world.WATER_LEVEL+.12:
		_wet = false
		_entry_pending = false
		return
	# Gate genuine motion, not distance per frame: the original fixed
	# threshold rejected slow steps more often at higher render rates.
	# The separate distance/cooldown gate below still bounds emission.
	if (feet-last).length_squared()<pow(.05*delta,2.0):
		return
	# Use the same map, rendered bed, and tunnel test as water movement, but
	# allow much shallower water to disturb even when it cannot start swimming.
	if not world.water_disturbance_contact_at(feet):
		_wet = false
		_entry_pending = false
		return
	var entered := not _wet
	_wet = true
	_entry_pending = _entry_pending or entered
	var p := Vector2(feet.x,feet.z)
	# A brief exit and re-entry can occur inside the wake cooldown. Keep
	# that entry eligible until the next moving sample can actually emit.
	if _clock < _next_emit or (not _entry_pending and p.distance_squared_to(_last_emit_at)<(.65 if riding else .39)):
		return
	var speed := Vector2(feet.x-last.x,feet.z-last.z).length()/maxf(delta,.001)
	var impact := maxf(0.0,last.y-feet.y)/maxf(delta,.001) if entered else 0.0
	var strength := clampf(.45+speed*.055+impact*.06,.45,1.03)
	if riding:
		strength = minf(1.33,strength+.22)
	var slot := _cursor
	_cursor = (_cursor+1)%COUNT
	_last_emit_at = p
	_entry_pending = false
	_next_emit = _clock+(.33 if riding else .37)
	_effect_slots[slot] = 0
	_write_ring(slot,p,strength)

## Insert a visual-only event without moving the wake cursor or overwriting a
## live wake. The oldest expired positions are reusable, and the next wake
## may reclaim an effect slot on its original schedule.
func effect(point: Vector3) -> bool:
	if _clock < _next_effect or not is_instance_valid(_water):
		return false
	var live_effects := 0
	var available := -1
	for i in COUNT:
		var slot := posmod(_cursor-1-i,COUNT)
		var entry := _events[slot]
		var live := entry.w>0.0 and _clock-entry.z<LIFETIME
		if live:
			live_effects+=int(_effect_slots[slot]!=0)
		elif available<0:
			available = slot
	if available<0 or live_effects>=EFFECT_CAP:
		return false
	_effect_slots[available] = 1
	_next_effect = _clock+EFFECT_INTERVAL
	_write_ring(available,Vector2(point.x,point.z),EFFECT_STRENGTH)
	return true

func _write_ring(slot: int,p: Vector2,strength: float) -> void:
	_events[slot] = Vector4(p.x,p.y,_clock,strength)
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
