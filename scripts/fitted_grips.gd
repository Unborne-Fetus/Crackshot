extends RefCounted
## Anchor sheets for hand silhouettes on the game's modeled props.
## Paths use the prop's art coordinate system, not a generic down-barrel glove.

const FRONT := [
	Vector4(.081,.049,-.049,-.430),Vector4(.064,.044,.012,-.367),
	Vector4(.047,.042,-.132,.028),Vector4(.056,.044,.005,-.383)]
const REAR := [
	Vector4(.042,.055,-.127,.062),Vector4(.042,.044,-.109,.028),
	Vector4(.047,.048,-.113,.025),Vector4(.045,.044,-.115,.077)]

static func long_gun_front(role: int,digit: int,profile: Vector4=Vector4.ZERO) -> Array[Vector3]:
	var rail: Vector4 = FRONT[role] if profile==Vector4.ZERO else profile
	var track: Array[float] = [-.38,-.10,.16,.39]
	var z: float = rail.w+track[digit]*.136
	var curled: Array[Vector3] = []
	for step: float in [0.0,.18,.38,.62,.83,1.0]:
		var angle := lerpf(-1.33,[-2.00,-2.085,-2.145,-2.23][digit],step)
		curled.append(Vector3(sin(angle)*(rail.x+.003),rail.z+cos(angle)*(rail.y+.004),
			z + sin(step*PI)*.008*(-.8 if digit<2 else 1.0)))
	return curled

static func front_palm(role: int,profile: Vector4=Vector4.ZERO) -> Array[Vector3]:
	var rail: Vector4 = FRONT[role] if profile==Vector4.ZERO else profile
	return [Vector3(-.016,rail.z-rail.y-.029,rail.w+.074),
		Vector3(-rail.x*.34,rail.z-rail.y-.012,rail.w+.051),
		Vector3(-rail.x*.49,rail.z-rail.y-.004,rail.w+.015),
		Vector3(-rail.x*.61,rail.z-rail.y*.73,rail.w-.025),
		Vector3(-rail.x*.76,rail.z-rail.y*.61,rail.w-.051)]

static func front_thumb(role: int,profile: Vector4=Vector4.ZERO) -> Array[Vector3]:
	var rail: Vector4 = FRONT[role] if profile==Vector4.ZERO else profile
	return [Vector3(-rail.x*.47,rail.z-rail.y+.004,rail.w-.059),
		Vector3(-rail.x*.66,rail.z-rail.y*.71,rail.w-.077),
		Vector3(-rail.x*.76,rail.z-rail.y*.37,rail.w-.088),
		Vector3(-rail.x*.81,rail.z-rail.y*.06,rail.w-.089),
		Vector3(-rail.x*.78,rail.z+rail.y*.16,rail.w-.080)]

static func rear_palm(role: int,side: float) -> Array[Vector3]:
	var grip: Vector4 = REAR[role]
	return [Vector3(side*grip.x*.86,grip.z-.007,grip.w+.103),
		Vector3(side*(grip.x+.009),grip.z-.008,grip.w+.067),
		Vector3(side*(grip.x+.015),grip.z-.014,grip.w+.038),
		Vector3(side*(grip.x+.010),grip.z-.017,grip.w+.012),
		Vector3(side*(grip.x+.002),grip.z-.013,grip.w-.006)]

static func rear_finger(role: int,digit: int,side: float) -> Array[Vector3]:
	var grip: Vector4 = REAR[role]
	var y: float = grip.z+[.030,.007,-.016,-.032][digit]
	var curled: Array[Vector3] = []
	for step: float in [0.0,.17,.35,.55,.75,.94,1.0]:
		var theta := step*2.23
		var travel := -.031*step if digit==0 else -.009*sin(step*PI)
		curled.append(Vector3(side*cos(theta)*(grip.x+.006),y+(.015*step if digit==0 else -.010*step),
			grip.w+.014-sin(theta)*(grip.y+.007)+travel))
	return curled

static func rear_thumb(role: int,side: float) -> Array[Vector3]:
	var grip: Vector4 = REAR[role]
	return [Vector3(side*(grip.x+.011),grip.z+.018,grip.w+.073),
		Vector3(side*grip.x*.65,grip.z+.035,grip.w+.068),
		Vector3(side*grip.x*.14,grip.z+.049,grip.w+.062),
		Vector3(-side*grip.x*.45,grip.z+.046,grip.w+.053),
		Vector3(-side*grip.x*.74,grip.z+.031,grip.w+.048)]
