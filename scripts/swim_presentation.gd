extends Node3D
## Only cosmetic surface swimming; these poses never change movement.
const Contacts := preload("res://scripts/marshal_contact_parts.gd")
const FieldGloves := preload("res://scripts/arsenal_models.gd")
const Sleeve := preload("res://scripts/suit_sleeve.gd")
var phase := 0.0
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

func tick(delta: float,showing: bool,speed: float) -> void:
	visible=showing
	if not showing:
		phase=0.0
		return
	var pace := clampf(speed,0.0,1.0)
	phase=fposmod(phase+maxf(0.0,delta)*lerpf(2.0,5.3,pace),TAU)
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		var angle := phase+float(i)*PI
		var reach := .5+.5*cos(angle)
		var sweep := sin(angle)
		var shoulder := Vector3(side*.24,-.37,-.12)
		var elbow := Vector3(side*(.31+.12*reach),-.32+.056*sweep,-.34-.11*reach)
		var wrist := Vector3(side*(.28+.17*reach),-.27+.11*sweep,-.49-.22*reach)
		if _fallback[i]!=null:
			_fallback[i].pose(shoulder,shoulder.lerp(elbow,.82),elbow.lerp(wrist,.35),wrist,.070)
		else:
			Contacts.fit_part(_upper[i],shoulder,elbow,Vector3.UP)
			Contacts.fit_part(_lower[i],elbow,wrist,Vector3.UP)
		# The approved field glove has a local -Z finger axis and +Z
		# cuff; its cuff seat overlaps the armored forearm at the wrist.
		var direction := (wrist-elbow).normalized()
		var hand_frame := Basis.looking_at(direction,Vector3.UP).rotated(direction,side*(.28+.32*sweep))
		_gloves[i].transform = Transform3D(hand_frame,wrist+direction*.028)
		_gloves[i].show()
