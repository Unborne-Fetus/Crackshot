extends RefCounted
## Camera-space offsets for Crackshot's fictional props. All timelines are
## sampled from the gameplay timer; nothing here owns fire, ammo, or pause.
const HOME := Vector3(.28,-.06,-.48)
const SHOT_ROLL := [Vector3(-.083,.046,-.052),Vector3(-.025,-.021,.020),
	Vector3(-.102,.031,-.028),Vector3(-.071,.016,.061)]
const EQUIP_SWING := [Vector3(.27,-.34,.31),Vector3(.20,.31,-.17),
	Vector3(.39,-.15,.28),Vector3(.26,-.23,-.36)]
const EQUIP_MOVE := [Vector3(-.09,-.05,.10),Vector3(.08,-.03,.13),
	Vector3(-.03,.01,.058),Vector3(.02,-.07,.22)]

static func window(t: float,a: float,b: float,c: float,d: float) -> float:
	return smoothstep(a,b,t)*(1.0-smoothstep(c,d,t))

static func sweep(rig: Dictionary,t: float) -> void:
	var role: int = rig["role"]
	var mobile: Node3D = rig["action"]
	var hand: Node3D = rig["offhand"]
	var feed: Node3D = rig["feed"]
	var feed_home: Vector3 = rig["feed_home"]
	var hand_home: Vector3 = rig["hand_rest"]
	var palm: Vector3
	var unseat: Vector3
	var draw: Vector3
	var exit_roll: Vector3
	var draw_roll: Vector3
	var mag_lower: float
	var mag_push: float
	match role:
		2:
			# Quick, almost vertical sidearm exchange. Thumb presses the base
			# only once the glove has caught up with the new magazine.
			palm = Vector3(-.055,-.024,.048)
			unseat = Vector3(-.063,-.54,.11)
			draw = Vector3(-.19,-.50,.13)
			exit_roll = Vector3(.15,.13,-.21)
			draw_roll = Vector3(.22,-.10,-.46)
			mag_lower = .51
			mag_push = .63
		3:
			# Heavy magazine hooks in front edge first, pauses, then rocks home.
			palm = Vector3(-.049,-.095,.042)
			unseat = Vector3(-.25,-.50,-.06)
			draw = Vector3(-.24,-.46,-.25)
			exit_roll = Vector3(.41,.19,-.42)
			draw_roll = Vector3(.60,.17,-.22)
			mag_lower = .55
			mag_push = .69
		_:
			# Standard carbine chassis exchange, available only on magazine variants.
			palm = Vector3(-.053,-.145,.040)
			unseat = Vector3(-.24,-.50,.11)
			draw = Vector3(-.32,-.48,.05)
			exit_roll = Vector3(.12,.20,-.42)
			draw_roll = Vector3(.12,-.16,-.59)
			mag_lower = .53
			mag_push = .66
	var fit: float = rig.get("sidearm_scale",1.0)
	var grab := feed_home+palm*fit
	var reload_hand := Vector3(.42,.18,-.74)
	var carry := Vector3(.62,.13,-1.00)
	if t<.17:
		var reach := smoothstep(.025,.17,t)
		hand.position = hand_home.lerp(grab,reach)
		hand.rotation = HOME.lerp(reload_hand,reach)
	elif t<.35:
		var ease_clear := smoothstep(.17,.24,t)
		var extract := smoothstep(.22,.35,t)
		var clear := Vector3(0,-.050,.007)*ease_clear*(1.0-extract)
		feed.position = feed_home+clear+unseat*extract
		feed.rotation = exit_roll*extract
		hand.position = feed.transform*palm
		hand.rotation = reload_hand.lerp(carry,extract)
	elif t<.40:
		# Match the endpoints precisely while the two magazines are below the
		# view. A single mesh is re-used, rather than moving one prop on-screen.
		feed.hide()
		var old := Basis.from_euler(exit_roll)*palm*fit + feed_home+unseat
		var fresh := Basis.from_euler(draw_roll)*palm*fit + feed_home+draw
		hand.position = old.lerp(fresh,smoothstep(.35,.40,t))
		hand.rotation = carry
	elif t<mag_push:
		var line_up := smoothstep(.40,mag_lower,t)
		var push := smoothstep(mag_lower,mag_push,t)
		var ahead := Vector3(0,-.050,-.035 if role==3 else .007)
		feed.position = (feed_home+draw).lerp(feed_home+ahead,line_up).lerp(feed_home,push)
		feed.rotation = draw_roll.lerp(Vector3(.19,0,-.06) if role==3 else Vector3.ZERO,line_up)*(1.0-push)
		hand.position = feed.transform*palm
		hand.rotation = carry.lerp(reload_hand,line_up)-Vector3(.20,0,0)*push
	else:
		var sweep_begin := mag_push
		var catch_at := .765 if role==2 else .78
		var grasp := smoothstep(sweep_begin,catch_at,t)
		var release := smoothstep(.90 if role!=2 else .87,1.0,t)
		var contact: Vector3 = rig["contact"]
		# Link the hand to the animated part. For the rifle the hand circles
		# the rotating handle before drawing the bolt and pushing it home.
		var relative := (contact-Vector3(rig["action_home"]))/fit
		if role==3:
			var unlock := window(t,.717,.797,.902,.983)
			var stroke := window(t,.775,.829,.872,.938)
			mobile.rotation.x = -.96*unlock
			mobile.position.z += stroke*float(rig["action_travel"])
			hand.rotation = reload_hand.lerp(Vector3(-.76,.19,-1.02),grasp).lerp(HOME,release)
			hand.position = grab.lerp(mobile.transform*relative + Vector3(0,.036,0)*unlock,grasp).lerp(hand_home,release)
		elif role==2:
			var rack := window(t,.758,.810,.831,.895)
			mobile.position.z += rack*float(rig["action_travel"])
			# Wrist arcs over the slide; return peels away before the slide closes.
			var arch := window(t,.637,.756,.775,.851)
			var cross_grip := mobile.transform*relative+Vector3(0,.037,0)*arch
			hand.position = grab.lerp(cross_grip,grasp).lerp(hand_home,release)
			hand.rotation = reload_hand.lerp(Vector3(-1.17,.47,-.67),grasp).lerp(HOME,release)
		else:
			var stroke := window(t,.77,.812,.828,.915)
			mobile.position.z += stroke*float(rig["action_travel"])
			hand.position = grab.lerp(mobile.transform*relative,grasp).lerp(hand_home,release)
			hand.rotation = reload_hand.lerp(Vector3(.16,.29,-1.3),grasp).lerp(HOME,release)

