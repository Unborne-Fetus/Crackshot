extends Node3D
## Outpost variant of the Ghostlight ore cage: board, close the gates, ride,
## then open only at a landing. Atlas arrivals can call it from the roof.
const FieldAudio := preload("res://scripts/field_audio.gd")
const Surfaces := preload("res://scripts/surface_catalog.gd")
const CAGE := Vector3(2.30,.23,2.34)
const SPEED := 14.5
const DOOR_SECONDS := .30
const SHAFT_Z := 35.0
const GATE_Z := -1.34
const IRON := Color("#36434c")
const RUST := Color("#ad7555")
const GOLD := Color("#ffc06a")

var _cage: AnimatableBody3D
var _door: Node3D
var _door_shape: CollisionShape3D
var _lower_gate: StaticBody3D
var _upper_gate: StaticBody3D
var _rise := 0.0
var _top := false
var _moving := false
var _elapsed := 0.0
var _rider: CharacterBody3D
var _feet := Vector3.ZERO
var _paints: Dictionary = {}

func build(rise: float, parked_top := false) -> void:
	_rise = rise
	_top = parked_top
	var landings := StaticBody3D.new()
	landings.name = "DockPlatforms"
	landings.collision_mask = 0
	landings.set_meta(&"crackshot_surface_id",Surfaces.id(&"meridian_steel"))
	add_child(landings)
	_part(landings,Vector3(2.42,.16,2.85),Vector3(0,-.08,-2.54),IRON,true)
	_part(landings,Vector3(2.42,.16,1.69),Vector3(0,_rise-.08,-1.897),IRON,true)
	for direction: float in [-1.0,1.0]:
		_part(landings,Vector3(.15,2.18,2.48),Vector3(direction*1.245,1.09,0),IRON,true)
		_part(landings,Vector3(.15,2.24,2.6),Vector3(direction*1.245,_rise+1.12,-1.28),IRON,true)
		_part(landings,Vector3(.19,_rise+3.65,.25),Vector3(direction*1.43,(_rise+3.65)*.5,.72),IRON)
		_part(landings,Vector3(.17,.045,2.52),Vector3(direction*1.05,.016,-2.57),GOLD)
		_part(landings,Vector3(.17,.045,1.65),Vector3(direction*1.05,_rise+.016,-1.9),GOLD)
	_part(landings,Vector3(2.56,2.18,.14),Vector3(0,1.09,1.25),IRON,true)
	_part(landings,Vector3(3.02,.44,1.92),Vector3(0,_rise+3.32,.42),IRON)
	_part(landings,Vector3(2.36,.18,1.26),Vector3(0,_rise+2.48,-1.94),IRON,true)
	_lower_gate = _gate("ApronInterlock",0.0)
	_upper_gate = _gate("SummitInterlock",_rise)
	_cage = AnimatableBody3D.new()
	_cage.name = "CommandOreCage"
	_cage.collision_mask = 0
	_cage.set_meta(&"crackshot_surface_id",Surfaces.id(&"meridian_steel"))
	_cage.position.y = (_rise if _top else 0.0)-CAGE.y*.5
	add_child(_cage)
	_part(_cage,CAGE,Vector3.ZERO,IRON,true)
	_part(_cage,Vector3(2.3,.17,2.34),Vector3(0,2.22,0),IRON,true)
	for side: float in [-1.0,1.0]:
		_part(_cage,Vector3(.11,1.93,2.31),Vector3(side*1.11,1.09,0),IRON,true)
		_part(_cage,Vector3(.13,.24,2.35),Vector3(side*1.11,1.63,0),RUST)
	_part(_cage,Vector3(2.30,1.95,.12),Vector3(0,1.12,1.11),IRON,true)
	_door = Node3D.new()
	_door.name = "TravelDoor"
	_cage.add_child(_door)
	_gate_art(_door)
	_door_shape = _shape(_cage,Vector3(2.21,2.04,.13),Vector3(0,1.17,-1.11))
	_pose_door(1.0)
	_sync_interlock()

func _part(parent: Node3D, size: Vector3, at: Vector3, color: Color, solid := false) -> void:
	var instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	if not _paints.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = .69
		material.metallic = .24
		_paints[color] = material
	box.material = _paints[color]
	instance.mesh = box
	instance.position = at
	parent.add_child(instance)
	if solid:
		_shape(parent,size,at)

func _shape(parent: Node3D, size: Vector3, at: Vector3) -> CollisionShape3D:
	var node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	node.shape = box
	node.position = at
	parent.add_child(node)
	return node

func _gate_art(parent: Node3D) -> void:
	for x: float in [-1.04,-.68,-.34,0.0,.34,.68,1.04]:
		_part(parent,Vector3(.08,1.97,.105),Vector3(x,1.04,0),RUST)
	_part(parent,Vector3(2.24,.29,.115),Vector3(0,.34,0),IRON)
	_part(parent,Vector3(2.24,.115,.125),Vector3(0,1.94,0),GOLD)

