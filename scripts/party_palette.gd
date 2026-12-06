extends RefCounted
const PHASE_RATE := 127.0/60.0/6.0
static func tint(hue:float,saturation:float) -> Color:
	var step:=fposmod(hue,1.0)*6.0
	var first:=floorf(step)
	return Color.from_hsv(first/6.0,saturation,1.0).lerp(
		Color.from_hsv(fposmod(first+1.0,6.0)/6.0,saturation,1.0),
		smoothstep(0.0,1.0,step-first))
