extends RefCounted
## Enemy motion library. The 23 additions below work on both full and
## crowd rigs without extra nodes, Tween allocation, or new physics queries.
enum Cue { SCATTER, INVESTIGATE, RELAY, FOOTSTEP, GUNSHOT, BODY, RETREAT, SPOTTED, HIT, LOST, ABORT }
const CUE_NAMES := ["Startled shield","Track the impact","Acknowledge relay","Listen and cant",
	"Noise pivot","Inspect body","Backstep brace","Contact signal","Armor flinch","Lost-target sweep","Check fire"]
const LENGTH := [0.58,0.65,0.56,0.80,0.64,0.90,0.62,0.55,0.32,0.97,0.49]
const DUMMY_NAMES := ["One-knee collapse","Jackknife","Toe-trip spill","Rail lean",
	"Counterbalance fall","Ankle fold"]
const REMNANT_NAMES := ["Bellows","Orbit shedding","Meteor drop","Split flare","Teleport fault","Crescent sink"]
const DUMMY_LENGTH := [1.08,0.92,1.13,1.18,1.09,0.98]
const REMNANT_LENGTH := [1.07,1.14,0.89,1.07,1.04,1.16]
# Head, torso, left shoulder, right shoulder, left elbow, right elbow.
# Distinct asymmetry and hand shapes cue AI intent, not different reactions for cosmetics alone.
const CUES := [
	[Vector3(.08,.13,-.22),Vector3(.15,0,.18),Vector3(1.05,-.58,-.20),Vector3(.15,-.42,.31),.90,.19],
	[Vector3(.24,.55,-.08),Vector3(-.12,.22,.06),Vector3(.35,.41,-.24),Vector3(.21,-.07,.16),.62,.05],
	[Vector3(.09,-.21,.07),Vector3(0,-.16,-.08),Vector3(1.78,-.26,-.51),Vector3(-.19,0,0),.68,.08],
	[Vector3(-.03,-.53,.29),Vector3(.04,-.14,-.10),Vector3(.52,-.07,-.74),Vector3(-.41,.19,.17),1.45,.21],
	[Vector3(-.16,.84,.09),Vector3(-.21,.43,.11),Vector3(.39,.05,-.52),Vector3(.64,.46,.12),.33,.22],
	[Vector3(.57,.06,.04),Vector3(-.41,.14,-.13),Vector3(.83,-.36,-.15),Vector3(-.38,.30,.15),.23,.01],
	[Vector3(-.29,.03,.12),Vector3(.33,0,-.14),Vector3(.82,-.54,-.59),Vector3(.51,.36,.66),.59,.34],
	[Vector3(-.21,.11,.03),Vector3(.08,-.14,-.12),Vector3(1.37,.44,-.87),Vector3(.61,-.30,.31),.10,.26],
	[Vector3(.47,-.20,.22),Vector3(-.29,.08,.21),Vector3(-.48,.06,-.27),Vector3(-.67,.16,.42),.42,-.32],
	[Vector3(-.10,-.64,-.13),Vector3(.13,-.31,.03),Vector3(.24,.29,-.41),Vector3(-.24,.33,.17),.62,.26],
	[Vector3(.20,-.24,.03),Vector3(.07,.16,-.05),Vector3(.44,-.46,-.20),Vector3(-1.06,.54,.34),.51,.41],
]
# Windup, hold and release in normalized time. Two-beat cues add independent
# head/torso movement so resuming a run isn't a single pose held for a timer.
const BEATS := [
	Vector3(.14,.36,.90),Vector3(.26,.53,.95),Vector3(.30,.62,.92),Vector3(.34,.67,.98),
	Vector3(.13,.44,.87),Vector3(.27,.64,.95),Vector3(.12,.53,.90),Vector3(.18,.42,.92),
	Vector3(.08,.18,.99),Vector3(.34,.73,1.0),Vector3(.19,.55,.94),
]

