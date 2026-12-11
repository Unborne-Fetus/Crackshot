extends Node3D
## Only cosmetic surface swimming; these poses never change movement.
const Contacts := preload("res://scripts/marshal_contact_parts.gd")
const FieldGloves := preload("res://scripts/arsenal_models.gd")
const Sleeve := preload("res://scripts/suit_sleeve.gd")
var phase := 0.0
var _stroke_blend := 0.0
var _entry := 0.0
var _upper: Array[MeshInstance3D] = []
var _lower: Array[MeshInstance3D] = []
var _fallback: Array[MeshInstance3D] = []
var _gloves: Array[Node3D] = []

func _ready() -> void:
	name="SwimPresentation"
	var artist := FieldGloves.new()
	for i in 2:
		var side := "Left" if i==0 else "Right"
		var upper := Contacts.create_part(side+"UpperArm",self)
		var lower := Contacts.create_part(side+"Forearm",self)
		_upper.append(upper)
		_lower.append(lower)
		var fallback: MeshInstance3D
		if upper==null or lower==null:
			if upper!=null:
				upper.queue_free()
				_upper[i]=null
			if lower!=null:
				lower.queue_free()
				_lower[i]=null
			fallback=Sleeve.new()
			fallback.name="SwimSuitSleeve"+side
			add_child(fallback)
		_fallback.append(fallback)
		var glove: Node3D = artist.build_field_glove(self,"SwimGlove"+side,i==0,true).node
		_gloves.append(glove)
	hide()

## A shallow catch, stronger pull, and tucked recovery. The catch occurs
## at a quarter turn so the existing positional splash remains on the pull.
static func stroke(side: float, angle: float, effort: float, entry: float) -> Dictionary:
	var t := fposmod(angle,TAU)/TAU
	var reach := smoothstep(.02,.25,t)
	var pull := smoothstep(.25,.58,t)
	var recover := smoothstep(.57,.91,t)
	var tuck := smoothstep(.55,.69,t)*(1.0-smoothstep(.73,.92,t))
	var scull := sin(angle)
	var shoulder := Vector3(side*.24,-.37,-.12)
	var rest_elbow := Vector3(side*(.33+.025*scull),-.33,-.38)
	var rest_wrist := Vector3(side*(.42+.037*scull),-.31+.035*cos(angle),-.51)
	var elbow := Vector3(side*.36,-.32,-.36).lerp(Vector3(side*.36,-.292,-.46),reach)
	elbow = elbow.lerp(Vector3(side*.46,-.40,-.28),pull).lerp(Vector3(side*.36,-.32,-.36),recover)
	elbow.y += .11*tuck
	var wrist := Vector3(side*.40,-.26,-.47).lerp(Vector3(side*.37,-.21,-.75),reach)
	wrist = wrist.lerp(Vector3(side*.55,-.43,-.48),pull).lerp(Vector3(side*.40,-.26,-.47),recover)
	wrist.y += .16*tuck
	wrist.z += .08*tuck
	elbow = rest_elbow.lerp(elbow,effort)
	wrist = rest_wrist.lerp(wrist,effort)
	var entry_offset := Vector3(0,-.19*(1.0-entry),.10*(1.0-entry))
	return {
		"shoulder":shoulder,
		"elbow":elbow+entry_offset*.46,
		"wrist":wrist+entry_offset,
		"roll":side*lerpf(.21+.24*scull,.13+.62*pull-.48*recover,effort)
	}

func tick(delta: float,showing: bool,speed: float) -> void:
	visible=showing
	if not showing:
		phase=0.0
		_entry=0.0
		_stroke_blend=0.0
		return
	var dt := clampf(delta,0.0,.10)
	var pace := clampf(speed,0.0,1.0)
	var effort := smoothstep(.07,.77,pace)
	_stroke_blend = lerpf(_stroke_blend,effort,1.0-exp(-dt*9.0))
	_entry = minf(1.0,_entry+dt*6.5)
	phase=fposmod(phase+dt*lerpf(2.0,5.3,pace),TAU)
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		var shape := stroke(side,phase+float(i)*PI,_stroke_blend,smoothstep(0.0,1.0,_entry))
		var shoulder: Vector3 = shape.shoulder
		var elbow: Vector3 = shape.elbow
		var wrist: Vector3 = shape.wrist
		if _fallback[i]!=null:
			_fallback[i].pose(shoulder,shoulder.lerp(elbow,.82),elbow.lerp(wrist,.35),wrist,.070)
		else:
			Contacts.fit_part(_upper[i],shoulder,elbow,Vector3.UP)
			Contacts.fit_part(_lower[i],elbow,wrist,Vector3.UP)
		# The approved field glove has a local -Z finger axis and +Z
		# cuff; its cuff seat overlaps the armored forearm at the wrist.
		var direction := (wrist-elbow).normalized()
		var hand_frame := Basis.looking_at(direction,Vector3.UP).rotated(direction,float(shape.roll))
		_gloves[i].transform = Transform3D(hand_frame,wrist+direction*.028)
		_gloves[i].show()
