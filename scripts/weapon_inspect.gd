extends RefCounted
## Additive presentation poses for the held assembly; no camera, ammo,
## animation timers, transformed parts, muzzle offsets or hit logic are owned here.

const TIMES := [1.48,1.62,1.34,1.73]
const ZERO := Transform3D.IDENTITY
# Each sequence is a separate reveal, glance, and return. Values stay in
# view space so the actual hands and live conversion travel as one assembly.
const TRACKS := [
	[
		[.00,Vector3.ZERO,Vector3.ZERO],
		[.19,Vector3(-.18,.04,-.08),Vector3(.23,.64,-.29)],
		[.43,Vector3(-.20,.11,-.14),Vector3(.26,.81,-.55)],
		[.65,Vector3(-.14,.06,-.12),Vector3(.17,.58,-.32)],
		[.80,Vector3(-.12,.03,-.08),Vector3(-.13,.19,.16)],
		[1.00,Vector3.ZERO,Vector3.ZERO],
	], [
		[.00,Vector3.ZERO,Vector3.ZERO],
		[.18,Vector3(-.16,.08,-.12),Vector3(-.11,.58,.46)],
		[.40,Vector3(-.20,.093,-.16),Vector3(.02,.72,.68)],
		[.62,Vector3(-.19,.066,-.11),Vector3(.21,.57,-.25)],
		[.79,Vector3(-.10,.035,-.05),Vector3(.09,.25,-.32)],
		[1.00,Vector3.ZERO,Vector3.ZERO],
	], [
		[.00,Vector3.ZERO,Vector3.ZERO],
		[.17,Vector3(-.20,.102,-.056),Vector3(.34,.36,-.20)],
		[.37,Vector3(-.24,.107,-.054),Vector3(.21,.83,-.44)],
		[.62,Vector3(-.26,.094,-.044),Vector3(.29,-.31,.61)],
		[.82,Vector3(-.15,.04,-.03),Vector3(.11,-.17,.27)],
		[1.00,Vector3.ZERO,Vector3.ZERO],
	], [
		[.00,Vector3.ZERO,Vector3.ZERO],
		[.20,Vector3(-.14,-.040,-.16),Vector3(.22,.54,.16)],
		[.46,Vector3(-.18,.035,-.23),Vector3(.26,.79,.40)],
		[.70,Vector3(-.21,.076,-.18),Vector3(.12,.63,.55)],
		[.85,Vector3(-.12,.049,-.10),Vector3(.06,.31,.23)],
		[1.00,Vector3.ZERO,Vector3.ZERO],
	]
]

static func duration(role: int, enhanced: bool) -> float:
	return float(TIMES[clampi(role,0,TIMES.size()-1)]) + (.15 if enhanced else 0.0)

static func sample(role: int, time: float, enhanced: bool) -> Transform3D:
	var elapsed := time/duration(role,enhanced)
	if elapsed<=0.0 or elapsed>=1.0:
		return ZERO
	var track: Array = TRACKS[clampi(role,0,TRACKS.size()-1)]
	for i in range(1,track.size()):
		var into: Array = track[i]
		if elapsed>float(into[0]):
			continue
		var from: Array = track[i-1]
		var weight := smoothstep(float(from[0]),float(into[0]),elapsed)
		var at := Vector3(from[1]).lerp(Vector3(into[1]),weight)
		var rot := Vector3(from[2]).lerp(Vector3(into[2]),weight)
		if enhanced:
			var show := smoothstep(0.0,.23,elapsed)*(1.0-smoothstep(.76,1.0,elapsed))
			var spread := .10 if role==2 else .06
			# A live transformation can be wider or taller than stock.
			# Give the deployed model clearance without folding any pieces.
			at += Vector3(.025,-.025,-spread)*show
			rot *= lerpf(1.0,.78,show)
		return Transform3D(Basis.from_euler(rot),at)
	return ZERO