static func gesture(guard, id: int,t: float) -> void:
	var beat: Vector3 = BEATS[id]
	var blend := smoothstep(0.0,beat.x,t)*(1.0-smoothstep(beat.y,beat.z,t))
	var pose: Array = CUES[id]
	var double_take := sin(t*TAU)*(0.52 if id in [Cue.LOST,Cue.FOOTSTEP,Cue.GUNSHOT] else 0.12)
	guard._head.rotation += (pose[0] as Vector3)*blend + Vector3(0,double_take,0)*blend
	guard._finisher_torso.rotation += (pose[1] as Vector3)*blend
	guard._arms[0].rotation += (pose[2] as Vector3)*blend
	guard._arms[1].rotation += (pose[3] as Vector3)*blend
	guard._forearms[0].rotation.x += float(pose[4])*blend
	guard._forearms[1].rotation.x += float(pose[5])*blend

# Weighted drift, ribbon amplitude, wave speed and wisp lag. Cloth is
# deliberately more agile on the narrow forms than the armored ones.
const REMNANT_FLOW := [
	Vector4(.91,.87,.91,.94), Vector4(.80,1.02,.80,1.12),
	Vector4(.68,.72,.66,1.22), Vector4(1.22,1.08,1.07,.78),
	Vector4(.86,1.29,.72,1.15), Vector4(1.10,.98,1.23,.85),
]

static func remnant_flow(guard,phase: float,travel: float,gait: Vector2,wind: float,follow: float,form: int) -> void:
	var profile: Vector4 = REMNANT_FLOW[clampi(form,0,REMNANT_FLOW.size()-1)]
	var drag := gait.y*travel*profile.x
	var bank := gait.x*travel*profile.x
	var fan := follow*.37-wind*.30
	var wave := sin(phase*.73*profile.z)*travel*profile.y
	# Drag trails the direction of travel; twisting away exposes the
	# outside panel instead of mirroring the same flap on both sides.
	guard.leg_left.rotation += Vector3(-drag*.18-bank*.16,-fan-wave*.08+bank*.12,
		-fan+bank*.23-wave*.10)
	guard.leg_right.rotation += Vector3(-drag*.18+bank*.16,fan-wave*.08+bank*.12,
		fan+bank*.23-wave*.10)
	for i in guard._ash_veils.size():
		var side := -1.0 if i<3 else 1.0
		var tier := float(i%3+1)/3.0
		var flow := sin(phase*.83*profile.z-tier*1.45-side*.36)*travel*profile.y
		guard._ash_veils[i].rotation.x += -drag*(.052+.079*tier)+side*bank*.11*tier
		guard._ash_veils[i].rotation.y = side*(flow*.13+fan*tier*.52)+bank*.11*tier
		guard._ash_veils[i].rotation.z = side*(flow*.15+fan*tier*.63)+bank*.15*tier
	var shed := follow*.67-wind*.31
	for i in guard._wisps.size():
		var rest: Vector3 = guard._wisp_rest[i]
		var wake := Vector3(gait.x,0,gait.y)*travel*profile.w*(.11+.021*float(i%3))
		var lift := sin(phase*.46*profile.z-float(i)*.48)*travel*.045
		guard._wisps[i].position += Vector3(rest.x*shed,follow*.11+wind*.074+lift,rest.z*shed)-wake

