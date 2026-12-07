extends RefCounted
const Pose := preload("res://scripts/climb_pose.gd")

static func check_pitch(ladder: Marker3D,check: Callable) -> void:
	var wall := ladder.global_transform
	var rung: Vector3 = ladder.get_meta(&"rung_origin",Vector3(0,.08,-.31))
	var spacing: float = ladder.get_meta(&"rung_spacing",.43)
	var count: int = ladder.get_meta(&"rung_count",1)
	var height := rung.y+float(clampi(2,0,maxi(0,count-1)))*spacing
	var eye := Transform3D(wall.basis,wall*Vector3(0,height+.14,rung.z+.45))
	for side: float in [-1.0,1.0]:
		var motion := Pose.sample(side,.3,true,false)
		var neutral := Pose.relay(side,eye,ladder,motion,1.0)
		for angle: float in [60.0,75.0,84.0,86.0]:
			var down := Transform3D(eye.basis*Basis(Vector3.RIGHT,-deg_to_rad(angle)),eye.origin)
			var posed := Pose.relay(side,down,ladder,motion,1.0)
			check.call(bool(posed.visible),"steep downward look retains an in-front planted glove")
			check.call((down*Vector3(posed.at)).distance_to(eye*Vector3(neutral.at))<.001,
				"pitch does not move a planted glove in world space")
			var away := Transform3D(eye.basis*Basis(Vector3.UP,PI)*Basis(Vector3.RIGHT,-deg_to_rad(angle)),eye.origin)
			check.call(not bool(Pose.relay(side,away,ladder,motion,1.0).visible),
				"turning away still hides ladder-only art")
