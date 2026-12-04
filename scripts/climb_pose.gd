extends RefCounted
## Camera-local hand-over-hand locomotion. The reaching hand lifts clear of
## its anchor; the planted hand moves down in view as the player pulls past it.

static func sample(side: float, cycle: float, ladder: bool, descending: bool) -> Dictionary:
	var p := fposmod(cycle + (0.5 if side>0.0 else 0.0),1.0)
	if descending:
		p = 1.0-p
	var reach := smoothstep(0.02,0.42,p)
	var pull := smoothstep(0.49,0.97,p)
	var release := sin(PI*clampf(p/.46,0.0,1.0))
	var plant := smoothstep(.34,.48,p)*(1.0-smoothstep(.94,1.0,p))
	var from := Vector3(side*(.255 if ladder else .38),-.41,-.47)
	var top := Vector3(side*(.245 if ladder else .40),.14 if ladder else .27,-.59 if ladder else -.68)
	var at := from.lerp(top,reach).lerp(from,pull)
	at.z += release*(.14 if ladder else .20)
	at.x += side*release*(.027 if ladder else .10)
	var pitch := lerpf(-.71,-1.28,reach*(1.0-pull))
	var rot := Vector3(pitch,side*(.08 if ladder else -.14),side*(.13 if ladder else .34)+release*.08*side)
	return {"at":at,"rot":rot,"curl":lerpf(-.10,1.03 if ladder else .56,plant),"planted":plant}


static func pull_up(side: float, progress: float, entry: Dictionary) -> Dictionary:
	# Both hands plant on the lip, then press down as the torso comes over.
	# A slight stagger keeps the two reaching hands visually distinct.
	var delay := .055 if side>0.0 else 0.0
	var reach := smoothstep(delay,.27+delay,progress)
	var press := smoothstep(.36,.81,progress)
	var release := smoothstep(.78,1.0,progress)
	var lip := Vector3(side*.33,.14,-.65)
	var push := Vector3(side*.42,-.41,-.66)
	var rest := Vector3(side*.38,-.64,-.48)
	return {
		"at": (entry.at as Vector3).lerp(lip,reach).lerp(push,press).lerp(rest,release),
		"rot": (entry.rot as Vector3).lerp(Vector3(-1.45,side*.10,side*.20),reach).lerp(Vector3(-.35,side*.18,side*.44),press),
		"curl": lerpf(float(entry.curl),.64,reach)*(1.0-release)
	}