static func dummy_defeat(guard,id: int,t: float,turn: float) -> void:
	var fall := smoothstep(.31,.92,t)
	var stagger := smoothstep(.02,.38,t)
	var hit := sin(clampf(t/.29,0.0,1.0)*PI)
	var legs := Vector4.ZERO
	var wrists := Vector2.ZERO
	match id:
		0: # Drop to one knee, catch with one hand, then pitch face-down.
			guard._visual_root.position = Vector3(-.09*turn*fall,-.34*stagger,-.38*fall)
			guard._visual_root.rotation = Vector3(1.49*fall,.21*turn*fall,-.08*turn*hit)
			legs = Vector4(-1.19*stagger,-.32*fall,1.88*stagger,.59*fall)
			wrists = Vector2(-.99*stagger,1.04*fall)
		1: # Both legs fold together; torso doubles and flips behind the hips.
			guard._visual_root.position = Vector3(0,.24*hit-.10*fall,.49*fall)
			guard._visual_root.rotation = Vector3(-1.61*fall-.24*hit,0,.07*turn*fall)
			legs = Vector4(-1.29*stagger,-1.25*stagger,1.72*stagger,1.77*stagger)
			wrists = Vector2(-.86*hit,-.70*hit)
		2: # One foot digs in and the arms reach out ahead as if tripping.
			guard._visual_root.position = Vector3(.27*turn*stagger,.13*hit,-.73*fall)
			guard._visual_root.rotation = Vector3(1.57*fall,-.58*turn*fall,.31*turn*stagger)
			legs = Vector4(.93*stagger,-.48*stagger,.26*fall,.87*stagger)
			wrists = Vector2(1.09*stagger,1.12*stagger)
		3: # Lean onto a nonexistent support, lock the near arm, slide sideways.
			guard._visual_root.position = Vector3(turn*(.51*stagger+.26*fall),-.17*fall,.08*hit)
			guard._visual_root.rotation = Vector3(.10*fall,-.21*turn*fall,-turn*(.72*stagger+.85*fall))
			legs = Vector4(-.27*stagger,-.27*stagger,.39*stagger,.40*stagger)
			wrists = Vector2(.71*hit,-1.20*fall)
		4: # Overcorrect with outstretched limbs as the body corks forward.
			var swing := sin(TAU*t*1.30)*(1.0-fall)
			guard._visual_root.position = Vector3(turn*(.29*swing-.29*fall),-.19*fall,-.32*fall)
			guard._visual_root.rotation = Vector3(.64*fall,turn*(.67*swing + 1.39*fall),turn*(.51*swing-1.13*fall))
			legs = Vector4(-.92*swing,.80*swing,.61*stagger,.76*fall)
			wrists = Vector2(1.15*swing,-.88*swing)
		5: # Step back, planted ankle folds, opposite arm goes overhead.
			var knee := smoothstep(.08,.70,t)
			guard._visual_root.position = Vector3(-.37*turn*fall,-.41*knee,.34*stagger)
			guard._visual_root.rotation = Vector3(-.63*fall,-.45*turn*fall,turn*1.17*fall)
			legs = Vector4(.33*stagger,-1.45*knee,.73*stagger,1.88*knee)
			wrists = Vector2(-.19*stagger,1.22*stagger)
	guard.leg_left.rotation = Vector3(legs.x,0,-.14*fall)
	guard.leg_right.rotation = Vector3(legs.y,0,.11*fall)
	guard._knees[0].rotation.x = legs.z
	guard._knees[1].rotation.x = legs.w
	guard._head.rotation = Vector3(-.41*hit+.25*fall,turn*.21*stagger,.16*turn*fall)
	guard._arms[0].rotation = Vector3(wrists.x,.24*turn*fall,-.20-.48*stagger)
	guard._arms[1].rotation = Vector3(wrists.y,-.26*turn*fall,.16+.45*stagger)
	guard._forearms[0].rotation.x = .30+.42*hit-.12*fall
	guard._forearms[1].rotation.x = .34-.28*stagger+.29*fall

