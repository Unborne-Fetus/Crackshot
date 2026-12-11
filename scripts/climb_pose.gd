extends RefCounted
## Camera-local hand-over-hand locomotion. The reaching hand lifts clear of
## its anchor; the planted hand moves down in view as the player pulls past it.

static func sample(side: float, cycle: float, ladder: bool, descending: bool) -> Dictionary:
	var p := fposmod(cycle + (0.5 if side>0.0 else 0.0),1.0)
	if descending:
		p = 1.0-p
	var reach := smoothstep(.025,.43,p)
	var pull := smoothstep(.48,.98,p)
	var release := smoothstep(0.0,.13,p)*(1.0-smoothstep(.20,.46,p))
	var plant := smoothstep(.34,.45,p)*(1.0-smoothstep(.91,.99,p))
	var load_bearing := smoothstep(.46,.64,p)*(1.0-smoothstep(.74,.96,p))
	var from := Vector3(side*(.207 if ladder else .29),-.395 if ladder else -.34,-.49)
	var top := Vector3(side*(.221 if ladder else .34),.105 if ladder else .17,-.59 if ladder else -.64)
	var at := from.lerp(top,reach).lerp(from,pull)
	at.z += release*(.07 if ladder else .135)
	at.x += side*release*(.017 if ladder else .052)
	at.y -= .022*load_bearing
	var pitch := lerpf(.48,1.09,reach*(1.0-pull))+.105*load_bearing
	var rot := Vector3(pitch,-side*.087,-side*(.11 if ladder else .18)+release*.035*side)
	return {"at":at,"rot":rot,"curl":lerpf(-.10,.73 if ladder else .49,plant),"planted":plant,"release":release}


## The holding pose is computed against the built rung, not the screen.
## Moving hands use short reach/pull arcs in the same ladder frame; a
## stationary rider's settled grips remain fixed if they move the camera.
static func relay(side: float,eye: Transform3D,ladder: Marker3D,moving: Dictionary,hold: float) -> Dictionary:
	var wall := ladder.global_transform
	var inverse := wall.affine_inverse()
	var rider := inverse*eye.origin
	var rung: Vector3 = ladder.get_meta(&"rung_origin",Vector3(0,.08,-.31))
	var step := float(ladder.get_meta(&"rung_spacing",.43))
	var count := int(ladder.get_meta(&"rung_count",1))
	var resting_rung := clampi(roundi((rider.y-.045-rung.y)/step),0,maxi(0,count-1))
	var height := rung.y+float(resting_rung)*step
	var reach: Vector3 = moving.at
	var moving_hand := Vector3(reach.x,rider.y+reach.y,rung.z+.105+float(moving.release)*.082)
	var held_hand := Vector3(side*.218,height-.066,rung.z+.098)
	var grip := moving_hand.lerp(held_hand,hold)
	var turn: Vector3 = moving.rot
	var folded := turn.lerp(Vector3(1.14,-side*.061,-side*.113),hold)
	var elbow := eye.basis.inverse()*wall.basis*Basis.from_euler(folded)
	var at := eye.affine_inverse()*(wall*grip)
	# Facing the ladder is a yaw test, not a pitch test. Looking down
	# must not count as turning away; the depth check still culls grips
	# that are genuinely behind the camera.
	var heading := Vector2(eye.basis.z.x,eye.basis.z.z).normalized()
	var outward := Vector2(wall.basis.z.x,wall.basis.z.z).normalized()
	var front := heading.dot(outward)
	return {
		"at":at,"rot":elbow.get_euler(),"curl":lerpf(float(moving.curl),.67,hold),
		"visible":front>.26 and at.z<-.075,"world_rung":wall*Vector3(grip.x,height,rung.z)
	}

static func pull_up(side: float, progress: float, entry: Dictionary) -> Dictionary:
	# Both hands plant on the lip, then press down as the torso comes over.
	# A slight stagger keeps the two reaching hands visually distinct.
	var delay := .075 if side>0.0 else 0.0
	var reach := smoothstep(delay,.27+delay,progress)
	var press := smoothstep(.36,.81,progress)
	var release := smoothstep(.77+delay*.4,1.0,progress)
	var lip := Vector3(side*.33,.14,-.65)
	var push := Vector3(side*.42,-.41,-.66)
	var rest := Vector3(side*.38,-.64,-.48)
	return {
		"at": (entry.at as Vector3).lerp(lip,reach).lerp(push,press).lerp(rest,release),
		"rot": (entry.rot as Vector3).lerp(Vector3(.93,-side*.08,-side*.14),reach).lerp(Vector3(.30,-side*.13,-side*.23),press),
		"curl": lerpf(float(entry.curl),.64,reach)*(1.0-release)
	}