const SHELL_START := .18
const SHELL_END := .65

static func shell_seat_phase(index: int,count: int) -> float:
	return lerpf(SHELL_START,SHELL_END,(float(index)+.74)/float(maxi(1,count)))

static func shell_feed(rig: Dictionary,t: float,count: int) -> void:
	var moving: Node3D = rig["action"]
	var feed: Node3D = rig["feed"]
	var hand: Node3D = rig["offhand"]
	var home: Vector3 = rig["feed_home"]
	var rest: Vector3 = rig["hand_rest"]
	var low := Vector3(-.21,-.37,-.072)
	if t<SHELL_START:
		hand.position = rest.lerp(low,smoothstep(.02,SHELL_START,t))
	elif t<SHELL_END:
		# Each crossing represents one actual missing shell; the same prop is
		# re-used only after it clears the palm at the loading port.
		var cycle := inverse_lerp(SHELL_START,SHELL_END,t)*float(maxi(1,count))
		var second := floori(cycle)%2==1
		var p := fposmod(cycle,1.0)
		var insert := smoothstep(.08,.74,p)
		var away := smoothstep(.74,.98,p)
		var entry := low+Vector3(.055,.025,-.078 if second else .038)
		var port := home+Vector3(0,-.013,.015)
		feed.position = entry.lerp(port,smoothstep(.02,.53,p)).lerp(home,smoothstep(.53,.74,p))
		feed.rotation = Vector3(.68,-.33 if second else .54,-.10)*(1.0-insert)
		feed.visible = p<.74
		var touch := feed.transform*Vector3(-.045,-.025,.031)
		hand.position = low.lerp(touch,smoothstep(.0,.17,p)).lerp(low,away)
		hand.rotation = HOME.lerp(Vector3(.96,.12,-.75),insert*(1.0-away))
	else:
		var reach := smoothstep(.65,.76,t)
		var pump := window(t,.746,.817,.85,.95)
		var travel := Vector3(0,0,pump*.139)
		moving.position += travel
		hand.position = low.lerp(rest+travel,reach)
		hand.rotation = HOME + Vector3(.21,.06,-.10)*pump

