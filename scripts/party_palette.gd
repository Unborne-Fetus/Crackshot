extends RefCounted
const PHASE_RATE := 127.0/60.0/6.0
static func tint(hue:float,saturation:float) -> Color:
	var step:=fposmod(hue,1.0)*6.0
	var first:=floorf(step)
	return Color.from_hsv(first/6.0,saturation,1.0).lerp(
		Color.from_hsv(fposmod(first+1.0,6.0)/6.0,saturation,1.0),
		smoothstep(0.0,1.0,step-first))

# Gentle double pulse, not an on/off flash. A slow continuous envelope
# preserves legibility even at its lowest intensity.
static func heartbeat(seconds:float) -> float:
	var t:=fposmod(seconds,1.35)/1.35
	var first:=exp(-pow((t-.23)/.12,2.0))
	var second:=exp(-pow((t-.48)/.10,2.0))*.65
	return .86+.14*maxf(first,second)
