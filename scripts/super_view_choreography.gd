extends RefCounted
## First-person staging for the four fictional upgrades. Each action moves
## actual fitted meshes; the original chassis and player suit stay in view.
const RELAX := Vector3(.28,-.06,-.48)
const WORK_ROT := [Vector3(-.18,.22,-.43),Vector3(-.10,.24,-.38),
	Vector3(-.07,-.10,.18),Vector3(-.18,.15,-.37)]
const WORK_OFFSET := [Vector3(-.09,.051,-.07),Vector3(-.061,.03,-.025),
	Vector3(-.019,.013,-.04),Vector3(-.035,.07,-.025)]

static func ramp(t: float,a: float,b: float) -> float:
	return smoothstep(a,b,t)

static func solve(rig: Dictionary,t: float,shot: float,shot_side: int,returning: bool,loading: bool) -> void:
	var hand: Node3D = rig.offhand
	var home: Vector3 = rig.hand_rest
	var role: int = rig.role
	var working := ramp(t,0.01,.22)*(1.0-ramp(t,.80,1.0))
	var model: Node3D = rig.model
	model.position = Vector3(rig.handling_at)+(WORK_OFFSET[role] as Vector3)*working
	model.rotation = Vector3(rig.handling_rot)+(WORK_ROT[role] as Vector3)*working
	# When a magazine reload is already underway (e.g. on expiry), keep its
	# timer and both contours intact. Reset extra props before returning.
	match role:
		0:
			if rig.has("carbon_collar"):
				_fit_breakbeam_collar(rig,t,hand,home,loading)
				return
			var extension: Node3D = rig.extension
			var cut_port: Node3D = rig.short_bore
			var tool: Node3D = rig.cutter
			var spark: Node3D = rig.sparks
			var wheel: Node3D = rig.cut_wheel
			var grip: Node3D = rig.short_grip
			var cut := ramp(t,.56,.77)
			var trimmed := t>=.58 and not loading
			var fall := ramp(t,.58,.84)
			extension.visible = t<.84 or loading
			extension.position = Vector3(.18,-.59,.13)*(fall if not loading else 0.0)
			extension.rotation = Vector3(.82,-.29,-.93)*(fall if not loading else 0.0)
			cut_port.visible = trimmed
			grip.position.z = cut*.104 if not loading else 0.0
			tool.visible = t>.105 and t<.79 and not returning and not loading
			var buzz := sin(t*179.0)*.014*(1.0-ramp(t,.52,.60))
			var lift := ramp(t,.105,.27)*(1.0-ramp(t,.64,.81))
			var cross := ramp(t,.29,.58)
			tool.position = Vector3(-.30,-.37,-.31).lerp(Vector3(-.152+.140*cross,.115-.17*cross+buzz,-.435),lift)
			tool.rotation = Vector3(-.26,.14,-.47).lerp(Vector3(.23,.15,-.43+.63*cross),lift)
			wheel.rotation.z = t*45.0
			spark.visible = tool.visible and t>.30 and t<.57
			spark.position = Vector3(-.025+.105*cross,.045-.10*cross,-.44)
			spark.rotation = Vector3(0,t*76.0,t*49.0)
			rig["short_active"] = trimmed
			if not loading:
				var shortened_ready := home+Vector3(0,0,cut*.10)
				var brace := ramp(t,.17,.33)*(1.0-ramp(t,.77,.93)) if returning else 0.0
				var grip_tool := ramp(t,.035,.135)*(1.0-ramp(t,.68,.85)) if not returning else 0.0
				hand.position = shortened_ready.lerp(Vector3(-.139,-.123,-.419),brace).lerp(tool.transform*Vector3(-.012,-.056,.081),grip_tool)
				hand.rotation = RELAX.lerp(Vector3(.63,-.05,-.83),brace).lerp(Vector3(.43,.33,-.71)+tool.rotation,grip_tool)
		1:
			var unit: Node3D = rig.coolant
			var socket: Node3D = rig.coolant_socket
			var rise := ramp(t,.42,.62)
			var twist := ramp(t,.60,.76)
			var align := ramp(t,.20,.45)
			unit.visible = t>.125 and not loading
			var fitted: Vector3 = rig.coolant_home
			var approach := fitted-Vector3(0,.082,0)
			unit.position = Vector3(-.30,-.39,-.23).lerp(approach,align).lerp(fitted,rise)
			unit.rotation = Vector3(.55,-1.16,-.28)*(1.0-align)
			unit.rotation.y -= .99*align*(1.0-twist)
			socket.rotation.y = -.27*rise*(1.0-twist)
			if not loading:
				var hold := ramp(t,.035,.17)*(1.0-ramp(t,.77,.94))
				hand.position = home.lerp(unit.transform*Vector3(-.025,-.054,.032),hold)
				hand.rotation = RELAX.lerp(Vector3(.62,-.39,-.82)+unit.rotation*.37,hold)

		2:
			var secondary: Node3D = rig.secondary
			var second_slide: Node3D = rig.second_slide
			var first_slide: Node3D = rig.action
			var rise := ramp(t,.16,.86)
			secondary.visible = t>.15 and not loading
			secondary.position = Vector3(-.71,-.35,.115).lerp(Vector3(-.60,.009,-.041),rise)
			secondary.rotation = Vector3(.38,-.41,-.59).lerp(Vector3(.009,-.042,.052),rise)
			secondary.position.z += shot*.044 if shot_side==1 else 0.0
			secondary.rotation.x -= shot*.09 if shot_side==1 else 0.0
			second_slide.position = Vector3(rig.second_slide_home)+Vector3(0,0,shot*.053 if shot_side==1 else 0.0)
			if secondary.visible and shot_side==1:
				first_slide.position = rig.action_home
			if not loading:
				var grab := Vector3(rig.second_grip)
				hand.position = home.lerp(secondary.transform*grab,ramp(t,.04,.21))
				hand.rotation = RELAX.lerp(Vector3(-.17,.04,-.10)+secondary.rotation,ramp(t,.061,.24))
		_:
			var old: Node3D = rig.feed
			var sleek: Node3D = rig.sleek_mag
			var original: Vector3 = rig.feed_home
			if loading:
				if rig.get("temporary_reload",false):
					sleek.transform = old.transform
					sleek.visible = old.visible
					old.hide()
				else:
					sleek.hide()
				return
			var pull := ramp(t,.10,.37)
			var discard := ramp(t,.22,.43)
			var bring := ramp(t,.45,.70)
			var seat := ramp(t,.69,.83)
			old.position = original + Vector3(-.145,-.43,.13)*pull
			old.rotation = Vector3(.21,.21,-.70)*discard
			old.visible = t<.39
			sleek.visible = t>.42
			sleek.position = original + Vector3(-.15,-.39,-.17).lerp(Vector3(-.012,-.048,-.038),bring)*(1.0-seat)
			sleek.rotation = Vector3(.51,.16,-.34)*(1.0-seat)
			var palm := Vector3(-.050,-.075,.045)
			var grasp := ramp(t,.025,.14)
			var return_hand := ramp(t,.83,.98)
			var change_grip := ramp(t,.34,.445)
			hand.position = home.lerp(old.transform*palm,grasp).lerp(sleek.transform*palm,change_grip).lerp(home,return_hand)
			hand.rotation = RELAX.lerp(Vector3(.59,.26,-.78),grasp*(1.0-return_hand))

static func _fit_breakbeam_collar(rig:Dictionary,t:float,hand:Node3D,home:Vector3,loading:bool)->void:
	var cuff:Node3D=rig.carbon_collar
	var seat:Vector3=rig.carbon_collar_seat
	var front:Node3D=rig.extension
	front.show()
	front.position=Vector3.ZERO
	front.rotation=Vector3.ZERO
	rig.short_bore.hide()
	rig.cutter.hide()
	rig.sparks.hide()
	rig.short_grip.position.z=0.0
	rig["short_active"]=false
	var arrival:=ramp(t,.25,.67)
	var settle:=ramp(t,.61,.86)
	var from:=seat+Vector3(-.11,-.20,.20)
	var ahead:=seat+Vector3(0,0,-.114)
	cuff.visible=t>.18
	cuff.position=from.lerp(ahead,arrival).lerp(seat,settle)
	cuff.rotation=Vector3(.45,-.25,-.32)*(1.0-arrival)
	if not loading:
		var guide:=ramp(t,.10,.30)*(1.0-ramp(t,.72,.93))
		hand.position=home.lerp(cuff.position+Vector3(-.052,-.046,.046),guide)
		hand.rotation=RELAX.lerp(Vector3(.38,-.20,-.55),guide)