static func settle_rig(rig: Dictionary,t: float,equip_progress: float,shot: float,reloading: bool,shell_count: int) -> void:
	var role: int = rig["role"]
	var firing: Node3D = rig["firing"]
	var right_rest: Vector3 = rig["firing_rest"]
	var pitch := 0.0
	var roll := 0.0
	if reloading:
		# Present the loading interface to camera, with a small reaction to the
		# firm seating beat. The firing hand supports the same persistent chassis.
		var expose := window(t,.025,.18,.61 if role==0 else .67,.90)
		var thump := window(t,.56,.64,.68,.75)
		if role==0:
			var cycle := inverse_lerp(SHELL_START,SHELL_END,t)*float(maxi(1,shell_count))
			thump = window(fposmod(cycle,1.0),.55,.74,.76,.93) if t>=SHELL_START and t<SHELL_END else 0.0
		if role==2:
			var present := window(t,.018,.24,.87,.996)
			var first_flick := window(t,.119,.141,.151,.198)
			first_flick -= .39*window(t,.035,.086,.112,.139)+.19*window(t,.176,.204,.217,.254)
			var lift := window(t,.19,.327,.435,.53)
			var lower := window(t,.46,.585,.715,.81)
			var last_flick := window(t,.821,.843,.855,.899)
			last_flick -= .38*window(t,.748,.793,.814,.841)+.20*window(t,.881,.910,.925,.972)
			# Lead with the wrist and forearm, with distinct load and follow-through.
			var wrist := Vector3(-.30,.35,-.85)*first_flick+Vector3(.32,-.63,.88)*last_flick
			var stroke := Vector3(-.063,.065,.016)*first_flick+Vector3(.069,-.039,.035)*last_flick
			rig["handling_at"] = Vector3(.012,.105,-.058)*present+Vector3(.051,.015,.012)*lift \
				+stroke+right_rest-Basis.from_euler(wrist)*right_rest
			rig["handling_rot"] = Vector3(.26,.66,-.17)*present+Vector3(.22,.10,.02)*lift \
				+Vector3(-.47,.09,-.11)*lower+wrist
			firing.position = right_rest
			firing.rotation = Vector3(.02,-.035,.045)*present+wrist*.29
			return
		pitch = expose*(-.17 if role==0 else -.09)+thump*.074
		roll = expose*[-.41,-.33,-.26,-.49][role]+thump*.07
		rig["handling_at"] = Vector3(-.027,.019,-.027)*expose
		rig["handling_rot"] = Vector3(pitch,.06*expose,roll)
		firing.position = right_rest + Vector3(0,-.012,.019)*thump
		firing.rotation = Vector3(-pitch*.39,.06*expose,-roll*.32)
		return
	var ready := clampf(equip_progress,0.0,1.0)
	var weight := (1.0-smoothstep(.0,.84,ready))
	var overshoot := window(ready,.52,.80,.84,1.0)
	var kick := pow(clampf(shot,0.0,1.0),1.55)
	rig["handling_at"] = (EQUIP_MOVE[role] as Vector3)*(weight-.21*overshoot)+Vector3(0,-.012,.025)*kick
	rig["handling_rot"] = (EQUIP_SWING[role] as Vector3)*(weight-.26*overshoot)+(SHOT_ROLL[role] as Vector3)*kick
	firing.position = right_rest + Vector3(.006,-.009,.016)*kick
	firing.rotation = Vector3(.12,-.054,.12)*kick+Vector3(.06,.07,-.21)*weight
