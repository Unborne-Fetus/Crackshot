extends RefCounted
## Model exhibits use their authored game size. Only specimens larger than
## the safe plinth/ceiling envelope get a labeled uniform reduction.
const CAP := Vector3(3.85,4.36,3.85)
const PAD_MARGIN := .24

static func ratio(bounds: AABB) -> float:
	if not bounds.has_volume():
		return 1.0
	var fit := CAP/bounds.size
	return minf(1.0,minf(fit.x,minf(fit.y,fit.z)))

static func align(content: Node3D,bounds: AABB) -> float:
	var scale := ratio(bounds)
	var center := bounds.get_center()
	content.scale = Vector3.ONE*scale
	content.position = Vector3(-center.x,-bounds.position.y,-center.z)*scale
	return scale

static func pad(bounds: AABB) -> Vector3:
	var size := bounds.size*ratio(bounds)
	return Vector3(maxf(2.56,size.x+PAD_MARGIN),.66,maxf(1.74,size.z+PAD_MARGIN))

static func caption_height(bounds: AABB) -> float:
	return maxf(2.65,.81+bounds.size.y*ratio(bounds)+.17)