static func remnant_defeat(guard,id: int,t: float,turn: float) -> void:
	var blow := smoothstep(.05,.46,t)
	var gone := smoothstep(.50,1.0,t)
	var h := sin(blow*PI)
	var radius := 0.0
	var twist := 0.0
	var height := 0.0
	match id:
		0: # Torso expands once like bellows, then stretches into a narrow ascending thread.
			guard._visual_root.scale = Vector3(1.0+.59*h-.97*gone,1.0-.22*h+.93*blow-.69*gone,1.0+.59*h-.97*gone)
			guard._visual_root.rotation = Vector3(-.19*h,0,.15*turn*h)
			guard._visual_root.position = Vector3(0,.94*gone,0)
			radius = .51*h
			height = .95*gone
		1: # Whole silhouette tips horizontally while sparks orbit its original axis.
			guard._visual_root.scale = Vector3.ONE*(1.0-.94*gone)
			guard._visual_root.rotation = Vector3(.33*h,turn*.8*blow,turn*1.48*blow)
			guard._visual_root.position = Vector3(turn*(.18*blow+.38*gone),.24*h,0)
			radius = 1.13*blow
			twist = 5.4*t*turn
			height = .17*blow
		2: # Flash upward, plunge below its original hover line; ash sprays back up.
			guard._visual_root.scale = Vector3(1.0-.78*gone,1.0+.54*h-.94*gone,1.0-.78*gone)
			guard._visual_root.rotation = Vector3(-.55*h+.64*gone,0,.31*turn*h)
			guard._visual_root.position = Vector3(0,.84*h-.66*gone,.45*gone)
			radius = .67*gone
			height = 1.37*gone
		3: # Compress from front to back and open laterally in a flat fan.
			guard._visual_root.scale = Vector3(1.0+.48*h-.70*gone,1.0-.77*gone,1.0-.69*blow-.18*gone)
			guard._visual_root.rotation = Vector3(-.23*h,-.63*turn*blow,.31*turn*gone)
			guard._visual_root.position = Vector3(0,.35*blow,-.18*gone)
			radius = 1.65*blow
			twist = .53*turn*gone
			height = -.37*gone
		4: # A pair of discontinuous-looking phase strobes, then shrink around the center.
			var flutter := sin(t*TAU*3.15)*(1.0-gone)
			guard._visual_root.scale = Vector3(1.0-.94*gone,1.0+.29*flutter-.89*gone,1.0-.92*gone)
			guard._visual_root.rotation = Vector3(.43*flutter,turn*1.31*blow,.49*turn*flutter)
			guard._visual_root.position = Vector3(turn*.36*flutter,.44*blow, .34*flutter)
			radius = .69*absf(flutter)
			height = .52*gone
		5: # Bow into a slow crescent and sink, leaving orbiting embers above the mantle.
			guard._visual_root.scale = Vector3(1.0-.85*gone,1.0-.95*gone,1.0-.81*gone)
			guard._visual_root.rotation = Vector3(1.09*blow, .32*turn*h, -.63*turn*gone)
			guard._visual_root.position = Vector3(.44*turn*gone,-.67*gone,-.43*blow)
			radius = .76*blow
			twist = -2.18*turn*blow
			height = .91*gone
	guard._head.rotation = Vector3(-.35*h-.38*gone,turn*.55*blow,0)
	guard._arms[0].rotation = Vector3(-.31*h+float(id%3)*.23*blow, .45*h, -.32-.64*gone)
	guard._arms[1].rotation = Vector3(.68*h-.52*gone,-.16*blow,.36+.68*gone)
	for i in guard._wisps.size():
		var a := float(i)*TAU/7.0+twist
		var mote: Node3D = guard._wisps[i]
		var rise := minf(6.0,height/maxf(.12,guard._visual_root.scale.y))
		mote.position = guard._wisp_rest[i]+Vector3(sin(a)*radius,rise+sin(a*.6)*.38*blow,cos(a)*radius)
		mote.rotation = Vector3(float(i)*.89+4.0*t,turn*t*2.5,.6*blow)
		mote.scale = Vector3.ONE*(1.0+.52*h-.94*gone)
	guard.visor.emission_energy_multiplier = (1.8+2.8*h)*(1.0-gone)


# The living lower shell used to freeze through every defeat, even while
# the head, shell and ash moved. Start on its captured living rotations
# and layer an impact recoil, uneven loss of support and final hold.
static func remnant_mantle_defeat(guard,t: float,style: int,turn: float,live: PackedVector3Array) -> void:
	var shock := smoothstep(.015,.09,t)*(1.0-smoothstep(.105,.28,t))
	var sweep := float(style%3-1)
	for i in 2:
		var side := -1.0 if i==0 else 1.0
		var leading := i==0 if turn>0.0 else i==1
		var release := .17 if leading else .27
		var fold := smoothstep(release,.73 if leading else .81,t)
		var mantle: Node3D = guard.leg_left if i==0 else guard.leg_right
		mantle.rotation = live[3+i]+Vector3(
			shock*(.19 if leading else -.10)+fold*(.31+.17*sweep),
			turn*shock*.19-side*fold*.11,
			side*(.16*shock+fold*(-.35+.08*sweep)))
	for i in guard._ash_veils.size():
		var side := -1.0 if i<3 else 1.0
		var tier := float(i%3+1)/3.0
		var lag := tier*.093
		var ripple := smoothstep(.048+lag,.112+lag,t)*(1.0-smoothstep(.135+lag,.31+lag,t))
		var curl := smoothstep(.27+lag,.79+lag,t)
		guard._ash_veils[i].rotation = live[5+i]+Vector3(
			-.21*ripple+.31*curl*tier,turn*.14*ripple-side*.06*curl,
			side*(.19*ripple-.21*curl*tier))
