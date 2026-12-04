extends RefCounted
## Authored first-person gear beats. All inputs are visual motion only:
## no camera rotations, physics, aim ray, timers, or input are touched.
const LENGTH := {
	&"dash": .32, &"slide": .42, &"jump": .28, &"air_jump": .36,
	&"land": .43, &"step": .36
}

static func duration(beat: StringName) -> float:
	return float(LENGTH.get(beat,0.0))

static func response(beat: StringName, at: float, strength: float, lean: float) -> Dictionary:
	var d := duration(beat)
	if d<=0.0 or at>=d:
		return {"pos":Vector3.ZERO,"rot":Vector3.ZERO}
	var t := clampf(at/maxf(d,.001),0.0,1.0)
	var a := clampf(strength,0.0,1.0)
	var pos := Vector3.ZERO
	var rot := Vector3.ZERO
	match beat:
		&"dash":
			var brace := _strike(t,.15,.29,.89)
			var snap := _strike(t,.066,.11,.40)
			pos = Vector3(-lean*.052*brace,-.145*brace,.119*brace)
			rot = Vector3(.25*brace,-lean*.37*brace,-lean*.25*brace-.092*snap)
		&"slide":
			var drop := _strike(t,.145,.48,.92)
			var counter := _strike(t,.39,.58,1.0)
			pos = Vector3(-.040*drop,-.115*drop,.064*drop)
			rot = Vector3(.17*drop,-.20*drop,.16*drop-.08*counter)
		&"jump":
			var push := _strike(t,.11,.21,.55)
			var float_return := _strike(t,.38,.59,1.0)
			pos = Vector3(.005*push,-.079*push+.028*float_return,.040*push)
			rot = Vector3(.17*push-.082*float_return,.012*push,-.028*push)
		&"air_jump":
			var flick := _strike(t,.12,.23,.57)
			var settle := _strike(t,.43,.67,1.0)
			pos = Vector3(-.056*flick,-.105*flick+.030*settle,.049*flick)
			rot = Vector3(.21*flick-.12*settle,-.11*flick,.20*flick)
		&"land":
			var compress := _strike(t,.10,.20,.56)
			var rebound := _strike(t,.43,.56,.89)
			pos = Vector3(.026*compress,-.118*compress+.036*rebound,.083*compress)
			rot = Vector3(.23*compress-.11*rebound,0.04*compress,-.10*compress)
		&"step":
			var lead := _strike(t,.18,.31,.69)
			var settle := _strike(t,.52,.73,.99)
			pos = Vector3(.067*lead,-.014*lead-.026*settle,.058*lead)
			rot = Vector3(-.18*lead+.076*settle,.16*lead,-.18*lead)
	return {"pos":pos*a,"rot":rot*a}

static func _strike(t: float,start: float,hold: float,end: float) -> float:
	return smoothstep(0.0,start,t)*(1.0-smoothstep(hold,end,t))