func _gate(gate_name: String, height: float) -> StaticBody3D:
	var gate := StaticBody3D.new()
	gate.name = gate_name
	gate.position = Vector3(0,height,GATE_Z)
	gate.collision_mask = 0
	add_child(gate)
	_shape(gate,Vector3(2.43,2.16,.145),Vector3(0,1.08,0))
	_gate_art(gate)
	return gate

func _pose_door(opened: float) -> void:
	_door.position = Vector3(0,.13+1.89*opened,-1.11)
	_door.scale.y = maxf(.07,1.0-.93*opened)
	_door_shape.set_deferred(&"disabled",opened>.95)

func _sync_interlock() -> void:
	for gate: StaticBody3D in [_lower_gate,_upper_gate]:
		var shut: bool = _moving or (_top!=(gate==_upper_gate))
		gate.visible = shut
		gate.set_deferred(&"collision_layer",1 if shut else 0)

func _landing(at: Vector3) -> int:
	var p := to_local(at)
	if absf(p.x)>2.20 or p.z< -6.1 or p.z>1.21:
		return -1
	if absf(p.y)<.48:
		return 0
	if absf(p.y-_rise)<.48:
		return 1
	return -1

func _aboard(at: Vector3) -> bool:
	var p := _cage.to_local(at)
	return absf(p.x)<.94 and absf(p.z)<1.01 and absf(p.y-CAGE.y*.5)<.29

func prompt(at: Vector3) -> String:
	var level := _landing(at)
	if level<0 or _moving:
		return ""
	if _top!=(level==1):
		return "Call command lift"
	if _aboard(at):
		return "Descend to outpost" if _top else "Ride to command arena"
	return "Board the command lift"

func use(rider: CharacterBody3D) -> bool:
	var level := _landing(rider.global_position)
	if level<0 or _moving or not rider.active or not rider.is_on_floor():
		return false
	var at_dock := _top==(level==1)
	if at_dock and not _aboard(rider.global_position):
		return false
	if not at_dock and to_local(rider.global_position).z>GATE_Z-.08:
		return false
	if at_dock:
		_rider = rider
		var p := _cage.to_local(rider.global_position)
		_feet = Vector3(clampf(p.x,-.66,.66),CAGE.y*.5+.012,clampf(p.z,-.77,.77))
		rider.set_lift_passenger(true)
	_elapsed = 0.0
	_moving = true
	_sync_interlock()
	var dock := _upper_gate if _top else _lower_gate
	var latch := FieldAudio.spatial(self,&"lift_latch",dock.to_global(Vector3.UP),-19.0,10.0)
	if latch!=null:
		latch.unit_size = 2.2
		latch.pitch_scale = .90
	return true

func carrying() -> bool:
	return is_instance_valid(_rider)

func transit() -> bool:
	return _moving

func _release() -> void:
	if carrying():
		_rider.set_lift_passenger(false)
	_rider = null

func abort() -> void:
	_release()
	_moving = false
	_cage.position.y = (_rise if _top else 0.0)-CAGE.y*.5
	_pose_door(1.0)
	_sync_interlock()

## Returns +1/-1 only when a real passenger arrives.
func step(delta: float, actor: CharacterBody3D) -> int:
	if not _moving:
		return 0
	var travel := maxf(2.0,_rise/SPEED)
	var total := travel+2.0*DOOR_SECONDS
	var elapsed := minf(_elapsed+delta,total)
	var progress := smoothstep(0.0,1.0,clampf((elapsed-DOOR_SECONDS)/travel,0.0,1.0))
	var y := lerpf(_rise if _top else 0.0,0.0 if _top else _rise,progress)-CAGE.y*.5
	if not carrying() and is_instance_valid(actor) and y<_cage.position.y:
		var p := to_local(actor.global_position)
		if absf(p.x)<1.30 and absf(p.z)<1.30 and p.y<_cage.position.y and p.y+1.92>=y-CAGE.y*.5:
			return 0
	_elapsed = elapsed
	_pose_door(maxf(1.0-smoothstep(0.0,DOOR_SECONDS,elapsed),smoothstep(travel+DOOR_SECONDS,total,elapsed)))
	_cage.position.y = y
	if carrying():
		_rider.global_position = _cage.to_global(_feet)
		_rider.velocity = Vector3.ZERO
		_rider._reset_view_samples()
	if elapsed<total:
		return 0
	_top = not _top
	_moving = false
	var had_rider := carrying()
	_release()
	_sync_interlock()
	var arrival := FieldAudio.spatial(self,&"lift_arrived",_cage.to_global(Vector3.UP*1.15),-19.0,13.0)
	if arrival!=null:
		arrival.unit_size = 3.0
		arrival.pitch_scale = .88
	return (1 if _top else -1) if had_rider else 0
